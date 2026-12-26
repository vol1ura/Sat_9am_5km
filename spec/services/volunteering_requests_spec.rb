# frozen_string_literal: true

RSpec.describe 'VolunteeringRequests' do
  let(:event) { create(:event) }
  let(:activity) { create(:activity, event: event, date: Date.tomorrow, published: false) }
  let(:athlete) { create(:athlete) }

  describe VolunteeringRequests::Create do
    before do
      create(:volunteering_position, event: event, role: 'marshal', number: 2, rank: 1)
      create(:volunteering_position, event: event, role: 'timer', number: 1, rank: 2)
    end

    it 'creates a pending application for a free position' do
      volunteering_request = described_class.call(activity: activity, athlete: athlete, role: 'marshal')

      expect(volunteering_request).to be_persisted
      expect(volunteering_request).to be_pending
      expect(volunteering_request.date).to eq activity.date
    end

    it 'rejects manual-only roles' do
      create(:volunteering_position, event: event, role: 'director', number: 1, rank: 3)

      expect { described_class.call(activity: activity, athlete: athlete, role: 'director') }
        .to raise_error(VolunteeringRequests::Failure) { |error| expect(error.code).to eq :manual_only }
    end

    it 'does not allow applying when all places are reserved by pending volunteering requests' do
      create_list(:volunteering_request, 2, activity: activity, role: 'marshal')

      expect { described_class.call(activity: activity, athlete: athlete, role: 'marshal') }
        .to raise_error(VolunteeringRequests::Failure) { |error| expect(error.code).to eq :position_taken }
    end

    it 'does not allow a second active application on the same date in another event' do
      other_event = create(:event)
      other_activity = create(:activity, event: other_event, date: activity.date, published: false)
      create(:volunteering_position, event: other_event, role: 'marshal', number: 1, rank: 1)
      create(:volunteering_request, activity: activity, athlete: athlete, role: 'marshal')

      expect { described_class.call(activity: other_activity, athlete: athlete, role: 'marshal') }
        .to raise_error(VolunteeringRequests::Failure) { |error| expect(error.code).to eq :date_busy }
    end

    it 'does not allow applying to the same role after rejection' do
      create(:volunteering_request, :rejected, activity: activity, athlete: athlete, role: 'marshal')

      expect { described_class.call(activity: activity, athlete: athlete, role: 'marshal') }
        .to raise_error(VolunteeringRequests::Failure) { |error| expect(error.code).to eq :role_rejected }
    end

    it 'allows applying to another role on the same date after rejection' do
      create(:volunteering_request, :rejected, activity: activity, athlete: athlete, role: 'marshal')

      volunteering_request = described_class.call(activity: activity, athlete: athlete, role: 'timer')

      expect(volunteering_request).to be_pending
    end

    it 'does not allow applying when the athlete is already a volunteer on this date' do
      other_event = create(:event)
      other_activity = create(:activity, event: other_event, date: activity.date, published: false)
      create(:volunteer, activity: other_activity, athlete: athlete)

      expect { described_class.call(activity: activity, athlete: athlete, role: 'marshal') }
        .to raise_error(VolunteeringRequests::Failure) { |error| expect(error.code).to eq :already_volunteer }
    end

    it 'does not allow applying to a published or past activity' do
      past_activity = create(:activity, event: event, date: Date.yesterday, published: false)
      activity.update!(published: true)

      [activity, past_activity].each do |unavailable_activity|
        expect { described_class.call(activity: unavailable_activity, athlete: athlete, role: 'marshal') }
          .to raise_error(VolunteeringRequests::Failure) { |error| expect(error.code).to eq :not_available }
      end
    end

    it 'allows reapplying to the same role after the rejected application is deleted' do
      volunteering_request = create(:volunteering_request, :rejected, activity: activity, athlete: athlete, role: 'marshal')

      VolunteeringRequests::DeleteRejected.call(volunteering_request)

      expect(described_class.call(activity: activity, athlete: athlete, role: 'marshal')).to be_pending
    end

    it 'allows reapplying to the same role after the activity date changes' do
      create(:volunteering_request, :rejected, activity: activity, athlete: athlete, role: 'marshal')
      activity.update!(date: Date.tomorrow + 1.day)

      expect(described_class.call(activity: activity, athlete: athlete, role: 'marshal')).to be_pending
    end

    it 'allows applying to the same role after rejection in another activity' do
      create(:volunteering_request, :rejected, activity: activity, athlete: athlete, role: 'marshal')
      other_activity = create(:activity, event: event, date: Date.tomorrow + 1.day, published: false)

      expect(described_class.call(activity: other_activity, athlete: athlete, role: 'marshal')).to be_pending
    end
  end

  describe VolunteeringRequests::Withdraw do
    it 'deletes a pending application owned by the athlete' do
      volunteering_request = create(:volunteering_request, activity:, athlete:)

      expect { described_class.call(volunteering_request, athlete:) }.to change(VolunteeringRequest, :count).by(-1)
    end

    it 'does not allow withdrawing someone else application' do
      volunteering_request = create(:volunteering_request, activity:, athlete:)
      other_athlete = create(:athlete)

      expect { described_class.call(volunteering_request, athlete: other_athlete) }
        .to raise_error(VolunteeringRequests::Failure) { |error| expect(error.code).to eq :not_owner }
    end

    it 'does not allow withdrawing a reviewed application' do
      volunteering_request = create(:volunteering_request, :rejected, activity:, athlete:)

      expect { described_class.call(volunteering_request, athlete:) }
        .to raise_error(VolunteeringRequests::Failure) { |error| expect(error.code).to eq :not_pending }
    end
  end

  describe VolunteeringRequests::Accept do
    let(:reviewer) { create(:user) }
    let(:volunteering_request) { create(:volunteering_request, activity: activity, athlete: athlete, role: 'marshal') }

    before do
      create(:volunteering_position, event: event, role: 'marshal', number: 1, rank: 1)
    end

    it 'creates a volunteer, marks the application accepted and enqueues notification' do
      expect { described_class.call(volunteering_request, reviewer:) }
        .to change(Volunteer, :count).by(1)
        .and change { volunteering_request.reload.status }.from('pending').to('accepted')
        .and have_enqueued_job(Notification::VolunteeringRequestJob).with(volunteering_request.id, 'accepted')

      expect(volunteering_request.volunteer).to eq Volunteer.last
      expect(volunteering_request.reviewed_by).to eq reviewer
      expect(volunteering_request.reviewed_at).to be_present
    end

    it 'does not accept when the place is already taken' do
      create(:volunteer, activity: activity, role: 'marshal')

      expect { described_class.call(volunteering_request, reviewer:) }
        .to raise_error(VolunteeringRequests::Failure) { |error| expect(error.code).to eq :position_taken }
      expect(volunteering_request.reload).to be_pending
    end

    it 'does not accept when the athlete already volunteers on this date' do
      other_event = create(:event)
      other_activity = create(:activity, event: other_event, date: activity.date, published: false)
      create(:volunteer, activity: other_activity, athlete: athlete)

      expect { described_class.call(volunteering_request, reviewer:) }
        .to raise_error(VolunteeringRequests::Failure) { |error| expect(error.code).to eq :already_volunteer }
    end

    it 'does not accept an already accepted application' do
      described_class.call(volunteering_request, reviewer:)

      expect do
        described_class.call(volunteering_request, reviewer:)
      end.to raise_error(VolunteeringRequests::Failure) { |error| expect(error.code).to eq :not_pending }
        .and not_change(Volunteer, :count)
    end

    it 'keeps the application accepted and active on the date after the volunteer is deleted' do
      described_class.call(volunteering_request, reviewer:)
      volunteer = volunteering_request.reload.volunteer
      volunteer.destroy!

      expect(volunteering_request.reload).to be_accepted
      expect(volunteering_request.volunteer_id).to be_nil

      expect { VolunteeringRequests::Create.call(activity: activity, athlete: athlete, role: 'marshal') }
        .to raise_error(VolunteeringRequests::Failure) { |error| expect(error.code).to eq :date_busy }
    end
  end

  describe VolunteeringRequests::Reject do
    let(:reviewer) { create(:user) }

    it 'marks the application rejected and enqueues notification' do
      volunteering_request = create(:volunteering_request, activity:, athlete:)

      expect { described_class.call(volunteering_request, reviewer:) }
        .to change { volunteering_request.reload.status }.from('pending').to('rejected')
        .and have_enqueued_job(Notification::VolunteeringRequestJob).with(volunteering_request.id, 'rejected')
      expect(volunteering_request.reviewed_by).to eq reviewer
    end
  end

  describe VolunteeringRequests::DeleteRejected do
    it 'deletes a rejected application' do
      volunteering_request = create(:volunteering_request, :rejected, activity:, athlete:)

      expect { described_class.call(volunteering_request) }.to change(VolunteeringRequest, :count).by(-1)
    end

    it 'does not delete a pending application' do
      volunteering_request = create(:volunteering_request, activity:, athlete:)

      expect { described_class.call(volunteering_request) }
        .to raise_error(VolunteeringRequests::Failure) { |error| expect(error.code).to eq :not_rejected }
    end
  end
end
