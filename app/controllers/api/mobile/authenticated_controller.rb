# frozen_string_literal: true

module API
  module Mobile
    class AuthenticatedController < API::Mobile::ApplicationController
      class Forbidden < StandardError; end

      rescue_from(Forbidden) { render json: { error: 'forbidden' }, status: :forbidden }

      before_action :require_mobile_user!

      attr_reader :current_mobile_session, :current_user

      private

      def manageable_activities
        Activity.unpublished.where(date: 2.weeks.ago.to_date..)
      end
    end
  end
end
