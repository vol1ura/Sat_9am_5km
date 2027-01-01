# frozen_string_literal: true

RSpec.describe Activity do
  let(:activity) { build(:activity, published: false) }

  describe 'validations' do
    it { is_expected.not_to be_valid }

    it 'valid with event' do
      expect(activity).to be_valid
    end

    it 'invalid with duplicated token' do
      token = SecureRandom.uuid
      create(:activity, token:)
      expect(build(:activity, token:)).not_to be_valid
    end

    it 'valid when token is nil' do
      create(:activity, token: nil)
      expect(build(:activity, token: nil)).to be_valid
    end

    it 'destroys all volunteering requests only when activity date changes' do
      activity = create(:activity, date: Date.tomorrow, published: false)
      create(:volunteering_request, activity:)
      create(:volunteering_request, :rejected, activity: activity, role: 'timer')

      expect { activity.update!(published: true) }.not_to change(VolunteeringRequest, :count)
      expect { activity.update!(date: Date.tomorrow + 1.day) }
        .to change(VolunteeringRequest, :count).by(-2)
    end
  end

  describe '#leader_result' do
    it 'returns best male result' do
      FactoryBot.rewind_sequences
      activity.results << build_list(:result, 3, activity_id: nil)
      activity.save!
      expect(activity.leader_result(:male).position).to eq 1
    end
  end

  describe '#doubled_results' do
    let(:athlete) { create(:athlete) }

    it 'returns results of athletes with published results on the same day' do
      date = Date.new(2027, 1, 1)
      published_activity = create(:activity, date: date, published: true)
      create(:result, activity: published_activity, athlete: athlete)
      activity = create(:activity, date: date, published: false)
      create(:result, activity:, athlete:)

      expect(activity.doubled_results.pluck(:athlete_id)).to eq [athlete.id]
    end
  end

  describe '#correct?' do
    let(:activity) { create(:activity) }

    def add_result(position, minutes)
      create(:result, activity: activity, athlete: nil, position: position, total_time: minutes.minutes)
    end

    it 'accepts a continuous protocol starting from position 1' do
      add_result(1, 20)
      add_result(2, 21)

      expect(activity).to be_correct
    end

    it 'rejects a protocol that does not start from position 1' do
      add_result(3, 20)

      expect(activity).not_to be_correct
    end

    it 'rejects a gap in positions' do
      add_result(1, 20)
      add_result(3, 21)

      expect(activity).not_to be_correct
    end
  end
end
