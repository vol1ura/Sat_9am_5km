# frozen_string_literal: true

module Events
  class VolunteerRoster
    Slot = Data.define(:kind, :volunteer, :volunteering_request, :index, :state) do
      def volunteer? = kind == :volunteer
      def pending? = kind == :pending
      def empty? = kind == :empty
    end

    RoleGroup = Data.define(:role, :position, :slots)

    Viewer = Data.define(
      :user,
      :athlete,
      :staff,
      :active_volunteering_request,
      :volunteer,
      :rejected_roles,
      :volunteering_request_allowed,
    ) do
      def signed_in? = user.present?
      def anonymous? = !signed_in?
      def staff? = staff
      def rejected_role?(role) = rejected_roles.include?(role.to_s)
    end

    attr_reader :role_groups, :viewer

    def initialize(activity:, event:, current_user:, staff:)
      @activity = activity
      @event = event
      @volunteers = activity.volunteers.includes(:athlete).to_a
      @pending_volunteering_requests = activity.volunteering_requests
        .pending
        .includes(:athlete)
        .order(:created_at, :id)
        .to_a
      @positions = event.volunteering_positions.order(:rank).to_a
      @viewer = build_viewer(current_user, staff)
      @role_groups = build_role_groups
    end

    def pending_volunteering_requests_count
      @pending_volunteering_requests.size
    end

    private

    def build_viewer(user, staff)
      return empty_viewer(staff) unless user

      athlete = user.athlete
      return empty_viewer(staff, user:) unless athlete

      build_athlete_viewer(user, athlete, staff)
    end

    def build_athlete_viewer(user, athlete, staff)
      active_volunteering_request = find_active_volunteering_request(athlete)
      volunteer = find_volunteer(athlete)

      Viewer.new(
        user: user,
        athlete: athlete,
        staff: staff,
        active_volunteering_request: active_volunteering_request,
        volunteer: volunteer,
        rejected_roles: rejected_roles(athlete),
        volunteering_request_allowed: volunteering_request_allowed?(staff, active_volunteering_request, volunteer),
      )
    end

    def find_active_volunteering_request(athlete)
      VolunteeringRequest.active
        .on_date(@activity.date)
        .where(athlete_id: athlete.id)
        .order(:id)
        .first
    end

    def find_volunteer(athlete)
      Volunteer
        .joins(:activity)
        .where(athlete_id: athlete.id, activity: { date: @activity.date })
        .order(:id)
        .first
    end

    def rejected_roles(athlete)
      VolunteeringRequest.rejected
        .where(athlete_id: athlete.id, activity_id: @activity.id)
        .pluck(:role)
        .to_set
    end

    def volunteering_request_allowed?(staff, active_volunteering_request, volunteer)
      !staff && !@activity.published? && @activity.date >= Date.current &&
        active_volunteering_request.nil? && volunteer.nil?
    end

    def empty_viewer(staff, user: nil)
      Viewer.new(
        user: user,
        athlete: nil,
        staff: staff,
        active_volunteering_request: nil,
        volunteer: nil,
        rejected_roles: Set.new,
        volunteering_request_allowed: false,
      )
    end

    def build_role_groups
      groups = @positions.map do |position|
        build_group(position.role, position)
      end
      known_roles = @positions.to_set(&:role)
      extra_roles = (@volunteers.map(&:role) + @pending_volunteering_requests.map(&:role)).uniq.reject do |role|
        known_roles.include?(role)
      end
      groups + extra_roles.sort.map { |role| build_group(role, nil) }
    end

    def build_group(role, position)
      entries = entries_for(role)
      slots = build_slots(entries, [position&.number.to_i, entries.size].max)
      slots = mark_empty_slots(slots, role)
      RoleGroup.new(role:, position:, slots:)
    end

    def entries_for(role)
      volunteers = @volunteers.select { |volunteer| volunteer.role == role }
        .sort_by { |volunteer| volunteer.comment.to_s }
      volunteering_requests = @pending_volunteering_requests.select do |volunteering_request|
        volunteering_request.role == role
      end
      volunteers.map { |volunteer| [:volunteer, volunteer] } +
        volunteering_requests.map { |volunteering_request| [:pending, volunteering_request] }
    end

    def build_slots(entries, rows_count)
      Array.new(rows_count) do |index|
        kind, record = entries[index]
        Slot.new(
          kind: kind || :empty,
          volunteer: kind == :volunteer ? record : nil,
          volunteering_request: kind == :pending ? record : nil,
          index: index,
          state: nil,
        )
      end
    end

    def mark_empty_slots(slots, role)
      index = slots.index(&:empty?)
      state = empty_slot_state(role)
      return slots unless index && state

      slots.dup.tap { |updated| updated[index] = slots[index].with(state:) }
    end

    def empty_slot_state(role)
      return if @viewer.staff?
      return :manual if VolunteeringRequest.manual_only_role?(role)
      return :rejected if @viewer.rejected_role?(role)

      :apply if @viewer.volunteering_request_allowed
    end
  end
end
