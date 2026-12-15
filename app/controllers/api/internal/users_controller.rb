# frozen_string_literal: true

module API
  module Internal
    class UsersController < ApplicationController
      def auth_link
        user = User.find(params.expect(:user_id))
        Users::AuthToken.new(user).generate!

        render json: { link: auth_link_url(token: user.auth_token, host: "s95.#{params[:domain]}") }
      end

      def telegram_verification_code
        user = User.find(params.expect(:user_id))
        code = params.expect(:code).to_s
        return head :unprocessable_content unless user.confirmed? && code.match?(/\A\d{4}\z/)

        TelegramVerificationMailer.with(user:, code:).verification_code.deliver_later

        head :accepted
      end
    end
  end
end
