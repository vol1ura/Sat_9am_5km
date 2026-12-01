# frozen_string_literal: true

RSpec.describe '/api/mobile/activities/:activity_id/results' do
  let(:user) { create(:user, :admin, :with_athlete) }
  let(:activity) { create(:activity, published: false, date: Date.current) }
  let(:volunteer_role) { :director }
  let(:headers) do
    _session, token = MobileSession.issue_for!(user)
    { 'Authorization' => "Bearer #{token}" }
  end

  before { create(:volunteer, athlete: user.athlete, activity: activity, role: volunteer_role) }

  def protocol = activity.results.order(:position).pluck(:position, :total_time)

  describe 'POST /api/mobile/activities/:activity_id/results' do
    subject(:create_result) do
      post "/api/mobile/activities/#{activity.id}/results", params: params, headers: headers, as: :json
    end

    context 'with existing results' do
      before do
        create(:result, activity: activity, athlete: nil, position: 1, total_time: 20.minutes)
        create(:result, activity: activity, athlete: nil, position: 2, total_time: 22.minutes)
      end

      context 'when the position is taken' do
        let(:params) { { position: 2, total_time: '00:21:00' } }

        it 'rejects the result without changing other positions' do
          expect { create_result }.not_to change(Result, :count)
          expect(response).to have_http_status :unprocessable_content
          expect(response.parsed_body['error']).to eq 'position_taken'
          expect(protocol).to eq [[1, 20.minutes.to_i], [2, 22.minutes.to_i]]
        end
      end

      context 'when inserting into a taken position' do
        let(:params) { { position: 2, total_time: '00:20:00', insert: true } }

        it 'shifts the results from that position' do
          expect { create_result }.to change(Result, :count).by(1)
          expect(response).to have_http_status :created
          expect(protocol).to eq [[1, 20.minutes.to_i], [2, 20.minutes.to_i], [3, 22.minutes.to_i]]
        end
      end

      context 'when inserting with inconsistent time' do
        let(:params) { { position: 2, total_time: '00:23:00', insert: true } }

        it 'rejects the result without shifting' do
          expect { create_result }.not_to change(Result, :count)
          expect(response.parsed_body['error']).to eq 'inconsistent_time'
          expect(protocol).to eq [[1, 20.minutes.to_i], [2, 22.minutes.to_i]]
        end
      end

      context 'when time contradicts the previous result' do
        let(:params) { { position: 3, total_time: '00:19:00' } }

        it 'rejects the result without changing the protocol' do
          expect { create_result }.not_to change(Result, :count)
          expect(response).to have_http_status(:unprocessable_content)
          expect(response.parsed_body['error']).to eq 'inconsistent_time'
        end
      end

      context 'when time equals the previous time' do
        let(:params) { { position: 3, total_time: '00:22:00' } }

        it { expect { create_result }.to change(Result, :count).by(1) }
      end

      context 'when athlete code is unknown' do
        let(:params) { { position: 3, total_time: '00:23:00', athlete_code: 'A99999' } }

        it 'returns athlete_not_found without creating an athlete' do
          allow(Athletes::FindNameService).to receive :call

          expect { create_result }.not_to change(Athlete, :count)
          expect(response).to have_http_status :unprocessable_content
          expect(response.parsed_body['error']).to eq 'athlete_not_found'
          expect(Athletes::FindNameService).not_to have_received(:call)
        end
      end
    end

    context 'when a result without time is a neighbour' do
      let(:params) { { position: 3, total_time: '00:21:00' } }

      before do
        create(:result, activity: activity, athlete: nil, position: 1, total_time: 20.minutes)
        create(:result, activity: activity, athlete: nil, position: 2, total_time: nil)
      end

      it 'ignores the result without time' do
        create_result

        expect(response).to have_http_status :created
      end
    end

    context 'when filling a gap' do
      let(:params) { { position: 4, total_time: '00:21:00' } }

      before do
        create(:result, activity: activity, athlete: nil, position: 3, total_time: 20.minutes)
        create(:result, activity: activity, athlete: nil, position: 6, total_time: 22.minutes)
      end

      it 'keeps positions of other results' do
        create_result

        expect(response).to have_http_status :created
        expect(protocol).to eq [[3, 20.minutes.to_i], [4, 21.minutes.to_i], [6, 22.minutes.to_i]]
      end
    end

    context 'when time is greater than the next result' do
      let(:params) { { position: 4, total_time: '00:23:00' } }

      before do
        create(:result, activity: activity, athlete: nil, position: 3, total_time: 20.minutes)
        create(:result, activity: activity, athlete: nil, position: 6, total_time: 22.minutes)
      end

      it 'rejects the result' do
        create_result

        expect(response.parsed_body['error']).to eq 'inconsistent_time'
      end
    end

    context 'with an empty protocol' do
      let(:params) { { position: 100, total_time: '00:18:00' } }

      it 'keeps the requested position' do
        create_result

        expect(protocol).to eq [[100, 18.minutes.to_i]]
      end
    end

    context 'when the activity is in automatic mode' do
      let(:params) { { position: 1, total_time: '00:18:00' } }

      before { activity.update! token: SecureRandom.uuid }

      it 'rejects manual results' do
        create_result

        expect(response).to have_http_status :unprocessable_content
        expect(response.parsed_body['error']).to eq 'automatic_mode'
        expect(protocol).to be_empty
      end
    end

    context 'when the volunteer handles results' do
      let(:volunteer_role) { :results_handler }
      let(:params) { { position: 1, total_time: '00:18:00' } }

      it 'creates the result' do
        create_result

        expect(response).to have_http_status :created
        expect(protocol).to eq [[1, 18.minutes.to_i]]
      end
    end

    context 'when the volunteer has another role' do
      let(:volunteer_role) { :marshal }
      let(:params) { { position: 1, total_time: '00:18:00' } }

      it 'forbids creating the result' do
        create_result

        expect(response).to have_http_status :forbidden
        expect(protocol).to be_empty
      end
    end
  end

  describe 'PATCH /api/mobile/activities/:activity_id/results/:id' do
    subject(:update_result) do
      patch "/api/mobile/activities/#{activity.id}/results/#{result.id}", params: params, headers: headers, as: :json
    end

    let!(:results) do
      [20, 21, 22, 23].each_with_index.map do |minutes, index|
        create(:result, activity: activity, athlete: create(:athlete), position: index + 1, total_time: minutes.minutes)
      end
    end

    context 'when moving down to the suggested position' do
      let(:result) { results.first }
      let(:params) { { position: 3, total_time: '00:22:30' } }

      it 'places the result between neighbours by time' do
        update_result

        expect(response).to have_http_status :no_content
        expect(protocol).to eq [[1, 21.minutes.to_i], [2, 22.minutes.to_i], [3, 1350], [4, 23.minutes.to_i]]
        expect(result.reload.athlete).to eq results.first.athlete
      end

      it 'bumps the activity revision' do
        expect { update_result }.to(change { activity.reload.updated_at })
      end

      it 'does not touch the athlete of an unpublished result' do
        expect { update_result }.not_to(change { result.athlete.reload.updated_at })
      end

      it 'does not audit shifted neighbours' do
        expect { update_result }.not_to(change { Audited::Audit.where(auditable: results[1..]).count })
      end
    end

    context 'when moving up' do
      let(:result) { results.last }
      let(:params) { { position: 2, total_time: '00:20:30' } }

      it 'shifts results in between down' do
        update_result

        expect(protocol).to eq [[1, 20.minutes.to_i], [2, 1230], [3, 21.minutes.to_i], [4, 22.minutes.to_i]]
      end
    end

    context 'when the new time contradicts neighbours' do
      let(:result) { results.second }
      let(:params) { { total_time: '00:25:00' } }

      it 'rejects the change' do
        update_result

        expect(response).to have_http_status :unprocessable_content
        expect(response.parsed_body['error']).to eq 'inconsistent_time'
        expect(result.reload.total_time).to eq 21.minutes.to_i
      end
    end

    context 'when only the athlete changes in an inconsistent row' do
      let(:result) { results.second }
      let(:new_athlete) { create(:athlete) }
      let(:params) { { athlete_code: new_athlete.code } }

      before { result.update! total_time: 30.minutes }

      it 'saves the athlete' do
        update_result

        expect(response).to have_http_status :no_content
        expect(result.reload.athlete).to eq new_athlete
      end
    end

    context 'when the activity is in automatic mode' do
      let(:result) { results.first }
      let(:params) { { total_time: '00:25:00' } }

      before { activity.update! token: SecureRandom.uuid }

      it 'rejects the change' do
        update_result

        expect(response).to have_http_status :unprocessable_content
        expect(response.parsed_body['error']).to eq 'automatic_mode'
        expect(result.reload.total_time).to eq 20.minutes.to_i
      end
    end

    context 'when the revision is stale' do
      let(:result) { results.first }
      let(:params) { { total_time: '00:25:00', revision: 1.day.ago.iso8601(6) } }

      it 'rejects the change' do
        update_result

        expect(response).to have_http_status :conflict
        expect(response.parsed_body['error']).to eq 'conflict'
        expect(result.reload.total_time).to eq 20.minutes.to_i
      end
    end
  end

  describe 'PATCH /api/mobile/activities/:activity_id/results/reorder' do
    subject(:reorder_results) do
      patch(
        "/api/mobile/activities/#{activity.id}/results/reorder",
        params: { athlete_codes: athlete_codes, revision: activity.reload.updated_at.iso8601(6) },
        headers: headers,
        as: :json,
      )
    end

    let(:athletes) { create_list(:athlete, 3) }
    let(:athlete_codes) { [athletes[1].code, athletes[0].code, athletes[2].code, ''] }
    let!(:results) do
      [*athletes, nil].each_with_index.map do |athlete, index|
        create(:result, activity: activity, athlete: athlete, position: index + 1, total_time: (20 + index).minutes)
      end
    end

    shared_examples 'rejected reorder' do |error, status = :unprocessable_content|
      it "rejects the reassignment with #{error}" do
        expect { reorder_results }.not_to(change { results.map { |result| result.reload.athlete_id } })
        expect(response).to have_http_status status
        expect(response.parsed_body['error']).to eq error
      end
    end

    it 'moves only athlete assignments while preserving positions and times' do
      reorder_results

      expect(response).to have_http_status :no_content
      expect(results.map(&:reload)).to contain_exactly(
        have_attributes(position: 1, total_time: 20.minutes.to_i, athlete: athletes[1]),
        have_attributes(position: 2, total_time: 21.minutes.to_i, athlete: athletes[0]),
        have_attributes(position: 3, total_time: 22.minutes.to_i, athlete: athletes[2]),
        have_attributes(position: 4, total_time: 23.minutes.to_i, athlete: nil),
      )
    end

    it 'audits only changed results with the previous athlete' do
      expect { reorder_results }.not_to(change { Audited::Audit.where(auditable: results[2..]).count })
      expect(results.first.audits.last.audited_changes).to eq('athlete_id' => [athletes[0].id, athletes[1].id])
    end

    context 'when athlete code is unknown' do
      let(:athlete_codes) { [*athletes.map(&:code), 'A99999'] }

      it 'returns athlete_not_found without creating an athlete' do
        expect { reorder_results }.not_to change(Athlete, :count)
        expect(response.parsed_body['error']).to eq 'athlete_not_found'
      end
    end

    context 'when athlete codes count differs from results count' do
      let(:athlete_codes) { athletes.map(&:code) }

      around do |example|
        Bullet.unused_eager_loading_enable = false
        example.run
      ensure
        Bullet.unused_eager_loading_enable = true
      end

      it 'returns invalid_athlete_order' do
        reorder_results

        expect(response).to have_http_status :unprocessable_content
        expect(response.parsed_body['error']).to eq 'invalid_athlete_order'
      end
    end

    context 'when athlete code is duplicated' do
      let(:athlete_codes) { [athletes[0].code, athletes[0].code, athletes[2].code, ''] }

      it_behaves_like 'rejected reorder', 'duplicated_athletes'
    end

    context 'when the activity is in automatic mode' do
      before { activity.update! token: SecureRandom.uuid }

      it_behaves_like 'rejected reorder', 'automatic_mode'
    end

    context 'when the activity is in automatic mode and the order does not change' do
      let(:athlete_codes) { [*athletes.map(&:code), ''] }

      before { activity.update! token: SecureRandom.uuid }

      it_behaves_like 'rejected reorder', 'automatic_mode'
    end

    context 'when the revision is stale' do
      subject(:reorder_results) do
        patch(
          "/api/mobile/activities/#{activity.id}/results/reorder",
          params: { athlete_codes: athlete_codes, revision: 1.day.ago.iso8601(6) },
          headers: headers,
          as: :json,
        )
      end

      it_behaves_like 'rejected reorder', 'conflict', :conflict
    end

    context 'when the revision is missing' do
      subject(:reorder_results) do
        patch(
          "/api/mobile/activities/#{activity.id}/results/reorder",
          params: { athlete_codes: },
          headers: headers,
          as: :json,
        )
      end

      it_behaves_like 'rejected reorder', 'conflict', :conflict
    end
  end

  describe 'DELETE /api/mobile/activities/:activity_id/results/:id' do
    subject(:destroy_result) do
      delete "/api/mobile/activities/#{activity.id}/results/#{result.id}", headers: headers, as: :json
    end

    let!(:result) { create(:result, activity: activity, athlete: create(:athlete), position: 1, total_time: 20.minutes) }

    context 'when the activity is in automatic mode' do
      before { activity.update! token: SecureRandom.uuid }

      it 'rejects the deletion' do
        expect { destroy_result }.not_to change(Result, :count)
        expect(response).to have_http_status :unprocessable_content
        expect(response.parsed_body['error']).to eq 'automatic_mode'
      end
    end
  end

  describe 'DELETE /api/mobile/activities/:activity_id/results/:id/drop_*' do
    let(:athletes) { create_list(:athlete, 3) }
    let!(:results) do
      athletes.each_with_index.map do |athlete, index|
        create(:result, activity: activity, athlete: athlete, position: index + 1, total_time: (20 + index).minutes)
      end
    end

    def drop(attribute)
      delete "/api/mobile/activities/#{activity.id}/results/#{results.first.id}/drop_#{attribute}", headers:
    end

    it 'drops the time and shifts the following times up' do
      drop(:time)
      expect(response).to have_http_status :no_content
      expect(protocol).to eq [[1, 21.minutes.to_i], [2, 22.minutes.to_i], [3, nil]]
      expect(activity.results.order(:position).map(&:athlete)).to eq athletes
    end

    it 'drops the athlete and shifts the following athletes up' do
      expect { drop(:athlete) }.not_to(change { Audited::Audit.where(auditable_type: 'Result').count })
      expect(response).to have_http_status :no_content
      expect(activity.results.order(:position).map(&:athlete)).to eq [athletes[1], athletes[2], nil]
      expect(protocol).to eq [[1, 20.minutes.to_i], [2, 21.minutes.to_i], [3, 22.minutes.to_i]]
    end

    context 'when the activity is in automatic mode' do
      before { activity.update! token: SecureRandom.uuid }

      it 'rejects dropping the time' do
        drop(:time)

        expect(response).to have_http_status :unprocessable_content
        expect(response.parsed_body['error']).to eq 'automatic_mode'
        expect(protocol).to eq [[1, 20.minutes.to_i], [2, 21.minutes.to_i], [3, 22.minutes.to_i]]
      end

      it 'rejects dropping the athlete' do
        drop(:athlete)

        expect(response).to have_http_status :unprocessable_content
        expect(response.parsed_body['error']).to eq 'automatic_mode'
        expect(activity.results.order(:position).map(&:athlete)).to eq athletes
      end
    end
  end
end
