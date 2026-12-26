# frozen_string_literal: true

class VolunteeringRequest < ApplicationRecord
  MANUAL_ONLY_ROLES = %w[
    director results_handler equipment_supplier public_relations other
    volunteer_coordinator food_maker designer event_preparation
  ].freeze

  belongs_to :activity, touch: true
  belongs_to :athlete, touch: true
  belongs_to :volunteer, optional: true
  belongs_to :reviewed_by, class_name: 'User', optional: true

  delegate :date, to: :activity

  enum :role, Volunteer.roles, instance_methods: false, validate: true
  enum :status, { pending: 0, accepted: 1, rejected: 2 }, validate: true

  scope :active, -> { where(status: %i[pending accepted]) }
  scope :on_date, ->(date) { joins(:activity).where(activities: { date: }) }

  after_commit :broadcast_refresh

  validates :athlete_id, uniqueness: { scope: %i[activity_id role] }
  validate :role_allows_volunteering_request, on: :create
  validate :single_active_volunteering_request_per_date, if: :active?

  def self.ransackable_attributes(_auth_object = nil)
    %w[activity_id athlete_id comment created_at id reviewed_at reviewed_by_id role status updated_at volunteer_id]
  end

  def self.manual_only_role?(role)
    MANUAL_ONLY_ROLES.include?(role.to_s)
  end

  def active?
    pending? || accepted?
  end

  private

  def role_allows_volunteering_request
    errors.add(:role, :manual_only) if self.class.manual_only_role?(role)
  end

  def single_active_volunteering_request_per_date
    return unless activity

    scope = self.class.active.on_date(date).where(athlete_id:)
    scope = scope.where.not(id:) if persisted?
    errors.add(:base, :single_active_volunteering_request_per_date) if scope.exists?
  end

  def broadcast_refresh = broadcast_refresh_later_to :volunteers_roster
end
