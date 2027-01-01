# frozen_string_literal: true

class Event < ApplicationRecord
  AVAILABLE_TIMEZONES = ActiveSupport::TimeZone.all.map { |tz| tz.tzinfo.name }.uniq.freeze

  belongs_to :country
  has_many :activities, dependent: :destroy
  has_many :athletes, dependent: :nullify
  has_many :contacts, dependent: :destroy
  has_many :volunteering_positions, dependent: :destroy
  has_many(
    :going_athletes,
    class_name: 'Athlete',
    foreign_key: :going_to_event_id,
    dependent: :nullify,
    inverse_of: false,
  )

  has_one_attached :summer_image do |attachable|
    attachable.variant :full, resize_to_fill: [2800, 1060]
    attachable.variant :thumb, resize_to_fill: [1400, 530]
  end

  has_one_attached :winter_image do |attachable|
    attachable.variant :full, resize_to_fill: [2800, 1060]
    attachable.variant :thumb, resize_to_fill: [1400, 530]
  end

  has_one_attached :route_map

  validates :route_map,
            content_type: :json,
            size: { less_than: 100.kilobytes },
            if: -> { attachment_changes.key?('route_map') }

  validates :summer_image,
            content_type: %i[png jpeg webp],
            dimension: { width: { min: 2800 }, height: { min: 1060 } },
            size: { between: (150.kilobytes)..(5.megabytes) },
            if: -> { attachment_changes.key?('summer_image') }
  validates :winter_image,
            content_type: %i[png jpeg webp],
            dimension: { width: { min: 2800 }, height: { min: 1060 } },
            size: { between: (150.kilobytes)..(5.megabytes) },
            if: -> { attachment_changes.key?('winter_image') }

  validates :name, :code_name, :town, :place, :place_description, :description, presence: true
  validates :code_name, uniqueness: true, format: { with: /\A[a-z_]+\z/ }
  validates :timezone, presence: true, inclusion: { in: AVAILABLE_TIMEZONES }

  default_scope { order(:visible_order, :name) }

  scope :active, -> { where(active: true) }
  scope :in_country, ->(country_code) { where(country_id: Country.where(code: country_code).select(:id)) }
  scope :without_friends, -> { where.not(id: [4, 31]) }
  scope :with_main_image, -> { includes(Time.current.summer? ? :summer_image_attachment : :winter_image_attachment) }

  def self.ransackable_attributes(_auth_object = nil)
    %w[code_name country_id name town]
  end

  def self.authorized_for(user)
    return all if user.admin?

    where(id: user.permissions.where(subject_class: 'Activity').select(:event_id))
  end

  def timezone_object
    ActiveSupport::TimeZone[timezone]
  end

  def almost_jubilee_athletes_dataset(type, delta = 1)
    thresholds = Badge.thresholds_for(:participating)[type.singularize.to_sym].map { |x| x - delta }
    ds =
      athletes
        .where("(stats->?->'count')::integer in (?)", type, thresholds)
        .order(Arel.sql("stats->?->'count' DESC, updated_at DESC", type))
    return ds if delta > 1 || ds.present?

    almost_jubilee_athletes_dataset(type, delta.next)
  end

  def to_combobox_display = name
end
