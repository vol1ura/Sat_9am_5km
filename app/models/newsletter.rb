# frozen_string_literal: true

class Newsletter < ApplicationRecord
  has_one_attached :picture do |attachable|
    attachable.variant :web, resize_to_limit: [1000, 1000], preprocessed: true
  end

  validates :body, presence: true
  validates :picture,
            content_type: %i[png jpeg webp],
            size: { less_than: 2.megabytes },
            if: -> { attachment_changes.key?('picture') }
end
