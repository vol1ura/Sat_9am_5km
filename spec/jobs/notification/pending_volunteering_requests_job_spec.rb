# frozen_string_literal: true

RSpec.describe Notification::PendingVolunteeringRequestsJob do
  specify { expect { described_class.perform_later }.to have_enqueued_job.on_queue('low').at(:no_wait) }

  context 'when runs' do
    let(:event) { create(:event) }
    let(:activity) { create(:activity, event: event, date: Date.tomorrow, published: false) }
    let(:other_activity) { create(:activity, event: event, date: Date.tomorrow + 1.day, published: false) }
    let(:stale_activity) { create(:activity, event: event, date: Date.tomorrow + 2.days, published: false) }
    let(:other_event) { create(:event) }
    let(:other_event_activity) { create(:activity, event: other_event, date: Date.tomorrow, published: false) }
    let(:manager) { create(:user) }
    let(:other_event_manager) { create(:user) }
    let(:reader) { create(:user) }
    let(:timer_volunteering_request_attrs) { { role: 'timer', created_at: 2.hours.ago, updated_at: 2.hours.ago } }

    before do
      create_list(:volunteering_request, 2, activity: activity, role: 'marshal')
      create(:volunteering_request, activity: stale_activity, **timer_volunteering_request_attrs)
      create(:volunteering_request, activity: stale_activity, role: 'marshal')
      create(:volunteering_request, activity: other_activity, **timer_volunteering_request_attrs)
      create(:volunteering_request, activity: other_event_activity, role: 'marshal')
      create(:permission, user: manager, action: 'manage', subject_class: 'Volunteer', event: event)
      create(:permission, user: other_event_manager, action: 'manage', subject_class: 'Volunteer', event: other_event)
      create(:permission, user: reader, action: 'read', subject_class: 'Volunteer', event: event)
      allow(Notification::PendingVolunteeringRequests).to receive(:call)
    end

    it 'notifies only about activities with fresh pending requests and no older pending requests' do
      described_class.perform_now

      expect(Notification::PendingVolunteeringRequests).to have_received(:call).twice
      expect(Notification::PendingVolunteeringRequests).to have_received(:call).once.with(activity, manager, 2)
      expect(Notification::PendingVolunteeringRequests)
        .to have_received(:call).once.with(other_event_activity, other_event_manager, 1)
    end
  end
end
