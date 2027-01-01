# frozen_string_literal: true

RSpec.describe Notification::DoubledResultsJob do
  specify { expect { described_class.perform_later }.to have_enqueued_job.on_queue('low').at(:no_wait) }

  describe '#perform' do
    let!(:admin) { create(:user, role: :admin) }
    let!(:super_admin) { create(:user, role: :super_admin) }
    let!(:regular_user) { create(:user) }
    let(:athlete) { create(:athlete) }
    let(:date) { Date.new(2027, 1, 1) }

    before do
      allow(Notification::User::Message).to receive(:call)
      first_activity = create(:activity, date: date, published: true)
      second_activity = create(:activity, date: date, published: true)
      create(:result, activity: first_activity, athlete: athlete, position: 1)
      create(:result, activity: second_activity, athlete: athlete, position: 1)
    end

    it 'notifies admins about athletes with doubled results' do
      described_class.perform_now

      [admin, super_admin].each do |user|
        expect(Notification::User::Message)
          .to have_received(:call).with(user, a_string_including("ID=#{athlete.id} on #{date}"))
      end
      expect(Notification::User::Message).not_to have_received(:call).with(regular_user, anything)
    end

    context 'when other notifications are disabled' do
      before { admin.update!(disabled_notifications: ['other']) }

      it 'does not notify the admin' do
        described_class.perform_now

        expect(Notification::User::Message).not_to have_received(:call).with(admin, anything)
      end
    end
  end
end
