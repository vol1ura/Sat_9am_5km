# frozen_string_literal: true

module VolunteeringRequests
  class Reject < ApplicationService
    def initialize(volunteering_request, reviewer: nil)
      @volunteering_request = volunteering_request
      @reviewer = reviewer
    end

    def call
      volunteering_request = ActiveRecord::Base.transaction do
        Activity.lock.find(@volunteering_request.activity_id)
        volunteering_request = VolunteeringRequest.lock.find(@volunteering_request.id)
        raise Failure, :not_pending unless volunteering_request.pending?

        volunteering_request.update!(
          status: :rejected,
          reviewed_by: @reviewer,
          reviewed_at: Time.current,
        )
        volunteering_request
      end

      Notification::VolunteeringRequestJob.perform_later(volunteering_request.id, 'rejected')
      volunteering_request
    end
  end
end
