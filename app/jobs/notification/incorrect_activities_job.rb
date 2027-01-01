# frozen_string_literal: true

module Notification
  class IncorrectActivitiesJob < ApplicationJob
    queue_as :low

    def perform
      ::Activity.published.reject(&:correct?).each do |activity|
        message = build_message(activity)
        recipients(activity).compact.each { |user| User::Message.call user, message }
      end
    end

    private

    def recipients(activity)
      [*::User.where(role: %i[super_admin admin]), *::User.protocol_responsible(activity)]
    end

    def build_message(activity)
      "*Warning!* Protocol of activity ID=#{activity.id} at #{activity.date} is incorrect.\nPlease fix it."
    end
  end
end
