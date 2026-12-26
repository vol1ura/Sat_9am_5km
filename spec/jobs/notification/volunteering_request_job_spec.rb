# frozen_string_literal: true

RSpec.describe Notification::VolunteeringRequestJob do
  specify { expect { described_class.perform_later(1, 'accepted') }.to have_enqueued_job.on_queue('low').at(:no_wait) }

  context 'when runs' do
    let(:volunteering_request) { create(:volunteering_request) }

    before { allow(Notification::VolunteeringRequest).to receive(:call) }

    it 'sends the decision notification' do
      described_class.perform_now(volunteering_request.id, 'accepted')

      expect(Notification::VolunteeringRequest).to have_received(:call).with(volunteering_request, 'accepted')
    end
  end
end
