# frozen_string_literal: true

module API
  module Mobile
    module Management
      class ActivitiesController < AuthenticatedController
        include ActivityMutation

        before_action :find_activity, only: %i[show mode publication_readiness publish]
        before_action :ensure_activity_access!, only: %i[show mode publication_readiness publish]

        def upcoming
          @activities = accessible_activities.includes(:event).order(:date, :id).to_a
          @roles_by_activity_id = Volunteer
            .where(athlete: current_user.athlete, activity_id: @activities)
            .select(:activity_id, :role)
            .to_h do |volunteer|
              [volunteer.activity_id, volunteer.role]
            end
        end

        def show
          render_activity
        end

        def mode
          authorize!(:update, @activity, roles: %w[director])

          automatic = ActiveModel::Type::Boolean.new.cast(params.expect(:automatic))

          if switch_mode!(automatic)
            @activity.reload
            render_activity
          else
            render json: { error: 'mode_not_switchable' }, status: :unprocessable_content
          end
        end

        def publication_readiness
          authorize!(:update, @activity)

          render :publication_readiness
        end

        def publish
          authorize!(:update, @activity)

          errors = with_locked_activity! { Activities::Publish.call(@activity) }

          if errors.empty?
            @activity.reload
            render_activity
          else
            render json: { error: 'not_ready', blockers: errors }, status: :unprocessable_content
          end
        end

        private

        def find_activity
          @activity = manageable_activities.find(params.expect(:id))
        end

        def switch_mode!(automatic)
          with_locked_activity! do
            next true if automatic == @activity.token?
            next unless @activity.mode_switchable?

            Activities::ToggleMode.call(@activity, automatic:)
            true
          end
        end

        def accessible_activities
          manageable_activities
            .where(date: Date.current..)
            .where(id: Volunteer.where(athlete: current_user.athlete).select(:activity_id))
        end

        def ensure_activity_access!
          raise Forbidden if current_volunteer_roles.none?
        end

        def current_volunteer_roles
          @current_volunteer_roles ||= Volunteer.where(activity: @activity, athlete: current_user.athlete).pluck(:role)
        end

        def ability
          @ability ||= Ability.new(current_user)
        end

        def allowed?(action, subject, roles: Volunteer::MANAGER_ROLES)
          activity = subject.is_a?(Activity) ? subject : subject.activity
          activity.id == @activity.id && current_volunteer_roles.intersect?(roles) && ability.can?(action, subject)
        end

        def authorize!(action, subject, roles: Volunteer::MANAGER_ROLES)
          raise Forbidden unless allowed?(action, subject, roles:)
        end

        def capabilities(activity)
          {
            manage_results: allowed?(:manage, Result.new(activity:)),
            manage_volunteers: allowed?(:manage, Volunteer.new(activity:)),
            toggle_mode: allowed?(:update, activity, roles: %w[director]),
            publish: allowed?(:update, activity),
          }
        end

        def render_activity
          @capabilities = capabilities(@activity)
          @volunteers = @activity.volunteers_roster.includes(:athlete)
          @results =
            if @capabilities[:manage_results]
              @activity.results.includes(:athlete).order(:position).to_a
            else
              []
            end
          @result_issues = Activities::ResultIssues.call(@results)
          render :show
        end
      end
    end
  end
end
