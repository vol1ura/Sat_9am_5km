# frozen_string_literal: true

RSpec.describe Notification::JubileeReminderJob do
  specify { expect { described_class.perform_later }.to have_enqueued_job.on_queue('low').at(:no_wait) }

  describe '#perform' do
    let(:event) { create(:event, name: 'Парк Победы') }
    let(:result_date) { 6.days.ago.to_date }
    let(:athlete) { create(:athlete, event: event, user: create(:user), stats: { 'results' => { 'count' => 24 } }) }

    before do
      create(:participating_badge, threshold: 25, type: 'result', name: '25 забегов')
      create(:result, athlete: athlete, activity: create(:activity, date: result_date))
      if Badge.instance_variable_defined?(:@participating_thresholds)
        Badge.remove_instance_variable(:@participating_thresholds)
      end
      allow(Telegram::Bot).to receive(:call)
    end

    it 'reminds athlete about upcoming 25th run' do
      described_class.perform_now

      expect(Telegram::Bot).to have_received(:call).with(
        'sendMessage',
        hash_including(
          text: a_string_including(
            'юбилейную 25-ю пробежку', 'Количество ваших забегов на текущий момент: 24',
            'Парк Победы', '25 забегов',
          ),
        ),
      )
    end

    context 'when last run was more than a week ago' do
      let(:result_date) { 8.days.ago.to_date }

      it 'does not remind athlete' do
        described_class.perform_now

        expect(Telegram::Bot).not_to have_received(:call)
      end
    end

    context 'when athlete is going to another event' do
      before { athlete.update!(going_to_event_id: create(:event).id) }

      it 'does not remind athlete' do
        described_class.perform_now

        expect(Telegram::Bot).not_to have_received(:call)
      end
    end
  end
end
