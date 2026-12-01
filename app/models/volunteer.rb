# frozen_string_literal: true

class Volunteer < ApplicationRecord
  audited associated_with: :activity, except: :informed

  belongs_to :activity, touch: true
  belongs_to :athlete, touch: true

  validates :role, presence: true
  validates :comment, length: { in: 4..40 }, allow_nil: true
  validates :athlete, uniqueness: { scope: :activity_id }
  validate :more_than_one_volunteering

  before_validation :squish_comment, if: :comment_changed?
  after_save_commit :update_athlete_going_to_event
  after_destroy_commit :reset_athlete_going_to_event
  after_commit :broadcast_refresh

  scope :published, -> { joins(:activity).where(activity: { published: true }) }

  enum :role, {
    director: 0, marshal: 1, timer: 2, photograph: 3, tokens: 4, scanner: 5,
    instructor: 6, marking_maker: 7, event_closer: 8, marking_picker: 9, cards_sorter: 10,
    bike_leader: 11, pacemaker: 12, results_handler: 13, equipment_supplier: 14, public_relations: 15,
    warm_up: 16, other: 17, attendant: 18, finish_maker: 19, volunteer_coordinator: 20,
    food_maker: 21, videographer: 22, designer: 23, event_preparation: 24
  }, suffix: true

  MANAGER_ROLES = %w[director results_handler].freeze

  delegate :date, to: :activity, allow_nil: true
  delegate :name, to: :athlete, allow_nil: true

  def self.incorrect_on_running_positions
    where(role: %i[event_closer pacemaker attendant])
      .where('EXISTS (SELECT 1 FROM results protocol WHERE protocol.activity_id = volunteers.activity_id)')
      .joins(<<~SQL.squish)
        LEFT JOIN results volunteer_results
          ON volunteer_results.activity_id = volunteers.activity_id
          AND volunteer_results.athlete_id = volunteers.athlete_id
      SQL
      .where(volunteer_results: { id: nil })
  end

  def self.incorrect_on_non_running_positions
    where(role: %i[marshal timer bike_leader])
      .where(<<~SQL.squish)
        EXISTS (
          SELECT 1
          FROM results r
          INNER JOIN activities result_activities ON result_activities.id = r.activity_id
          INNER JOIN activities volunteer_activities ON volunteer_activities.id = volunteers.activity_id
          WHERE r.athlete_id = volunteers.athlete_id
            AND result_activities.date = volunteer_activities.date
            AND result_activities.published = TRUE
        )
      SQL
  end

  private

  def more_than_one_volunteering
    other_volunteering =
      Volunteer.joins(:activity).where.not(activity_id:).where(athlete_id: athlete_id, activity: { date: })
    errors.add(:athlete, :more_than_one_volunteering) if other_volunteering.exists?
  end

  def squish_comment
    self.comment = comment&.squish.presence
  end

  def broadcast_refresh = broadcast_refresh_later_to :volunteers_roster

  def update_athlete_going_to_event
    return if should_not_update_athlete_going_to_event?

    if athlete_id_previously_changed? && athlete_id_previously_was
      Athlete.find(athlete_id_previously_was).update(going_to_event_id: nil)
    end
    athlete.update(going_to_event_id: activity.event_id) if athlete.going_to_event_id != activity.event_id
  end

  def reset_athlete_going_to_event
    return if should_not_update_athlete_going_to_event?

    athlete.update(going_to_event_id: nil) if athlete.going_to_event_id
  end

  def should_not_update_athlete_going_to_event?
    activity.published || date <= Date.current || date > Date.current.next_occurring(:saturday)
  end
end
