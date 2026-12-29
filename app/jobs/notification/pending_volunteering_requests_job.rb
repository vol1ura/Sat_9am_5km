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
      manager_athlete_ids = activity.volunteers.where(role: ::Volunteer::MANAGER_ROLES).select(:athlete_id)

      ::User.joins(:athlete).where(athletes: { id: manager_athlete_ids }).includes(:permissions).find_each do |user|
        next unless can_manage_volunteering?(activity, user)

        Notification::PendingVolunteeringRequests.call activity, user, pending_count
      end
    end

    def can_manage_volunteering?(activity, user)
      return true if user.admin?

      user.permissions.any? do |permission|
        permission.subject_class == 'Volunteer' && permission.action == 'manage' && permission.event_id == activity.event_id
      end
    end
  end
end
