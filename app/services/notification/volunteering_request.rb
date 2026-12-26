# frozen_string_literal: true

module Notification
  class VolunteeringRequest < Base
    def initialize(volunteering_request, decision)
      @volunteering_request = volunteering_request
      @decision = decision
      @user = volunteering_request.athlete.user
    end

    def call
      return unless @user
      return if @user.notification_disabled?(:volunteer_reminder)

      notify @user
    end

    private

    def text
      country.localized(
        "notification.volunteering_request.#{@decision}",
        first_name: @user.first_name,
        event_name: activity.event_name,
        activity_date: I18n.l(activity.date, format: :long, locale: country.locale),
        volunteer_role: country.localized("activerecord.attributes.volunteer.roles.#{@volunteering_request.role}"),
        roster_link: roster_link,
      )
    end

    def activity
      @activity ||= @volunteering_request.activity
    end

    def country
      @country ||= activity.country
    end

    def roster_link
      volunteering_event_url(
        code_name: activity.event.code_name,
        activity_id: activity.id,
        host: country.host,
      )
    end
  end
end
