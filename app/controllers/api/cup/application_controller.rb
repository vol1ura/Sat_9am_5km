# frozen_string_literal: true

module API
  module Cup
    class ApplicationController < ActionController::API
      respond_to :json
      before_action :authorize_request

      rescue_from(ActiveRecord::RecordNotFound) { head :not_found }

      private

      def authorize_request
        expected_key = Rails.application.credentials.dig(:cup, :api_key).to_s
        return render(json: { error: 'Service misconfigured' }, status: :service_unavailable) if expected_key.blank?

        supplied_key = request.headers['Authorization'].to_s.delete_prefix('Bearer ').strip
        render json: { error: 'Unauthorized' }, status: :unauthorized unless supplied_key == expected_key
      end
    end
  end
end
