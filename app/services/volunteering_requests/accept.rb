# frozen_string_literal: true

module VolunteeringRequests
  class Accept < ApplicationService
    def initialize(volunteering_request, reviewer: nil)
      @volunteering_request = volunteering_request
      @reviewer = reviewer
    end

    def call
      volunteering_request = ActiveRecord::Base.transaction do
        Activity.lock.find(@volunteering_request.activity_id)
        volunteering_request = VolunteeringRequest.lock.find(@volunteering_request.id)
        raise Failure, :not_pending unless volunteering_request.pending?

        accept!(volunteering_request)
      end

      Notification::VolunteeringRequestJob.perform_later(volunteering_request.id, 'accepted')
      volunteering_request
    end

    private

    def accept!(volunteering_request)
      activity = volunteering_request.activity
      position = VolunteeringPosition.find_by(event_id: activity.event_id, role: volunteering_request.role)
      raise Failure, :role_unavailable unless position

      athlete = Athlete.lock.find(volunteering_request.athlete_id)
      ensure_place_available!(volunteering_request, position)
      ensure_athlete_available!(volunteering_request, athlete)

      volunteer = Volunteer.create!(activity: activity, athlete: athlete, role: volunteering_request.role)
      volunteering_request.update!(
        status: :accepted,
        volunteer: volunteer,
        reviewed_by: @reviewer,
        reviewed_at: Time.current,
      )
      volunteering_request
    end

    def ensure_place_available!(volunteering_request, position)
      volunteers = Volunteer.where(activity: volunteering_request.activity, role: volunteering_request.role).count
      other_pending = VolunteeringRequest.pending
        .where(activity: volunteering_request.activity, role: volunteering_request.role)
        .where.not(id: volunteering_request.id)
        .count
      raise Failure, :position_taken if volunteers + other_pending >= position.number
    end

    def ensure_athlete_available!(volunteering_request, athlete)
      already_volunteer =
        Volunteer.exists?(activity: volunteering_request.activity, athlete: athlete) ||
        Volunteer.joins(:activity).exists?(athlete: athlete, activity: { date: volunteering_request.date })
      raise Failure, :already_volunteer if already_volunteer
    end
  end
end
