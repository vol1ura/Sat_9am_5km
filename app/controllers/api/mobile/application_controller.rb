# frozen_string_literal: true

module API
  module Mobile
    class ApplicationController < ActionController::API
      respond_to :json
      around_action :switch_locale

      rescue_from(ActiveRecord::RecordNotFound) { head :not_found }

      rescue_from ActiveRecord::RecordInvalid do |error|
        render json: { error: 'validation_failed', details: error.record.errors.to_hash }, status: :unprocessable_content
      end

      rescue_from ActionController::ParameterMissing do |error|
        render json: { error: 'invalid_parameters', details: error.message }, status: :bad_request
      end

      private

      def switch_locale(&)
        locale = params[:locale]&.to_sym || I18n.default_locale

        I18n.with_locale(locale, &)
      end

      def authenticate_mobile_session!
        token = request.authorization.to_s.delete_prefix('Bearer ').presence
        @current_mobile_session = MobileSession.authenticate(token)
        @current_user = @current_mobile_session&.user
      end

      def require_mobile_session!
        authenticate_mobile_session!
        render json: { error: 'unauthorized' }, status: :unauthorized unless @current_mobile_session
      end

      def require_mobile_user!
        authenticate_mobile_session!
        render json: { error: 'unauthorized' }, status: :unauthorized unless @current_user
      end
    end
  end
end
