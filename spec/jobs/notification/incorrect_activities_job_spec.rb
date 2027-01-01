# frozen_string_literal: true

RSpec.describe Notification::IncorrectActivitiesJob do
  specify { expect { described_class.perform_later }.to have_enqueued_job.on_queue('low').at(:no_wait) }

  describe '#perform' do
    let!(:admin) { create(:user, role: :admin) }
    let!(:regular_user) { create(:user) }
    let(:director) { create(:user, :with_athlete) }

    before do
      allow(Notification::User::Message).to receive(:call)
      activity = create(:activity, published: true)
      create(:result, activity: activity, athlete: nil, position: 1, total_time: nil)
      create(:volunteer, activity: activity, athlete: director.athlete, role: :director)
    end

    it 'notifies admins and protocol responsible users about incorrect protocols' do
      described_class.perform_now

      [admin, director].each do |user|
        expect(Notification::User::Message).to have_received(:call).with(user, a_string_including('Protocol of activity'))
      end
      expect(Notification::User::Message).not_to have_received(:call).with(regular_user, anything)
    end

    context 'when protocol is correct' do
      before do
        Result.find_each { |result| result.update!(total_time: 20.minutes) }
      end

      it 'does not send notifications' do
        described_class.perform_now

        expect(Notification::User::Message).not_to have_received(:call)
      end
    end
  end
end
