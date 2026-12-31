# frozen_string_literal: true

module Notification
  class JubileeReminderJob < ApplicationJob
    queue_as :low

    def perform
      pred_thresholds = ::Badge.thresholds_for(:participating).transform_values { it.map(&:pred) }.transform_keys(&:to_s)

      pred_thresholds.each do |type, previous_counts|
        stats_key = type.pluralize
        badges = ::Badge.dataset_of(kind: :participating, type: type).index_by { it.info['threshold'].to_i }

        almost_jubilee_athletes(stats_key, previous_counts).find_each do |athlete|
          next unless (badge = badges[athlete.stats.dig(stats_key, 'count').next])

          JubileeReminder.call(athlete, type:, badge:)
        end
      end
    end

    private

    def almost_jubilee_athletes(stats_key, previous_counts)
      ::Athlete
        .joins(:event)
        .where(event: { active: true })
        .where('athletes.going_to_event_id IS NULL OR athletes.going_to_event_id = athletes.event_id')
        .where(id: recent_athlete_ids(stats_key))
        .where("(athletes.stats->?->'count')::integer IN (?)", stats_key, previous_counts)
        .includes(:user, event: :country)
    end

    def recent_athlete_ids(stats_key)
      model = stats_key == 'results' ? ::Result : ::Volunteer
      model.published.where(activity: { date: 6.days.ago.to_date.. }).select(:athlete_id)
    end
  end
end
