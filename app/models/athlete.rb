# frozen_string_literal: true

class Athlete < ApplicationRecord
  include PgSearch::Model

  pg_search_scope(
    :search_by_name,
    against: :name,
    using: { trigram: { threshold: 0.7, word_similarity: true } },
    ranked_by: ':trigram',
  )

  audited associated_with: :user, max_audits: 20, except: %i[stats going_to_event_id personal_bests]

  PARKZHRUN_BORDER = 690_000_000
  SAT_9AM_5KM_BORDER = 770_000_000
  FIVE_VERST_BORDER = 790_000_000
  RUN_PARK_BORDER = 7_000_000_000

  RAGE_BADGE_LIMIT = 3
  PERSONAL_BEST_DISTANCES = %i[10k half_marathon marathon].freeze

  PersonalCode = Data.define(:code) do
    def code_type
      if code < PARKZHRUN_BORDER
        :parkrun_code
      elsif code < SAT_9AM_5KM_BORDER
        :parkzhrun_code
      elsif code > RUN_PARK_BORDER
        :runpark_code
      elsif code > FIVE_VERST_BORDER
        :fiveverst_code
      else
        :id
      end
    end

    def id
      code.between?(SAT_9AM_5KM_BORDER, FIVE_VERST_BORDER) ? code - SAT_9AM_5KM_BORDER : code
    end

    def to_params
      { code_type => id }
    end
  end

  belongs_to :club, optional: true
  belongs_to :user, optional: true
  belongs_to :event, optional: true
  belongs_to :going_to_event, class_name: 'Event', optional: true

  has_one :team_member, dependent: :destroy
  has_many :trophies, dependent: :destroy
  has_many :badges, through: :trophies
  has_many :results, dependent: :nullify
  has_many :published_results, -> { where(activity_id: Activity.published.select(:id)) },
           dependent: :nullify, class_name: 'Result', inverse_of: :athlete
  has_many :published_volunteering, -> { where(activity_id: Activity.published.select(:id)) },
           dependent: :destroy, class_name: 'Volunteer', inverse_of: :athlete
  has_many :activities, through: :results
  has_many :events, through: :activities
  has_many :volunteering, -> { published.order(date: :desc) },
           dependent: :destroy, class_name: 'Volunteer', inverse_of: :athlete

  has_many :friendships, dependent: :destroy
  has_many :friends, through: :friendships
  has_many :inverse_friendships, class_name: 'Friendship', foreign_key: :friend_id, dependent: :destroy,
                                 inverse_of: :friend
  has_many :followers, through: :inverse_friendships, source: :athlete

  validates :parkrun_code,
            uniqueness: true,
            numericality: { only_integer: true, less_than: PARKZHRUN_BORDER },
            allow_nil: true
  validates :fiveverst_code,
            uniqueness: true,
            numericality: { only_integer: true, greater_than: FIVE_VERST_BORDER, less_than: RUN_PARK_BORDER },
            allow_nil: true
  validates :runpark_code,
            uniqueness: true,
            numericality: { only_integer: true, greater_than: RUN_PARK_BORDER },
            allow_nil: true
  validates :parkzhrun_code,
            uniqueness: true,
            numericality: { only_integer: true, greater_than: PARKZHRUN_BORDER, less_than: SAT_9AM_5KM_BORDER },
            allow_nil: true
  validate :personal_bests_format

  enum :gender, { male: 'male', female: 'female' }

  before_save :remove_name_extra_spaces, if: :will_save_change_to_name?
  before_destroy(prepend: true) { results.update_all personal_best: false, first_run: false }
  after_save { Club.where(id: saved_change_to_club_id.compact).touch_all if saved_change_to_club_id? }
  after_commit :refresh_home_trophies, if: :saved_change_to_event_id?

  store_accessor :personal_bests, *PERSONAL_BEST_DISTANCES, prefix: :personal_best

  def self.lookup(query)
    query = query.to_s.strip
    return none if query.length < 3

    if query.match?(/\A\d+\z/)
      where(**PersonalCode.new(query.to_i).to_params)
    else
      search_by_name(query)
    end
  end

  def self.find_or_scrape_by_code!(code)
    personal_code = PersonalCode.new code
    code_type = personal_code.code_type
    athlete = find_by personal_code.to_params
    return athlete if athlete && (athlete.name || code_type == :id)
    return create if code_type == :id

    athlete_name = Athletes::FindNameService.call personal_code
    athlete ||= new
    athlete.update! name: athlete_name, **personal_code.to_params
    athlete
  end

  def self.ids_by_personal_code(codes)
    parsed = codes.map { |code| PersonalCode.new(code) }
    return [] if parsed.empty?

    found = athletes_for_personal_codes(parsed).to_a
    parsed.filter_map { |personal| match_personal_code(found, personal) }
  end

  def self.athletes_for_personal_codes(parsed)
    scopes = parsed.group_by(&:code_type).map { |type, items| where(type => items.map(&:id)) }
    (scopes.reduce(:or) || none).select(:id, :parkrun_code, :parkzhrun_code, :fiveverst_code, :runpark_code)
  end

  def self.match_personal_code(athletes, personal)
    athlete = athletes.find { |row| row.public_send(personal.code_type) == personal.id }
    [personal.code, athlete.id] if athlete
  end
  private_class_method :athletes_for_personal_codes, :match_personal_code

  def self.ransackable_attributes(_auth_object = nil)
    %w[
      club_id event_id id gender name parkrun_code fiveverst_code runpark_code updated_at created_at going_to_event_id
    ]
  end

  def code
    parkrun_code || runpark_code || fiveverst_code || (SAT_9AM_5KM_BORDER + id if id)
  end

  def award_by_rage_badge?
    last_total_times = results.published.order(date: :desc).limit(RAGE_BADGE_LIMIT).pluck(:total_time).compact

    last_total_times.size == RAGE_BADGE_LIMIT &&
      last_total_times.each_cons(2).all? { |next_time, prev_time| next_time < prev_time }
  end

  def award_by_five_plus_badge?
    initial_date = Date.current.saturday? ? Date.current : Date.tomorrow.prev_week(:saturday)
    Activity
      .where(id: results.select(:activity_id))
      .or(Activity.where(id: Volunteer.where(athlete: self).select(:activity_id)))
      .where(date: Array.new(5) { |k| initial_date - k.weeks })
      .published
      .select(:date)
      .distinct
      .size == 5
  end

  def friend?(friend)
    friendships.exists?(friend_id: friend.id)
  end

  def first_event_visit_dates
    result_dates = results.published.group('activity.event_id').minimum('activity.date')
    volunteer_dates = volunteering.unscope(:order).group('activity.event_id').minimum('activity.date')
    result_dates.merge(volunteer_dates) { |_event_id, result_date, volunteer_date| [result_date, volunteer_date].min }
  end

  def first_finish_seconds
    results.published
      .select(Arel.sql('DISTINCT ON (results.total_time % 60) results.*'))
      .order(Arel.sql('results.total_time % 60, activity.date ASC, results.id ASC'))
      .preload(:activity)
      .index_by { |result| result.total_time % 60 }
  end

  private

  def remove_name_extra_spaces
    trimmed_name = name.squish
    self.name = trimmed_name unless name == trimmed_name
  end

  def refresh_home_trophies
    trophies.joins(:badge).where(badge: { kind: :home_participating }).destroy_all
    HomeBadgeAwardingJob.perform_later(id) if event_id
  end

  def personal_bests_format
    personal_bests.symbolize_keys.each do |distance, time_string|
      unless distance.in?(PERSONAL_BEST_DISTANCES) &&
             (time_string.blank? || time_string.match?(/\A[01][0-9]:[0-5][0-9]:[0-5][0-9]\z/))
        errors.add(:"personal_best_#{distance}", :invalid)
      end
    end
  end
end
