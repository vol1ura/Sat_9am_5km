# frozen_string_literal: true

RSpec.describe 'Volunteering requests' do
  let(:event) { create(:event) }
  let(:activity) { create(:activity, event: event, date: Date.tomorrow, published: false) }
  let(:marshal_label) { I18n.t('activerecord.attributes.volunteer.roles.marshal') }

  before do
    create(:volunteering_position, event: event, role: 'marshal', number: 2, rank: 1)
    create(:volunteering_position, event: event, role: 'director', number: 1, rank: 2)
  end

  describe 'roster page' do
    let(:path) { volunteering_event_url(code_name: event.code_name, activity_id: activity.id) }
    let(:marshal_volunteering_request_path) { volunteering_requests_path(activity_id: activity.id, role: 'marshal') }
    let(:other_event) { create(:event) }
    let(:other_activity) { create(:activity, event: other_event, date: activity.date, published: false) }
    let(:apply_confirm_message) do
      I18n.t(
        'events.volunteer.apply_confirm_message',
        role: marshal_label,
        date: I18n.l(activity.date, format: :long),
        event: event.name,
      )
    end

    it 'shows login prompt and no apply button to a guest' do
      get path

      expect(response).to be_successful
      expect(response.body).to include I18n.t('events.volunteering.viewer_status.login_to_apply')
      expect(response.body).to include I18n.t('events.volunteer.manual_signup')
      expect(response.body).not_to include 'data-confirm-form-message-param='
    end

    it 'shows a single apply link for a role with multiple positions and manual-only text' do
      sign_in create(:user, :with_athlete)

      get path

      links = response.parsed_body.css('a').select do |link|
        link.text.strip == I18n.t('events.volunteer.apply')
      end
      expect(links.size).to eq 1
      expect(links.first['href']).to eq marshal_volunteering_request_path
      expect(response.body).to include I18n.t('events.volunteer.manual_signup')
    end

    it 'shows pending volunteering requests to other participants and hides apply when all places are occupied' do
      volunteering_requests = create_list(:volunteering_request, 2, activity: activity, role: 'marshal')
      sign_in create(:user, :with_athlete)

      get path

      expect(response.body).to include volunteering_requests.first.athlete.name
      expect(response.body).to include I18n.t('events.volunteer.volunteering_request_pending')
      expect(response.body).not_to include 'data-confirm-form-message-param='
    end

    it 'shows another free place and apply button while one of two places is pending' do
      volunteering_request = create(:volunteering_request, activity: activity, role: 'marshal')
      sign_in create(:user, :with_athlete)

      get path

      expect(response.body).to include volunteering_request.athlete.name
      params = response.parsed_body
      expect(data_param(params, 'data-confirm-form-title-param')).to eq I18n.t('events.volunteer.apply_confirm_title')
      expect(data_param(params, 'data-confirm-form-message-param')).to eq apply_confirm_message
    end

    it 'shows withdraw action for own pending application as a danger icon link' do
      user = create(:user, :with_athlete)
      volunteering_request = create(:volunteering_request, activity: activity, athlete: user.athlete, role: 'marshal')
      sign_in user

      get path

      expect(response.body).to include I18n.t('events.volunteer.your_volunteering_request')
      link = response.parsed_body.at_css("a[href='#{volunteering_request_path(volunteering_request)}']")
      expect(link['data-action']).to eq 'click->confirm-form#open'
      expect_icon_link(link, label: I18n.t('events.volunteer.withdraw'), icon: 'arrow-rotate-left', tone: 'text-danger')
    end

    context 'when viewer is a volunteer manager' do
      let(:manager) { create(:user, :with_athlete) }

      before do
        create(:permission, user: manager, action: 'manage', subject_class: 'Volunteer', event: event)
        sign_in manager
      end

      it 'shows accept and reject icon actions' do
        volunteering_request = create(:volunteering_request, activity: activity, role: 'marshal')
        get path

        expect(response.body).not_to include marshal_volunteering_request_path
        accept = response.parsed_body.at_css("a[href='#{accept_volunteering_request_path(volunteering_request)}']")
        reject = response.parsed_body.at_css("a[href='#{reject_volunteering_request_path(volunteering_request)}']")
        expect_icon_link(accept, label: I18n.t('events.volunteer.accept'), icon: 'check', tone: 'text-success')
        expect_icon_link(reject, label: I18n.t('events.volunteer.reject'), icon: 'xmark', tone: 'text-danger')
      end

      it 'aligns accept and reject actions to the right on mobile' do
        volunteering_request = create(:volunteering_request, activity: activity, role: 'marshal')
        get path
        accept = response.parsed_body.at_css("a[href='#{accept_volunteering_request_path(volunteering_request)}']")
        expect(accept.parent['class']).to include('ms-auto', 'md:ms-0')
      end

      it 'shows pending volunteering requests count only when volunteering requests exist' do
        get path
        expect(response.body).not_to include I18n.t('events.volunteering.viewer_status.staff_pending', count: 1)

        create_list(:volunteering_request, 2, activity: activity, role: 'marshal')
        get path
        expect(response.parsed_body.text.squish).to include I18n.t(
          'events.volunteering.viewer_status.staff_pending', count: 2,
        )
      end

      it 'shows the release action for an assigned volunteer as an icon link' do
        volunteer = create(:volunteer, activity: activity, role: 'marshal')
        get path
        link = response.parsed_body.at_css("a[href^='#{volunteer_path(volunteer)}']")
        expect(link['data-action']).to eq 'click->confirm-form#open'
        expect(link['data-confirm-form-message-param']).to include(marshal_label, volunteer.name)
        expect_icon_link(link, label: I18n.t('events.volunteer.release'), icon: 'xmark', tone: 'text-danger')
      end
    end

    it 'shows the app link when the athlete is already a volunteer on this date' do
      user = create(:user, :with_athlete)
      create(:volunteer, activity: activity, athlete: user.athlete, role: 'marshal')
      sign_in user

      get path

      expect(response.parsed_body.text.squish).to include I18n.t(
        'events.volunteering.viewer_status.already_volunteer_html',
        app_link: root_url(anchor: 'app'),
      )
      expect(response.body).to include %(href="#{root_url(anchor: 'app')}")
    end

    it 'shows rejected role notice and does not offer applying to that role again' do
      user = create(:user, :with_athlete)
      create(:volunteering_request, :rejected, activity: activity, athlete: user.athlete, role: 'marshal')
      sign_in user

      get path

      expect(response.body).to include I18n.t('events.volunteer.volunteering_request_rejected')
      expect(response.body).to include I18n.t('events.volunteering.viewer_status.rejected_roles',
                                              roles: marshal_label,)
      expect(response.parsed_body.at_css("a[href='#{marshal_volunteering_request_path}']")).to be_nil
    end

    it 'shows a date block notice when the athlete has an active application for another event' do
      user = create(:user, :with_athlete)
      create(:volunteering_request, activity: other_activity, athlete: user.athlete, role: 'marshal')
      sign_in user
      get path
      text = response.parsed_body.text.squish
      expect(text).to include other_activity.event_name
      expect(text).to include other_pending_notice
    end

    def other_pending_notice
      I18n.t(
        'events.volunteering.viewer_status.other_pending_html',
        event_link: other_activity.event_name,
        role: marshal_label,
        date: I18n.l(activity.date, format: :brief),
      )
    end
  end

  describe 'POST /volunteering_requests' do
    let(:user) { create(:user, :with_athlete) }

    before { sign_in user }

    it 'creates a pending application with a comment' do
      expect do
        post volunteering_requests_url,
             params: { activity_id: activity.id, role: 'marshal', comment: 'Готов с 9 утра' }
      end.to change(VolunteeringRequest, :count).by(1)

      expect(response).to redirect_to(volunteering_event_url(code_name: event.code_name, activity_id: activity.id))
      expect(VolunteeringRequest.last).to be_pending
      expect(VolunteeringRequest.last.comment).to eq 'Готов с 9 утра'
    end

    it 'does not create a second application on the same date' do
      post volunteering_requests_url, params: { activity_id: activity.id, role: 'marshal' }

      expect do
        post volunteering_requests_url, params: { activity_id: activity.id, role: 'timer' }
      end.not_to change(VolunteeringRequest, :count)
      expect(flash[:alert]).to eq I18n.t('volunteering_requests.errors.date_busy')
    end

    it 'does not create an application for a manual-only role' do
      expect do
        post volunteering_requests_url, params: { activity_id: activity.id, role: 'director' }
      end.not_to change(VolunteeringRequest, :count)
      expect(flash[:alert]).to eq I18n.t('volunteering_requests.errors.manual_only')
    end

    it 'does not allow a manager to submit an application through the endpoint' do
      create(:permission, user: user, action: 'manage', subject_class: 'Volunteer', event: event)

      expect do
        post volunteering_requests_url, params: { activity_id: activity.id, role: 'marshal' }
      end.not_to change(VolunteeringRequest, :count)
    end

    it 'allows submitting the same role again after withdrawing' do
      post volunteering_requests_url, params: { activity_id: activity.id, role: 'marshal' }
      delete volunteering_request_url(VolunteeringRequest.last)

      expect do
        post volunteering_requests_url, params: { activity_id: activity.id, role: 'marshal' }
      end.to change(VolunteeringRequest, :count).by(1)
    end
  end

  describe 'DELETE /volunteering_requests/:id' do
    it 'withdraws own pending application' do
      user = create(:user, :with_athlete)
      volunteering_request = create(:volunteering_request, activity: activity, athlete: user.athlete)
      sign_in user

      expect do
        delete volunteering_request_url(volunteering_request)
      end.to change(VolunteeringRequest, :count).by(-1)
    end

    it 'does not withdraw another participant application' do
      user = create(:user, :with_athlete)
      volunteering_request = create(:volunteering_request, activity:)
      sign_in user

      expect do
        delete volunteering_request_url(volunteering_request)
      end.not_to change(VolunteeringRequest, :count)
      expect(flash[:alert]).to eq I18n.t('volunteering_requests.errors.not_owner')
    end
  end

  describe 'PATCH accept/reject' do
    let(:manager) { create(:user, :with_athlete) }
    let(:volunteering_request) { create(:volunteering_request, activity: activity, role: 'marshal') }

    before do
      create(:permission, user: manager, action: 'manage', subject_class: 'Volunteer', event: event)
      sign_in manager
    end

    it 'accepts an application and creates a volunteer' do
      expect do
        patch accept_volunteering_request_url(volunteering_request)
      end.to change(Volunteer, :count).by(1)
        .and change { volunteering_request.reload.status }.from('pending').to('accepted')
        .and have_enqueued_job(Notification::VolunteeringRequestJob).with(volunteering_request.id, 'accepted')

      expect(response).to redirect_to(volunteering_event_url(code_name: event.code_name, activity_id: activity.id))
    end

    it 'rejects an application' do
      expect do
        patch reject_volunteering_request_url(volunteering_request)
      end.to change { volunteering_request.reload.status }.from('pending').to('rejected')
        .and have_enqueued_job(Notification::VolunteeringRequestJob).with(volunteering_request.id, 'rejected')

      expect(response).to redirect_to(volunteering_event_url(code_name: event.code_name, activity_id: activity.id))
    end

    it 'does not allow a participant without permissions to accept' do
      sign_in create(:user, :with_athlete)

      expect do
        patch accept_volunteering_request_url(volunteering_request)
      end.not_to change(Volunteer, :count)
      expect(volunteering_request.reload).to be_pending
    end
  end

  def data_param(body, name)
    body.at_css("[#{name}]")&.[](name)
  end

  def expect_icon_link(link, label:, icon:, tone:)
    expect(link['aria-label']).to eq label
    expect(link['class']).to include(tone)
    expect(link.at_css("i.fa-#{icon}")).to be_present
  end
end
