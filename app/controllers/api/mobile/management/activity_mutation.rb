# frozen_string_literal: true

module API
  module Mobile
    module Management
      module ActivityMutation
        extend ActiveSupport::Concern

        class RevisionConflict < StandardError
          attr_reader :revision

          def initialize(revision)
            @revision = revision
            super("Activity revision is #{revision}")
          end
        end

        included do
          rescue_from(RevisionConflict) do |error|
            render json: { error: 'conflict', revision: error.revision }, status: :conflict
          end
        end

        private

        def ensure_revision!
          revision = @activity.updated_at.iso8601(6)
          raise RevisionConflict, revision if params[:revision].present? && params[:revision] != revision
        end

        def with_locked_activity!(&)
          @activity.with_lock do
            ensure_revision!
            yield
          end
        end

        # Only the activity timestamp is bumped because it is the revision used for conflict detection.
        def mutate_activity!(&)
          with_locked_activity! do
            ActiveRecord::Base.no_touching(&)
            Activity.where(id: @activity.id).touch_all
            @activity.reload
          end
        end
      end
    end
  end
end
