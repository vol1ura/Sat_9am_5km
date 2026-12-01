# frozen_string_literal: true

module API
  module Mobile
    module Management
      class ResultsController < AuthenticatedController
        include AthleteLookup
        include ActivityMutation

        class AutomaticMode < StandardError; end
        class InconsistentTime < StandardError; end
        class PositionTaken < StandardError; end
        class InvalidAthleteOrder < StandardError; end
        class DuplicatedAthletes < StandardError; end

        rescue_from(AutomaticMode) { render json: { error: 'automatic_mode' }, status: :unprocessable_content }
        rescue_from(InconsistentTime) { render json: { error: 'inconsistent_time' }, status: :unprocessable_content }
        rescue_from(PositionTaken) { render json: { error: 'position_taken' }, status: :unprocessable_content }
        rescue_from(InvalidAthleteOrder) { render json: { error: 'invalid_athlete_order' }, status: :unprocessable_content }
        rescue_from(DuplicatedAthletes) { render json: { error: 'duplicated_athletes' }, status: :unprocessable_content }

        before_action :find_activity
        before_action :find_result, only: %i[update destroy drop_time drop_athlete]
        before_action :authorize_manager!

        def create
          mutate_results! do
            result = Result.new(
              activity: @activity,
              position: params[:position].presence&.to_i || (@activity.results.maximum(:position).to_i + 1),
              total_time: params[:total_time],
              athlete: athlete_from_code(params[:athlete_code]),
            )
            position_taken = @activity.results.exists?(position: result.position)
            raise PositionTaken if position_taken && !ActiveModel::Type::Boolean.new.cast(params[:insert])

            result.validate!
            ensure_time_order!(result)
            @activity.results.where(position: result.position..).update_all('position = position + 1') if position_taken
            result.save!(validate: false)
          end
          head :created
        end

        def update
          mutate_results! do
            old_position = @result.position
            @result.position = params[:position].to_i if params[:position].present?
            @result.total_time = params[:total_time] if params.key?(:total_time)
            @result.athlete = athlete_from_code(params[:athlete_code]) if params.key?(:athlete_code)
            @result.validate!
            ensure_time_order!(@result) if @result.position_changed? || @result.total_time_changed?
            shift_positions_for_move!(old_position, @result.position) if @result.position_changed?
            @result.save!(validate: false)
          end
          head :no_content
        end

        def destroy
          mutate_results! do
            position = @result.position
            @result.destroy!
            @activity.results.where(position: (position + 1)..).update_all('position = position - 1')
          end
          head :no_content
        end

        def drop_time
          drop_attribute!(:total_time)
        end

        def drop_athlete
          drop_attribute!(:athlete_id)
        end

        def reorder
          raise RevisionConflict, @activity.updated_at.iso8601(6) if params[:revision].blank?

          mutate_results! do
            results = @activity.results.includes(:athlete).order(:position).to_a
            athletes = athletes_from_order(results)
            changes = results.zip(athletes).reject { |result, athlete| result.athlete_id == athlete&.id }
            reassign_athletes!(changes) if changes.any?
          end
          head :no_content
        end

        private

        def mutate_results!(&)
          mutate_activity! do
            raise AutomaticMode if @activity.token?

            yield
          end
        end

        def drop_attribute!(key)
          mutate_results! { @result.shift_attributes!(key) }
          head :no_content
        end

        def athletes_from_order(results)
          athlete_codes = Array(params[:athlete_codes])
          raise InvalidAthleteOrder if athlete_codes.length != results.length

          known_athletes = results.filter_map(&:athlete).index_by { |athlete| athlete.code.to_s }
          athletes = athlete_codes.map do |code|
            known_athletes[code.to_s.delete_prefix('A')] || athlete_from_code(code)
          end
          athlete_ids = athletes.compact.map(&:id)
          raise DuplicatedAthletes if athlete_ids.uniq.length != athlete_ids.length

          athletes
        end

        def reassign_athletes!(changes)
          @activity.results.where(id: changes.map { |result, _| result.id }).update_all(athlete_id: nil)
          changes.each do |result, athlete|
            result.athlete = athlete
            result.save!(validate: false)
          end
        end

        def ensure_time_order!(result)
          timed_results = @activity.results.where.not(total_time: nil).select(:id, :position, :total_time).to_a
          violated = Result.time_order_violated?(
            timed_results, position: result.position, total_time: result.total_time, current: result,
          )
          raise InconsistentTime if violated
        end

        def shift_positions_for_move!(from, to)
          other_results = @activity.results.where.not(id: @result.id)
          if to < from
            other_results.where(position: to...from).update_all('position = position + 1')
          else
            other_results.where(position: (from + 1)..to).update_all('position = position - 1')
          end
        end

        def find_activity
          @activity = manageable_activities.find(params.expect(:activity_id))
        end

        def find_result
          @result = @activity.results.find(params.expect(:id))
        end

        def authorize_manager!
          subject = @result || Result.new(activity: @activity)
          action = %w[reorder drop_time drop_athlete].include?(action_name) ? :update : action_name.to_sym
          allowed =
            Volunteer.exists?(activity: @activity, athlete: current_user.athlete, role: Volunteer::MANAGER_ROLES) &&
            Ability.new(current_user).can?(action, subject)
          raise Forbidden unless allowed
        end
      end
    end
  end
end
