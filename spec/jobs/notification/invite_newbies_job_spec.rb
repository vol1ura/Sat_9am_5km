# frozen_string_literal: true

RSpec.describe Notification::InviteNewbiesJob do
  specify { expect { described_class.perform_later }.to have_enqueued_job.on_queue('low').at(:no_wait) }

  describe '#perform' do
    let(:user) { create(:user, :with_athlete) }

    before do
      allow(Notification::User::NewRunner).to receive(:call)
      activity = create(:activity, date: 1.week.ago.to_date, published: true)
      create(:result, athlete: user.athlete, activity: activity)
    end

    it 'notifies athletes with their first published result last week' do
      described_class.perform_now

      expect(Notification::User::NewRunner).to have_received(:call).with(user).once
    end

    context 'when after activity notifications are disabled' do
      before { user.update!(disabled_notifications: ['after_activity']) }

      it 'does not notify the athlete' do
        described_class.perform_now

        expect(Notification::User::NewRunner).not_to have_received(:call)
      end
    end
  end
end
