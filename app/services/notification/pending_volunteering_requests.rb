# frozen_string_literal: true

module Notification
  class PendingVolunteeringRequests < Base
    def initialize(activity, user, pending_count)
      @activity = activity
      @user = user
      @pending_count = pending_count
    end

    def call
      notify @user unless @user.notification_disabled? :volunteer_reminder
    end

    private

    def text
      country.localized(
        'notification.pending_volunteering_requests',
        first_name: @user.first_name,
        event_name: @activity.event_name,
        activity_date: I18n.l(@activity.date, format: :long, locale: country.locale),
        count: @pending_count,
        admin_link: admin_link,
      )
    end

    def country
      @country ||= @activity.country
    end

    def admin_link
      admin_activity_volunteering_requests_url(@activity, host: country.host)
    end
  end
end
