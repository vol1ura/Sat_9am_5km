# frozen_string_literal: true

RSpec.describe '/admin/activities' do
  let(:user) { create(:user) }
  let(:event) { create(:event) }

  before do
    create(:permission, user: user, action: 'read', subject_class: 'Activity', event: event)
    sign_in user
  end

  describe 'GET /admin/activities' do
    before do
      create_list(:activity, 3, event:)
      user.admin!
    end

    it 'renders a successful response' do
      get admin_activities_url
      expect(response).to be_successful
    end
  end

  describe 'GET /admin/activities/1' do
    it 'renders a successful response' do
      activity = create(:activity, published: false, event: event)
      get admin_activity_url(activity)
      expect(response).to be_successful
      actions = response.parsed_body.at_css('#titlebar_right')
      expect(actions.css('a').pluck('href')).not_to include(
        admin_activity_results_path(activity), admin_activity_volunteers_path(activity), edit_admin_activity_path(activity),
      )
      expect(actions.at_css('.activity-publish a, a[data-method="delete"]')).to be_nil
    end

    context 'with management access' do
      let(:user) { create(:user, :admin) }
      let(:activity) { create(:activity, published: false, event: event) }

      it 'puts results and volunteering before the other actions' do
        get admin_activity_url(activity)

        actions = response.parsed_body.at_css('#titlebar_right')
        expect(actions.css('a').first(2).pluck('href')).to eq(
          [admin_activity_results_path(activity), admin_activity_volunteers_path(activity)],
        )
      end

      it 'keeps confirmation on publication and deletion' do
        create(:result, activity: activity, position: 1)
        get admin_activity_url(activity)

        actions = response.parsed_body.at_css('#titlebar_right')
        expect(actions.at_css('.activity-publish a').to_h).to include(
          'href' => publish_admin_activity_path(activity), 'data-method' => 'patch', 'data-confirm' => be_present,
        )
        expect(actions.at_css('a[data-method="delete"]').to_h).to include(
          'href' => admin_activity_path(activity), 'data-method' => 'delete', 'data-confirm' => be_present,
        )
      end

      it 'keeps the existing deletion action but hides publication for a published race' do
        activity.update!(published: true)

        get admin_activity_url(activity)

        actions = response.parsed_body.at_css('#titlebar_right')
        expect(actions.at_css('.activity-publish')).to be_nil
        expect(actions.at_css('a[data-method="delete"]').to_h).to include('href' => admin_activity_path(activity))
      end
    end
  end

  describe 'GET /admin/activities/1/edit' do
    before do
      create(:permission, user: user, action: 'update', subject_class: 'Activity', event: event)
      create(:permission, user: user, action: 'manage', subject_class: 'Result', event: event)
      create(:permission, user: user, action: 'manage', subject_class: 'Volunteer', event: event)
    end

    it 'renders a successful response' do
      activity = create(:activity, published: false, event: event)
      get edit_admin_activity_url(activity)
      expect(response).to be_successful

      actions = response.parsed_body.at_css('#titlebar_right')
      links = actions.css('a')
      expect(links.first(2).pluck('href')).to eq(
        [admin_activity_results_path(activity), admin_activity_volunteers_path(activity)],
      )
      expect(actions.at_css('.activity-publish a, a[data-method="delete"]')).to be_nil
    end

    it 'shows a native date input with the current date for a race without results' do
      activity = create(:activity, published: false, event: event)

      get edit_admin_activity_url(activity)

      date_input = response.parsed_body.at_css('#activity_date[type="date"]:not([disabled])')
      expect(date_input.to_h).to include('value' => activity.date.to_s)
    end

    it 'keeps the date locked when the race has results' do
      activity = create(:activity, published: false, event: event)
      create(:result, activity: activity, position: 1)

      get edit_admin_activity_url(activity)

      expect(response.parsed_body.at_css('#activity_date[disabled]')['value']).to eq(activity.date.to_s)
    end
  end

  describe 'POST /admin/activities' do
    before do
      create(:permission, user: user, action: 'manage', subject_class: 'Activity', event: event)
      allow(TimerProcessingService).to receive(:call).and_return(nil)
      allow(ScannerProcessingService).to receive(:call).and_return(nil)
    end

    let(:valid_attributes) do
      {
        activity: {
          event_id: event.id,
          date: Date.yesterday.strftime('%Y-%m-%d'),
          published: true,
          timer: Rack::Test::UploadedFile.new('spec/fixtures/files/parkrun_timer_results_ios.csv', 'text/csv'),
          scanners: [Rack::Test::UploadedFile.new('spec/fixtures/files/parkrun_scanner_results.csv', 'text/csv')],
        },
      }
    end

    it 'calls timer and scanner services' do
      post admin_activities_url, params: valid_attributes
      expect(TimerProcessingService).to have_received(:call).once
      expect(ScannerProcessingService).to have_received(:call).once
    end
  end

  describe 'DELETE /admin/activities/1' do
    let(:user) { create(:user, :admin) }
    let(:activity) { create(:activity, published:, event:) }

    before { delete admin_activity_url(activity) }

    context 'when not published' do
      let(:published) { false }

      it 'redirects to index' do
        expect(response).to redirect_to admin_activities_url
      end
    end

    context 'when published' do
      let(:published) { true }

      it 'redirects to resource' do
        expect(flash[:error]).to include 'Удаление опубликованного протокола запрещено'
        expect(response).to redirect_to admin_activity_url(activity)
      end
    end
  end

  describe 'PATCH /admin/activities/1/publish' do
    let(:user) { create(:user, :admin) }
    let(:activity) { create(:activity, published: false) }

    it 'redirects to resource with alert' do
      patch publish_admin_activity_url(activity)
      expect(flash[:error]).to include 'В протоколе нет результатов'
      expect(response).to redirect_to admin_activity_url(activity)
    end

    it 'does not mark an empty protocol invalid or offer publication' do
      get admin_activity_url(activity)

      expect(response).to be_successful
      expect(response.parsed_body.at_css('.row-correct .status_tag.yes')).to be_present
      expect(response.body).not_to include(publish_admin_activity_path(activity))
    end

    context 'with results' do
      it 'offers publication for a valid protocol' do
        create(:result, activity: activity, position: 1)

        get admin_activity_url(activity)

        expect(response).to be_successful
        expect(response.body).to include(publish_admin_activity_path(activity))
      end

      it 'publishes protocol and redirects to resource' do
        [1, 2].each { |position| create(:result, activity:, position:) }
        patch publish_admin_activity_url(activity)
        expect(flash[:notice]).to include 'Протокол успешно опубликован на сайте'
        expect(response).to redirect_to admin_activity_url(activity)
        expect(activity.reload.published).to be true
      end
    end
  end

  describe 'PATCH /admin/activities/1/toggle_mode' do
    let(:user) { create(:user, :admin) }
    let(:activity) { create(:activity, published: false) }

    it 'toggles mode and redirects to resource' do
      patch toggle_mode_admin_activity_url(activity)
      expect(flash[:notice]).to include 'Автоматический режим активирован'
      expect(response).to redirect_to admin_activity_url(activity)
      expect(activity.reload.token).to be_present
    end

    it 'does not toggle mode for a published activity' do
      activity.update!(published: true)

      patch toggle_mode_admin_activity_url(activity)

      expect(response).to redirect_to root_path
      expect(activity.reload.token).to be_nil
    end

    context 'when a supervisor cannot update an old published activity' do
      let(:user) { create(:user) }
      let(:activity) { create(:activity, event: event, published: true, date: 1.month.ago) }

      before { create(:permission, user: user, action: 'manage', subject_class: 'Activity', event: event) }

      it 'does not bypass the update restriction' do
        patch toggle_mode_admin_activity_url(activity)

        expect(response).to redirect_to root_path
        expect(activity.reload.token).to be_nil
      end
    end
  end
end
