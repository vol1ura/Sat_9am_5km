# frozen_string_literal: true

RSpec.describe '/api/mobile/activities/:activity_id/volunteers' do
  let(:user) { create(:user, :admin, :with_athlete) }
  let(:activity) { create(:activity, published: false, date: Date.current) }
  let(:headers) do
    _session, token = MobileSession.issue_for!(user)
    { 'Authorization' => "Bearer #{token}" }
  end

  before { create(:volunteer, athlete: user.athlete, activity: activity, role: :director) }

  describe 'POST /api/mobile/activities/:activity_id/volunteers' do
    subject(:create_volunteer) do
      post(
        "/api/mobile/activities/#{activity.id}/volunteers",
        params: { athlete_code: athlete.code, role: :marshal, comment: 'Course marshal' },
        headers: headers,
        as: :json,
      )
    end

    let(:athlete) { create(:athlete) }

    it 'creates a volunteer' do
      expect { create_volunteer }.to change(activity.volunteers, :count).by(1)
      expect(response).to have_http_status :created
      expect(activity.volunteers.find_by(athlete:)).to have_attributes(role: 'marshal', comment: 'Course marshal')
    end
  end

  describe 'PATCH /api/mobile/activities/:activity_id/volunteers/:id' do
    subject(:update_volunteer) do
      patch(
        "/api/mobile/activities/#{activity.id}/volunteers/#{volunteer.id}",
        params: { role: :timer, comment: 'Finish line timer' },
        headers: headers,
        as: :json,
      )
    end

    let!(:volunteer) { create(:volunteer, activity: activity, athlete: create(:athlete), role: :marshal) }

    it 'updates the volunteer' do
      expect { update_volunteer }.to change { volunteer.reload.role }.from('marshal').to('timer')
      expect(response).to have_http_status :no_content
      expect(volunteer.comment).to eq 'Finish line timer'
    end
  end

  describe 'DELETE /api/mobile/activities/:activity_id/volunteers/:id' do
    subject(:destroy_volunteer) do
      delete "/api/mobile/activities/#{activity.id}/volunteers/#{volunteer.id}", headers: headers, as: :json
    end

    let!(:volunteer) { create(:volunteer, activity: activity, athlete: create(:athlete), role: :marshal) }

    it 'destroys the volunteer' do
      expect { destroy_volunteer }.to change(Volunteer, :count).by(-1)
      expect(response).to have_http_status :no_content
    end
  end
end
