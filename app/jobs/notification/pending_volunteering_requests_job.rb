# frozen_string_literal: true

module Notification
  class PendingVolunteeringRequestsJob < ApplicationJob
    queue_as :low

    def perform
      since = 1.hour.ago
      pending = ::VolunteeringRequest.pending
      pending_counts = pending
        .where(created_at: since..)
        .where.not(activity_id: pending.where(created_at: ...since).select(:activity_id))
        .group(:activity_id)
        .count
      return if pending_counts.empty?

      ::Activity.where(id: pending_counts.keys).find_each do |activity|
        notify_managers activity, pending_counts.fetch(activity.id)
      end
    end

    private

    def notify_managers(activity, pending_count)
      recipients(activity).find_each do |user|
        Notification::PendingVolunteeringRequests.call activity, user, pending_count
      end
    end

    def recipients(activity)
      manager_athlete_ids = activity.volunteers.where(role: ::Volunteer::MANAGER_ROLES).select(:athlete_id)
      ::User
        .joins(:permissions, :athlete)
        .where(
          permissions: {
            subject_class: 'Volunteer',
            action: 'manage',
            event_id: activity.event_id,
          },
          athletes: { id: manager_athlete_ids },
        )
        .distinct
    end
  end
end
