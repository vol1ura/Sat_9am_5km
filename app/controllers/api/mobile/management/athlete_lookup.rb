# frozen_string_literal: true

module API
  module Mobile
    module Management
      module AthleteLookup
        extend ActiveSupport::Concern

        class AthleteNotFound < StandardError; end

        included do
          rescue_from(AthleteNotFound) { render json: { error: 'athlete_not_found' }, status: :unprocessable_content }
        end

        private

        def athlete_from_code(raw_code)
          return if raw_code.blank?

          code = raw_code.to_s.delete_prefix('A').to_i
          raise AthleteNotFound unless code.positive?

          Athlete.find_by(**Athlete::PersonalCode.new(code).to_params) || raise(AthleteNotFound)
        end
      end
    end
  end
end
