# frozen_string_literal: true

RSpec.describe '/admin/volunteering_positions' do
  let(:event) { create(:event) }
  let(:position) { create(:volunteering_position, event:) }

  before do
    FactoryBot.rewind_sequences
    sign_in user
  end

  context 'when user is admin' do
    let(:user) { create(:user, :admin) }

    describe 'GET /admin/volunteering_positions' do
      before do
        Volunteer.roles.keys.sample(3).each do |role|
          create(:volunteering_position, event:, role:)
        end
      end

      it 'renders a successful response' do
        get admin_event_volunteering_positions_url(event)
        expect(response).to be_successful
      end
    end

    describe 'GET /admin/volunteering_positions/1/edit' do
      it 'renders a successful response' do
        get edit_admin_event_volunteering_position_url(event, position)
        expect(response).to be_successful
      end
    end

    describe 'POST /admin/volunteering_positions' do
      let(:valid_attributes) do
        {
          volunteering_position: {
            role: :director,
            number: 1,
            rank: 1,
          },
        }
      end

      it 'creates a new position' do
        expect do
          post admin_event_volunteering_positions_url(event), params: valid_attributes
        end.to change(VolunteeringPosition, :count).by(1)
      end
    end

    describe 'PATCH /admin/volunteering_positions/1' do
      let(:valid_attributes) do
        {
          volunteering_position: {
            number: position.number.next,
          },
        }
      end

      it 'updates position' do
        expect do
          patch admin_event_volunteering_position_url(event, position), params: valid_attributes
        end.to change { position.reload.number }.by(1)
      end
    end
  end

  context 'when user is not admin' do
    let(:user) { create(:user) }

    describe 'GET /admin/volunteering_positions' do
      before do
        Volunteer.roles.keys.sample(3).each do |role|
          create(:volunteering_position, event:, role:)
        end
      end

      it 'allows access with manage permission for the event' do
        create(:permission, user: user, action: 'manage', subject_class: 'VolunteeringPosition', event_id: event.id)

        get admin_event_volunteering_positions_url(event)
        expect(response).to be_successful
      end

      it 'denies access to an event without permission' do
        other_event = create(:event)
        create(:permission, user: user, action: 'read', subject_class: 'VolunteeringPosition', event_id: other_event.id)

        get admin_event_volunteering_positions_url(event)
        expect(response).to redirect_to(root_url)
      end
    end

    describe 'GET /admin/volunteering_positions/new' do
      it 'allows new position for permitted event' do
        create(:permission, user: user, action: 'create', subject_class: 'VolunteeringPosition', event_id: event.id)

        get new_admin_event_volunteering_position_url(event)
        expect(response).to be_successful
      end

      it 'denies new position for another event' do
        other_event = create(:event)
        create(:permission, user: user, action: 'create', subject_class: 'VolunteeringPosition', event_id: other_event.id)

        get new_admin_event_volunteering_position_url(event)
        expect(response).to redirect_to(root_url)
      end
    end

    describe 'GET /admin/volunteering_positions/1/edit' do
      it 'allows edit with update permission for the event' do
        create(:permission, user: user, action: 'update', subject_class: 'VolunteeringPosition', event_id: event.id)

        get edit_admin_event_volunteering_position_url(event, position)
        expect(response).to be_successful
      end

      it 'denies edit for another event' do
        other_event = create(:event)
        create(:permission, user: user, action: 'update', subject_class: 'VolunteeringPosition', event_id: other_event.id)

        get edit_admin_event_volunteering_position_url(event, position)
        expect(response).to redirect_to(root_url)
      end
    end

    describe 'POST /admin/volunteering_positions' do
      let(:valid_attributes) do
        {
          volunteering_position: {
            role: :director,
            number: 1,
            rank: 1,
          },
        }
      end

      it 'creates a new position with create permission for the event' do
        create(:permission, user: user, action: 'create', subject_class: 'VolunteeringPosition', event_id: event.id)

        expect do
          post admin_event_volunteering_positions_url(event), params: valid_attributes
        end.to change(VolunteeringPosition, :count).by(1)
      end

      it 'does not create a position without permission for the event' do
        other_event = create(:event)
        create(:permission, user: user, action: 'create', subject_class: 'VolunteeringPosition', event_id: other_event.id)

        expect do
          post admin_event_volunteering_positions_url(event), params: valid_attributes
        end.not_to change(VolunteeringPosition, :count)
        expect(response).to redirect_to(root_url)
      end
    end

    describe 'PATCH /admin/volunteering_positions/1' do
      let(:valid_attributes) do
        {
          volunteering_position: {
            number: position.number.next,
          },
        }
      end

      it 'updates position with update permission for the event' do
        create(:permission, user: user, action: 'update', subject_class: 'VolunteeringPosition', event_id: event.id)

        expect do
          patch admin_event_volunteering_position_url(event, position), params: valid_attributes
        end.to change { position.reload.number }.by(1)
      end

      it 'does not update position without permission for the event' do
        other_event = create(:event)
        create(:permission, user: user, action: 'update', subject_class: 'VolunteeringPosition', event_id: other_event.id)

        expect do
          patch admin_event_volunteering_position_url(event, position), params: valid_attributes
        end.not_to(change { position.reload.number })
        expect(response).to redirect_to(root_url)
      end
    end
  end
end
