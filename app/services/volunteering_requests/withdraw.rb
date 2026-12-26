# frozen_string_literal: true

module VolunteeringRequests
  class Withdraw < ApplicationService
    def initialize(volunteering_request, athlete:)
      @volunteering_request = volunteering_request
      @athlete = athlete
    end

    def call
      ActiveRecord::Base.transaction do
        Activity.lock.find(@volunteering_request.activity_id)
        volunteering_request = VolunteeringRequest.lock.find(@volunteering_request.id)

        raise Failure, :not_owner unless volunteering_request.athlete_id == @athlete.id
        raise Failure, :not_pending unless volunteering_request.pending?

        volunteering_request.destroy!
      end
    end
  end
end
