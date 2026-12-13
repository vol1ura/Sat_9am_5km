# frozen_string_literal: true

module Notification
  class Base < ApplicationService
    include Rails.application.routes.url_helpers

    private

    def notify(user, **)
      if user.email
        Channel::Email.deliver user, text:, **
      elsif user.telegram_id
        Channel::Telegram.deliver user, text:, **
      else
        return false
      end

      true
    rescue StandardError => e
      Rollbar.error e, user_id: user.id
      false
    end

    # simplecov:disable
    # Notification message
    def text
      raise NotImplementedError, "Method 'text' must be implemented in the final class"
    end
    # simplecov:enable
  end
end
