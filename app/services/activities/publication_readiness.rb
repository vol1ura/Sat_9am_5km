# frozen_string_literal: true

module Activities
  class PublicationReadiness < ApplicationService
    # `results` and `result_issues` let callers that already loaded the protocol skip the same checks in SQL.
    def initialize(activity, results: nil, result_issues: nil)
      @activity = activity
      @results = results
      @result_issues = result_issues
    end

    def call
      errors = []
      errors << 'already_published' if @activity.published?
      errors << 'automatic_mode_enabled' if @activity.token?
      errors << 'empty_protocol' if empty_protocol?
      errors << 'doubled_results' if @activity.doubled_results.exists?
      errors << 'incorrect_protocol' unless correct_protocol?
      errors << 'conflicting_volunteer_roles' if conflicting_volunteers?
      errors
    end

    private

    def empty_protocol?
      @results ? @results.empty? : @activity.results.empty?
    end

    def correct_protocol?
      @result_issues ? @result_issues.empty? : @activity.correct?
    end

    def conflicting_volunteers?
      Volunteer.incorrect_on_running_positions.exists?(activity: @activity) ||
        Volunteer.incorrect_on_non_running_positions.exists?(activity: @activity)
    end
  end
end
