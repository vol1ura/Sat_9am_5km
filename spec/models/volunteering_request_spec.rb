# frozen_string_literal: true

RSpec.describe VolunteeringRequest do
  describe 'validations' do
    let(:athlete) { create(:athlete) }
    let(:activity) { create(:activity, date: Date.tomorrow, published: false) }
    let(:other_activity) { create(:activity, date: activity.date, published: false) }

    it 'does not allow manual-only roles' do
      volunteering_request = build(:volunteering_request, role: 'director')
      expect(volunteering_request).not_to be_valid
      expect(volunteering_request.errors).to be_added(:role, :manual_only)
    end

    it 'allows only one active application for an athlete per date across events' do
      create(:volunteering_request, athlete:, activity:)
      second = build(:volunteering_request, athlete: athlete, activity: other_activity)

      expect(second).not_to be_valid
      expect(second.errors).to be_added(:base, :single_active_volunteering_request_per_date)
    end

    it 'allows another application on the same date after rejection' do
      create(:volunteering_request, :rejected, athlete:, activity:)
      second = build(:volunteering_request, athlete: athlete, activity: other_activity)

      expect(second).to be_valid
    end
  end
end
