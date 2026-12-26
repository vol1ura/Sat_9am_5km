# frozen_string_literal: true

module Notification
  class VolunteeringRequestJob < ApplicationJob
    DECISIONS = %w[accepted rejected].freeze

    queue_as :low

    def perform(volunteering_request_id, decision)
      return unless decision.in?(DECISIONS)

      volunteering_request = ::VolunteeringRequest.find volunteering_request_id
      Notification::VolunteeringRequest.call volunteering_request, decision
    end
  end
end
