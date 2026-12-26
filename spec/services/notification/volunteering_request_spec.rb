# frozen_string_literal: true

RSpec.describe Notification::VolunteeringRequest do
  let(:event) { create(:event) }
  let(:activity) { create(:activity, event: event, date: Date.tomorrow, published: false) }
  let(:user) { create(:user, disabled_notifications:) }
  let(:disabled_notifications) { [] }
  let(:athlete) { create(:athlete, user:) }
  let(:volunteering_request) { create(:volunteering_request, activity: activity, athlete: athlete, role: 'marshal') }

  before do
    create(:volunteering_position, event: event, role: 'marshal', number: 1, rank: 1)
    allow(Notification::Channel::Telegram).to receive(:deliver)
  end

  it 'notifies the athlete when the application is accepted' do
    described_class.new(volunteering_request, 'accepted').call

    expect(Notification::Channel::Telegram).to have_received(:deliver) do |recipient, text:, **|
      expect(recipient).to eq user
      expect(text).to include(user.first_name, I18n.t('activerecord.attributes.volunteer.roles.marshal', locale: :ru),
                              activity.event_name,)
    end
  end

  it 'notifies the athlete when the application is rejected' do
    described_class.new(volunteering_request, 'rejected').call

    expect(Notification::Channel::Telegram).to have_received(:deliver) do |recipient, text:, **|
      expect(recipient).to eq user
      expect(text).to include user.first_name
      expect(text).to include I18n.t('activerecord.attributes.volunteer.roles.marshal', locale: :ru)
    end
  end

  context 'with disabled volunteer_reminder notification' do
    let(:disabled_notifications) { %w[volunteer_reminder] }

    it 'does not notify the athlete' do
      described_class.new(volunteering_request, 'accepted').call

      expect(Notification::Channel::Telegram).not_to have_received(:deliver)
    end
  end

  context 'when the athlete has no user' do
    let(:athlete) { create(:athlete) }

    it 'does not notify and does not raise' do
      described_class.new(volunteering_request, 'accepted').call

      expect(Notification::Channel::Telegram).not_to have_received(:deliver)
    end
  end
end
