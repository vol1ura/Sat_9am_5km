# frozen_string_literal: true

module API
  module Mobile
    module Management
      class VolunteersController < AuthenticatedController
        include AthleteLookup
        include ActivityMutation

        before_action :find_activity
        before_action :find_volunteer, only: %i[update destroy]
        before_action :authorize_manager!

        def create
          mutate_activity! do
            @activity.volunteers.create!(
              athlete: athlete_from_code(params.expect(:athlete_code)),
              role: params.expect(:role),
              comment: params[:comment],
            )
          end
          head :created
        end

        def update
          mutate_activity! do
            @volunteer.role = params[:role] if params.key?(:role)
            @volunteer.comment = params[:comment] if params.key?(:comment)
            @volunteer.save!
          end
          head :no_content
        end

        def destroy
          mutate_activity! { @volunteer.destroy! }
          head :no_content
        end

        private

        def find_activity
          @activity = manageable_activities.find(params.expect(:activity_id))
        end

        def find_volunteer
          @volunteer = @activity.volunteers.find(params.expect(:id))
        end

        def authorize_manager!
          subject = @volunteer || Volunteer.new(activity: @activity)
          action = action_name.to_sym
          is_allowed =
            Volunteer.exists?(activity: @activity, athlete: current_user.athlete, role: Volunteer::MANAGER_ROLES) &&
            Ability.new(current_user).can?(action, subject)
          raise Forbidden unless is_allowed
        end
      end
    end
  end
end
