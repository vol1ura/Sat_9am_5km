# frozen_string_literal: true

class Result < ApplicationRecord
  audited associated_with: :activity, except: %i[informed personal_best first_run]

  belongs_to :activity, touch: true
  belongs_to :athlete, optional: true, touch: true

  validates :position, numericality: { greater_than_or_equal_to: 1, only_integer: true }
  validates :athlete_id, uniqueness: { scope: :activity_id }, allow_nil: true
  validate :total_time_format

  scope :published, -> { joins(:activity).where(activity: { published: true }) }

  def self.latest_published_for(athlete_ids)
    return none if athlete_ids.blank?

    published
      .select(Arel.sql('DISTINCT ON (results.athlete_id) results.*'))
      .where(athlete_id: athlete_ids, total_time: 1..)
      .order(Arel.sql('results.athlete_id, activity.date DESC, results.id DESC'))
      .preload(activity: :event)
  end

  delegate :date, to: :activity

  def self.parse_total_time(string)
    matcher = string.match(/(?:(?<h>\d+):)?(?<m>[0-5]\d):(?<s>[0-5]\d)/)
    raise ArgumentError, "Invalid time string format: #{string}" unless matcher

    (((matcher[:h].to_i * 60) + matcher[:m].to_i) * 60) + matcher[:s].to_i
  end

  def self.time_string(time, full: false)
    return 'xx:xx' unless time

    hours = time / 3600
    minutes = (time % 3600) / 60
    seconds = time % 60
    time_format = full || hours.positive? ? '%<h>02d:%<m>02d:%<s>02d' : '%<m>02d:%<s>02d'

    format time_format, h: hours, m: minutes, s: seconds
  end

  # `position` is the final place after saving. When `current` moves down, results in (old, new] shift up,
  # so the result lands after the one currently occupying `position`.
  def self.time_order_violated?(results, position:, total_time:, current: nil)
    boundary = moving_down?(position, current) ? position + 1 : position
    other_results = results.reject { |result| result.id == current&.id }
    time_out_of_order?(total_time, *neighbour_times(other_results, boundary))
  end

  def self.neighbour_times(results, boundary)
    before, after = results.select(&:total_time).sort_by(&:position).partition { |result| result.position < boundary }
    [before.last&.total_time, after.first&.total_time]
  end

  def self.moving_down?(position, current)
    current&.persisted? && position > current.position_in_database
  end
  private_class_method :neighbour_times, :moving_down?

  def self.time_out_of_order?(total_time, previous_time, next_time)
    return false unless total_time

    (previous_time.present? && total_time < previous_time) || (next_time.present? && total_time > next_time)
  end

  def time_string = self.class.time_string total_time

  def total_time=(time)
    @is_total_time_invalid = false
    value =
      if time.blank?
        nil
      elsif time.is_a? String
        self.class.parse_total_time time
      else
        time
      end

    super(value)
  rescue ArgumentError
    @is_total_time_invalid = true
    super(0)
  end

  def correct?
    return false unless total_time

    !athlete_id || (athlete.name.present? && athlete.gender.present?)
  end

  def swap_with_position!(target_position)
    current_athlete = athlete
    target_result = Result.find_by!(position: target_position, activity: activity)
    target_athlete = target_result.athlete
    transaction do
      without_auditing { target_result.update!(athlete: nil) }
      update!(athlete: target_athlete)
      target_result.update!(athlete: current_athlete)
    end
    target_result
  end

  def shift_attributes!(key)
    results = activity.results.includes(:athlete).where(position: position..).order(:position).to_a
    transaction do
      without_auditing do
        results.each_cons(2) do |res0, res1|
          value = res1.public_send(key)
          res1.update!(key => nil)
          res0.update!(key => value)
        end

        results.last.update!(key => nil) if results.one?
      end
    end
    results
  end

  def insert_new_result_above!
    transaction do
      activity.results.where(position: position..).update_all ['position = position + 1, updated_at = ?', Time.current]
      activity.results.create! position:
    end
  end

  private

  def total_time_format
    errors.add(:total_time, :invalid) if @is_total_time_invalid
  end
end
