# frozen_string_literal: true

module Activities
  class ResultIssues < ApplicationService
    def initialize(results)
      @results = results.sort_by(&:position)
      @issues = {}
    end

    def call
      @results.each_with_index do |result, index|
        add(result, 'missing_time') unless result.total_time
        add(result, 'incomplete_athlete') if incomplete_athlete?(result.athlete)
        add(result, 'position_gap') if result.position != (index.zero? ? 1 : @results[index - 1].position + 1)
      end
      detect_time_order
      @issues
    end

    private

    def detect_time_order
      @results.select(&:total_time).each_cons(2) do |previous, result|
        add(result, 'time_order') if result.total_time < previous.total_time
      end
    end

    def incomplete_athlete?(athlete)
      athlete && (athlete.name.blank? || athlete.gender.blank?)
    end

    def add(result, code)
      (@issues[result.id] ||= []) << code
    end
  end
end
