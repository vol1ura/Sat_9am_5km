# frozen_string_literal: true

RSpec.describe Notification::PendingVolunteeringRequests do
  let(:event) { create(:event) }
  let(:activity) { create(:activity, event: event, date: Date.tomorrow, published: false) }
  let(:user) { create(:user, disabled_notifications:) }
  let(:disabled_notifications) { [] }
  let(:admin_link) { "http://#{event.country.host}/admin/activities/#{activity.id}/volunteering_requests" }

  before { allow(Notification::Channel::Telegram).to receive(:deliver) }

  it 'notifies an organizer about pending applications with a link to admin' do
    described_class.new(activity, user, 3).call

    expect(Notification::Channel::Telegram).to have_received(:deliver) do |recipient, text:, **|
      expect(recipient).to eq user
      expect(text).to include(event.name, '3', admin_link)
    end
  end

  context 'with disabled volunteer_reminder notifications' do
    let(:disabled_notifications) { %w[volunteer_reminder] }

    it 'does not notify the organizer' do
      described_class.new(activity, user, 3).call

      expect(Notification::Channel::Telegram).not_to have_received(:deliver)
    end
  end
end
