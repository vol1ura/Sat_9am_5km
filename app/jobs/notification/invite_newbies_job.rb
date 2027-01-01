# frozen_string_literal: true

module Notification
  class InviteNewbiesJob < ApplicationJob
    queue_as :low

    def perform
      athlete_ids =
        ::Result
          .published
          .group(:athlete_id)
          .having("MIN(activity.date) #{1.week.ago.to_date.all_week.to_fs(:db)}")
          .select(:athlete_id)
      ::User
        .joins(:athlete)
        .where(athlete: { id: athlete_ids })
        .where.not("'after_activity' = ANY(disabled_notifications)")
        .find_each { |user| User::NewRunner.call user }
    end
  end
end
