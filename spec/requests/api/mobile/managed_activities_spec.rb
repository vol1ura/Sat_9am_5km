# frozen_string_literal: true

RSpec.describe '/api/mobile/activities' do
  let(:user) { create(:user, :admin, :with_athlete) }
  let(:activity) { create(:activity, published: false, date: Date.tomorrow) }
  let(:headers) do
    _session, token = MobileSession.issue_for!(user)
    { 'Authorization' => "Bearer #{token}" }
  end

  before { create(:volunteer, athlete: user.athlete, activity: activity, role: :director) }

  describe 'GET /api/mobile/activities/upcoming' do
    let(:later_activity) { create(:activity, published: false, date: 2.days.from_now.to_date) }
    let(:expected_activity_summary) do
      {
        'id' => activity.id,
        'date' => activity.date.iso8601,
        'event' => activity.event.slice(:id, :name, :town).stringify_keys,
        'role' => 'director',
      }
    end

    it 'returns activity summaries ordered by date with the current volunteer role' do
      create(:volunteer, athlete: user.athlete, activity: later_activity, role: :marshal)

      get '/api/mobile/activities/upcoming', headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.pluck('id')).to eq [activity.id, later_activity.id]
      expect(response.parsed_body.first).to eq(expected_activity_summary)
      expect(response.parsed_body.second['role']).to eq 'marshal'
    end

    it 'does not return an activity unavailable to the current volunteer' do
      create(:activity, published: false, date: Date.tomorrow)

      get '/api/mobile/activities/upcoming', headers: headers, as: :json

      expect(response.parsed_body.pluck('id')).to eq [activity.id]
    end

    it 'returns an empty array when there are no upcoming activities' do
      Volunteer.where(activity: activity, athlete: user.athlete).delete_all

      get '/api/mobile/activities/upcoming', headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq []
    end
  end

  describe 'GET /api/mobile/activities/:id' do
    it 'does not expose the activity token before the event date' do
      activity.update!(token: SecureRandom.uuid)

      get "/api/mobile/activities/#{activity.id}", headers: headers, as: :json

      expect(response.parsed_body['automatic']).to be true
      expect(response.parsed_body['activity_token']).to be_nil
    end

    it 'returns all volunteer roles translated into the requested locale' do
      get "/api/mobile/activities/#{activity.id}", params: { locale: :en }, headers: headers, as: :json

      expect(response.parsed_body['volunteer_roles']).to include(
        { 'value' => 'director', 'label' => 'Director' },
      )
      expect(response.parsed_body['volunteer_roles'].pluck('value')).to eq(Volunteer.roles.keys)
    end

    it 'exposes the activity token to a director on the event date' do
      activity.update!(date: Date.current, token: SecureRandom.uuid)

      get "/api/mobile/activities/#{activity.id}", headers: headers, as: :json

      expect(response.parsed_body['activity_token']).to eq activity.token
    end

    it 'does not expose results or management to a non-director volunteer' do
      create(:result, activity:)
      activity.volunteers.find_by(athlete: user.athlete).update!(role: :marshal)

      get "/api/mobile/activities/#{activity.id}", headers: headers, as: :json

      expect(response.parsed_body.dig('capabilities', 'manage_results')).to be false
      expect(response.parsed_body['results']).to eq []
    end

    it 'allows access to an unpublished activity exactly two weeks old' do
      activity.update!(date: 2.weeks.ago.to_date)

      get "/api/mobile/activities/#{activity.id}", headers: headers, as: :json

      expect(response).to have_http_status(:ok)
    end

    it 'does not allow access to an activity older than two weeks' do
      activity.update!(date: 15.days.ago.to_date)

      get "/api/mobile/activities/#{activity.id}", headers: headers, as: :json

      expect(response).to have_http_status(:not_found)
    end

    it 'does not allow access to a published activity' do
      activity.update!(published: true)

      get "/api/mobile/activities/#{activity.id}", headers: headers, as: :json

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'PATCH /api/mobile/activities/:id/mode' do
    it 'rejects a stale revision when changing mode' do
      patch "/api/mobile/activities/#{activity.id}/mode",
            params: { automatic: true, revision: 1.day.ago.iso8601(6) },
            headers: headers,
            as: :json

      expect(response).to have_http_status(:conflict)
    end
  end
end
