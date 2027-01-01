# frozen_string_literal: true

module Notification
  class DoubledResultsJob < ApplicationJob
    queue_as :low

    def perform
      results = doubled_results
      return if results.empty?

      message = results.map { |r| "ID=#{r[:athlete_id]} on #{r[:date]}" }.join("\n")
      recipients.find_each { |user| User::Message.call user, "Athletes with doubled results:\n#{message}" }
    end

    private

    def doubled_results
      ::Result
        .published
        .where.not(athlete_id: nil)
        .group(:athlete_id, :date).having('COUNT(results.id) > 1')
        .select(:athlete_id, :date)
        .load
    end

    def recipients
      ::User.where(role: %i[super_admin admin]).where.not("'other' = ANY(disabled_notifications)")
    end
  end
end
