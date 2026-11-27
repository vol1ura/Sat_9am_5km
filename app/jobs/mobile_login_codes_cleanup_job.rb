# frozen_string_literal: true

class MobileLoginCodesCleanupJob < ApplicationJob
  queue_as :low

  def perform
    MobileLoginCode.where(expires_at: ..1.day.ago).delete_all
  end
end
