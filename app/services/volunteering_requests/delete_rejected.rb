# frozen_string_literal: true

module VolunteeringRequests
  class DeleteRejected < ApplicationService
    def initialize(volunteering_request)
      @volunteering_request = volunteering_request
    end

    def call
      ActiveRecord::Base.transaction do
        Activity.lock.find(@volunteering_request.activity_id)
        volunteering_request = VolunteeringRequest.lock.find(@volunteering_request.id)
        raise Failure, :not_rejected unless volunteering_request.rejected?

        volunteering_request.destroy!
      end
    end
  end
end
