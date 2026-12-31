# frozen_string_literal: true

module Notification
  class JubileeReminder < Base
    def initialize(athlete, type:, badge:)
      @athlete = athlete
      @type = type
      @badge = badge
    end

    def call
      return if !user || user.notification_disabled?(:badge)

      notify user, disable_web_page_preview: true
    end

    private

    def text
      country.localized(
        "notification.jubilee_reminder.#{@type}",
        first_name: user.first_name,
        threshold: @badge.info['threshold'].to_i,
        count: @athlete.stats.dig(@type.pluralize, 'count'),
        event_name: event.name,
        event_url: event_url(event.code_name, host: country.host),
        badge_name: I18n.with_locale(country.locale) { @badge.name },
        badge_url: badge_url(@badge, host: country.host),
      )
    end

    def user = @athlete.user

    def event = @athlete.event

    def country = event.country
  end
end
