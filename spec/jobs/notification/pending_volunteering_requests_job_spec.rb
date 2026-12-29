# frozen_string_literal: true

RSpec.describe Notification::PendingVolunteeringRequestsJob do
  specify { expect { described_class.perform_later }.to have_enqueued_job.on_queue('low').at(:no_wait) }

  context 'when runs' do
    let(:event) { create(:event) }
    let(:activity) { create(:activity, event: event, date: Date.tomorrow, published: false) }
    let(:stale_activity) { create(:activity, event: event, date: Date.tomorrow + 2.days, published: false) }
    let(:other_event_activity) { create(:activity, date: Date.tomorrow, published: false) }
    let(:manager) { create(:user, :with_athlete) }
    let(:admin_manager) { create(:user, :with_athlete, role: :admin) }
    let(:super_admin_manager) { create(:user, :with_athlete, role: :super_admin) }
    let(:uninvolved_manager) { create(:user, :with_athlete) }
    let(:non_manager_volunteer) { create(:user, :with_athlete) }
    let(:other_event_manager) { create(:user, :with_athlete) }

    before do
      create_list(:volunteering_request, 2, activity: activity, role: 'marshal')
      old_attrs = { role: 'timer', created_at: 2.hours.ago, updated_at: 2.hours.ago }
      create(:volunteering_request, activity: stale_activity, **old_attrs)
      create(:volunteering_request, activity: stale_activity, role: 'marshal')
      create(:volunteering_request, activity: other_event_activity, role: 'marshal')
      create(:permission, user: manager, action: 'manage', subject_class: 'Volunteer', event: event)
      create(:permission, user: uninvolved_manager, action: 'manage', subject_class: 'Volunteer', event: event)
      create(:permission, user: non_manager_volunteer, action: 'manage', subject_class: 'Volunteer', event: event)
      create(
        :permission,
        user: other_event_manager,
        action: 'manage',
        subject_class: 'Volunteer',
        event: other_event_activity.event,
      )
      create(:volunteer, activity: activity, athlete: manager.athlete, role: 'director')
      create(:volunteer, activity: activity, athlete: admin_manager.athlete, role: 'director')
      create(:volunteer, activity: activity, athlete: super_admin_manager.athlete, role: 'results_handler')
      create(:volunteer, activity: activity, athlete: non_manager_volunteer.athlete, role: 'marshal')
      create(:volunteer, activity: stale_activity, athlete: uninvolved_manager.athlete, role: 'director')
      create(:volunteer, activity: other_event_activity, athlete: other_event_manager.athlete, role: 'results_handler')
      allow(Notification::PendingVolunteeringRequests).to receive(:call)
    end

    it 'notifies managers and admin managers of the activity' do
      described_class.perform_now

      expect(Notification::PendingVolunteeringRequests).to have_received(:call).exactly(4).times
      expect(Notification::PendingVolunteeringRequests).to have_received(:call).once.with(activity, manager, 2)
      expect(Notification::PendingVolunteeringRequests).to have_received(:call).once.with(activity, admin_manager, 2)
      expect(Notification::PendingVolunteeringRequests).to have_received(:call).once.with(activity, super_admin_manager, 2)
    end

    it 'notifies managers of the other event activity' do
      described_class.perform_now

      expect(Notification::PendingVolunteeringRequests)
        .to have_received(:call).once.with(other_event_activity, other_event_manager, 1)
    end
  end
end
