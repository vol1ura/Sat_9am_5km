# frozen_string_literal: true

module VolunteeringRequests
  class Create < ApplicationService
    def initialize(activity:, athlete:, role:, comment: nil)
      @activity = activity
      @athlete = athlete
      @role = role.to_s
      @comment = comment.to_s.strip.presence
    end

    def call
      raise Failure, :invalid_role unless Volunteer.roles.key?(@role)
      raise Failure, :manual_only if VolunteeringRequest.manual_only_role?(@role)

      ActiveRecord::Base.transaction do
        activity = Activity.lock.find(@activity.id)
        athlete = Athlete.lock.find(@athlete.id)

        ensure_available!(activity, athlete)
        VolunteeringRequest.create!(activity: activity, athlete: athlete, role: @role, comment: @comment)
      end
    end

    private

    def ensure_available!(activity, athlete)
      raise Failure, :not_available if activity.published? || activity.date < Date.current

      raise Failure, :date_busy if date_busy?(athlete, activity)
      raise Failure, :already_volunteer if volunteer_on_date?(athlete, activity.date)

      position = VolunteeringPosition.find_by(event_id: activity.event_id, role: @role)
      raise Failure, :role_unavailable unless position
      if VolunteeringRequest.rejected.exists?(athlete: athlete, activity: activity, role: @role)
        raise Failure, :role_rejected
      end
      raise Failure, :position_taken if occupied_places(activity) >= position.number
    end

    def date_busy?(athlete, activity)
      VolunteeringRequest.active.on_date(activity.date).exists?(athlete_id: athlete.id)
    end

    def volunteer_on_date?(athlete, date)
      Volunteer.joins(:activity).exists?(athlete: athlete, activity: { date: })
    end

    def occupied_places(activity)
      volunteers = Volunteer.where(activity: activity, role: @role).count
      pending = VolunteeringRequest.pending.where(activity: activity, role: @role).count
      volunteers + pending
    end
  end
end
