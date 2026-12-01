# frozen_string_literal: true

module API
  module Cup
    class AthletesController < ApplicationController
      MAX_SEARCH = 20

      def search
        @athletes = Athlete.lookup(params[:q]).includes(:event, :club).limit(MAX_SEARCH).to_a
        @volunteering_by_role = volunteering_by_role(@athletes.map(&:id))
      end

      private

      def volunteering_by_role(athlete_ids)
        return {} if athlete_ids.empty?

        grouped = Volunteer.published.where(athlete_id: athlete_ids).group(:athlete_id, :role).count

        grouped.each_with_object(Hash.new { |h, k| h[k] = {} }) do |((athlete_id, role), count), h|
          h[athlete_id][role] = count
        end
      end
    end
  end
end
