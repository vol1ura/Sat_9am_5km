# frozen_string_literal: true

class Activity < ApplicationRecord
  audited except: [:token]
  has_associated_audits

  belongs_to :event

  has_many :results, dependent: :destroy
  has_many :athletes, through: :results
  has_many :volunteers, dependent: :destroy, inverse_of: :activity
  has_many :volunteering_requests, dependent: :destroy

  validates :date, presence: true
  validates :token, uniqueness: true, allow_nil: true
  validates_associated :volunteers, if: :will_save_change_to_date?

  before_update(if: :will_save_change_to_date?) { volunteering_requests.destroy_all }
  after_commit :postprocessing, if: :saved_change_to_published?

  scope :published, -> { where(published: true) }
  scope :unpublished, -> { where(published: false) }
  scope :in_country, ->(country_code) { joins(event: :country).where(country: { code: country_code }) }

  delegate :country, to: :event
  delegate :name, to: :event, prefix: true

  def self.ransackable_attributes(_auth_object = nil)
    %w[date event_id]
  end

  def volunteers_roster
    volunteers
      .joins("LEFT JOIN volunteering_positions vp ON vp.event_id = #{event_id} AND vp.role = volunteers.role")
      .order(:rank, :role, :comment)
  end

  def participants
    Athlete.where(id: results.select(:athlete_id)).or(Athlete.where(id: volunteers.select(:athlete_id))).distinct
  end

  def leader_result(gender)
    results.joins(:athlete).where(athlete: { gender: }).order(:position).first
  end

  def number
    @number ||= Activity.published.where(event_id:).where(date: ...date).size.next
  end

  def correct?
    subquery = results.left_joins(:athlete).select(
      'position, LEAD(position, 1) OVER (ORDER BY position) AS next_position, ' \
      'ROW_NUMBER() OVER (ORDER BY position) AS row_number, ' \
      'total_time, LEAD(total_time, 1) OVER (ORDER BY position) AS next_total_time, ' \
      'athlete_id, name, gender',
    ).to_sql
    Result
      .from("(#{subquery}) AS ext_results")
      .where(
        'total_time IS NULL OR next_position != position + 1 OR total_time > next_total_time OR ' \
        '(row_number = 1 AND position != 1) OR ' \
        '(athlete_id IS NOT NULL AND (name IS NULL OR gender IS NULL))',
      )
      .empty?
  end

  def doubled_results
    return Result.none if date.strftime('%-d.%-m') == '1.1'

    Result
      .where(athlete_id: results.select(:athlete_id))
      .where(activity_id: Activity.published.where(date:).where.not(id:).select(:id))
  end

  def mode_switchable?
    !published? && (token? || results.empty?)
  end

  def clear_live_results!
    event.update!(live_results: nil) if date.today?
  end

  def postprocessing
    return unless published

    ResultsProcessingJob.perform_later id
    AthletesAwardingJob.perform_later id
    EventRecordAwardingJob.perform_later event_id
    MinuteBingoAwardingJob.perform_later id
    BreakingTimeAwardingJob.perform_later id
    FivePlusAwardingJob.perform_later id
    AthleteStatsUpdateJob.set(wait: 10.minutes).perform_later participants.ids
    Notification::AfterActivityJob.perform_later id
  end
end
