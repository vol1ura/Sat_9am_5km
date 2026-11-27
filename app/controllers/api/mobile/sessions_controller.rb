# frozen_string_literal: true

module API
  module Mobile
    class SessionsController < ApplicationController
      before_action :authenticate_session!, only: :destroy

      def otp
        user = eligible_user
        code = MobileLoginCode.request_for!(user) if user
        MobileLoginMailer.with(user:, code:).login_code.deliver_later if code

        head :accepted
      end

      def create
        user = eligible_user
        return invalid_code unless user

        login_code = user.mobile_login_codes.active.order(created_at: :desc).first
        return invalid_code unless login_code&.consume!(params.expect(:otp_code))

        mobile_session, token = issue_session(user)
        render json: session_payload(user.athlete, mobile_session, token), status: :created
      end

      def destroy
        @mobile_session.revoke!
        head :no_content
      end

      private

      def authenticate_session!
        token = request.authorization.to_s.delete_prefix('Bearer ').presence
        @mobile_session = MobileSession.authenticate(token)
        render json: { error: 'unauthorized' }, status: :unauthorized unless @mobile_session
      end

      def issue_session(user)
        MobileSession.issue_for!(user, device_name: params[:device_name])
      end

      def session_payload(athlete, mobile_session, token)
        {
          token: token,
          expires_at: mobile_session.expires_at,
          athlete_code: athlete.code,
        }
      end

      def eligible_user
        user = User.find_by(email: params.expect(:email).to_s.downcase.strip)
        user if user&.confirmed?
      end

      def invalid_code
        render json: { error: 'invalid_otp_code' }, status: :unauthorized
      end
    end
  end
end
