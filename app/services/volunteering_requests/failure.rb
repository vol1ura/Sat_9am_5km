# frozen_string_literal: true

module VolunteeringRequests
  class Failure < StandardError
    attr_reader :code

    def initialize(code)
      @code = code
      super(code.to_s)
    end

    def message
      I18n.t("volunteering_requests.errors.#{@code}")
    end
  end
end
