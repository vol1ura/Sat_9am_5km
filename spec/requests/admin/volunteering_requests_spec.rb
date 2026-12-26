# frozen_string_literal: true

RSpec.describe '/admin/activities/:activity_id/volunteering_requests' do
  let(:event) { create(:event) }
  let(:activity) { create(:activity, event: event, date: Date.tomorrow, published: false) }
  let(:manager) { create(:user) }

  before do
    create(:volunteering_position, event: event, role: 'marshal', number: 2, rank: 1)
    create(:permission, user: manager, action: 'manage', subject_class: 'Volunteer', event: event)
    sign_in manager
  end

  it 'shows volunteering requests and a link from the volunteers page' do
    volunteering_request = create(:volunteering_request, activity: activity, role: 'marshal')

    get admin_activity_volunteers_url(activity)
    expect(response.body).to include(admin_activity_volunteering_requests_path(activity))

    get admin_activity_volunteering_requests_url(activity)
    expect(response).to be_successful
    row = response.parsed_body.at_css("#volunteering_request_#{volunteering_request.id}").text
    expect(row).to include volunteering_request.athlete.name
    expect(row.scan('На рассмотрении').size).to eq 1
  end

  it 'accepts an application' do
    volunteering_request = create(:volunteering_request, activity: activity, role: 'marshal')

    expect do
      patch accept_admin_activity_volunteering_request_url(activity, volunteering_request)
    end.to change(Volunteer, :count).by(1)
      .and change { volunteering_request.reload.status }.from('pending').to('accepted')
  end

  it 'rejects an application' do
    volunteering_request = create(:volunteering_request, activity: activity, role: 'marshal')

    patch reject_admin_activity_volunteering_request_url(activity, volunteering_request)
    expect(volunteering_request.reload).to be_rejected
  end

  it 'deletes a rejected application' do
    volunteering_request = create(:volunteering_request, :rejected, activity: activity, role: 'marshal')

    expect do
      delete admin_activity_volunteering_request_url(activity, volunteering_request)
    end.to change(VolunteeringRequest, :count).by(-1)
  end

  it 'does not delete pending or accepted volunteering requests' do
    volunteering_requests = [
      create(:volunteering_request, activity: activity, role: 'marshal'),
      create(:volunteering_request, :accepted, activity: activity, role: 'timer'),
    ]

    volunteering_requests.each do |volunteering_request|
      expect do
        delete admin_activity_volunteering_request_url(activity, volunteering_request)
      end.not_to change(VolunteeringRequest, :count)
      expect(flash[:alert]).to eq I18n.t('volunteering_requests.errors.not_rejected')
    end
  end

  it 'shows the application comment' do
    volunteering_request = create(:volunteering_request, activity: activity, role: 'marshal',
                                                         comment: 'Удобно после 9 утра',)

    get admin_activity_volunteering_requests_url(activity)
    expect(response.body).to include volunteering_request.comment
  end

  it 'sorts volunteering requests by submission date even when another order is requested' do
    older_volunteering_request = create(:volunteering_request, activity: activity, role: 'marshal',
                                                               created_at: 2.days.ago, updated_at: 2.days.ago,)
    newer_volunteering_request = create(:volunteering_request, activity: activity, role: 'timer',
                                                               created_at: 1.day.ago, updated_at: 1.day.ago,)

    get admin_activity_volunteering_requests_url(activity), params: { order: 'created_at_asc' }
    body = response.body
    expect(body.index(newer_volunteering_request.athlete.name)).to be < body.index(older_volunteering_request.athlete.name)
  end

  it 'redirects a user without permissions' do
    sign_in create(:user)
    get admin_activity_volunteering_requests_url(activity)
    expect(response).to redirect_to(root_url)
  end

  context 'with volunteering requests in different statuses' do
    let!(:pending) { create(:volunteering_request, activity: activity, role: 'marshal') }
    let!(:accepted) { create(:volunteering_request, :accepted, activity: activity, role: 'timer') }
    let!(:rejected) { create(:volunteering_request, :rejected, activity: activity, role: 'tokens') }

    it 'shows only pending volunteering requests by default' do
      get admin_activity_volunteering_requests_url(activity)

      expect(response.body).to include pending.athlete.name
      expect(response.body).not_to include accepted.athlete.name
      expect(response.body).not_to include rejected.athlete.name
    end

    it 'filters accepted volunteering requests' do
      get admin_activity_volunteering_requests_url(activity), params: { scope: 'accepted' }

      expect(response.body).to include accepted.athlete.name
      expect(response.body).not_to include pending.athlete.name
      expect(response.body).not_to include rejected.athlete.name
    end

    it 'filters rejected volunteering requests' do
      get admin_activity_volunteering_requests_url(activity), params: { scope: 'rejected' }

      expect(response.body).to include rejected.athlete.name
      expect(response.body).not_to include pending.athlete.name
      expect(response.body).not_to include accepted.athlete.name
    end

    describe 'row actions' do
      let(:accept_label) { 'Принять' }
      let(:reject_label) { 'Отклонить' }
      let(:delete_label) { 'Удалить' }

      before do
        get admin_activity_volunteering_requests_url(activity), params: { scope: 'all' }
      end

      it 'offers accept and reject for pending volunteering requests only' do
        pending_row = response.parsed_body.at_css("#volunteering_request_#{pending.id}").text
        accepted_row = response.parsed_body.at_css("#volunteering_request_#{accepted.id}").text

        expect(pending_row).to include accept_label, reject_label
        expect(pending_row).not_to include delete_label
        expect(accepted_row).not_to include accept_label, reject_label, delete_label
      end

      it 'offers only delete for rejected volunteering requests' do
        rejected_row = response.parsed_body.at_css("#volunteering_request_#{rejected.id}").text

        expect(rejected_row).to include delete_label
        expect(rejected_row).not_to include accept_label, reject_label
      end
    end
  end

  it 'does not accept a rejected application' do
    volunteering_request = create(:volunteering_request, :rejected, activity: activity, role: 'marshal')

    expect do
      patch accept_admin_activity_volunteering_request_url(activity, volunteering_request)
    end.not_to change(Volunteer, :count)
    expect(volunteering_request.reload).to be_rejected
    expect(flash[:alert]).to eq I18n.t('volunteering_requests.errors.not_pending')
  end

  it 'does not allow managing volunteering requests of another event' do
    other_event = create(:event)
    other_activity = create(:activity, event: other_event, date: Date.tomorrow, published: false)
    volunteering_request = create(:volunteering_request, activity: other_activity, role: 'marshal')

    get admin_activity_volunteering_requests_url(other_activity)
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include volunteering_request.athlete.name

    expect do
      patch accept_admin_activity_volunteering_request_url(other_activity, volunteering_request)
    end.not_to change(Volunteer, :count)
    expect(volunteering_request.reload).to be_pending
  end
end
