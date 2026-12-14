# frozen_string_literal: true

RSpec.describe '/admin/athletes' do
  let(:user) { create(:user) }

  before do
    create(:permission, user: user, action: 'read', subject_class: 'Athlete')
    sign_in user
  end

  describe 'GET /admin/athletes' do
    before do
      create_list(:athlete, 3)

      get admin_athletes_url
    end

    it 'renders a successful response' do
      expect(response).to be_successful
    end
  end

  describe 'GET /admin/athletes with a name filter' do
    it 'filters names case-insensitively' do
      create(:athlete, name: 'Юрий ВОЛОДИН')
      create(:athlete, name: 'Иван ИВАНОВ')

      get admin_athletes_url, params: { q: { name_i_cont: 'юрий' } }

      expect(response.body).to include 'Юрий ВОЛОДИН'
      expect(response.body).not_to include 'Иван ИВАНОВ'
    end
  end

  describe 'GET /admin/athletes with quick search' do
    let(:registered) { create(:athlete, user: user, name: 'Иван ЗАРЕГИСТРИРОВАННЫЙ') }
    let!(:unregistered) { create(:athlete, name: 'Иван ГОСТЬ') }

    it 'keeps the active scope for name searches' do
      registered
      get admin_athletes_url, params: { scope: 'registered', q: { name_i_cont: 'иван' } }

      expect(response.body).to include registered.name
      expect(response.body).not_to include unregistered.name
    end

    it 'finds an exact internal ID' do
      get admin_athletes_url, params: { q: { id_eq: registered.id } }

      expect(response.body).to include registered.name
      expect(response.body).not_to include unregistered.name
    end

    it 'renders a GET form that preserves scope and advanced filters, but resets pagination' do
      get admin_athletes_url, params: {
        scope: 'registered', page: '2', q: { name_i_cont: 'иван', name_i_start: 'ива', gender_eq: 'male' }
      }
      form = response.parsed_body.at_css('form.s95-athlete-quick-search')

      expect(form.attributes.values_at('action', 'method').map(&:value)).to eq [admin_athletes_path, 'get']
      expect(form.at_css('input[name="q[name_i_cont]"]')['value']).to eq 'иван'
      expect(form.at_css('input[name="q[id_eq]"]')).to be_present
      expect(form.css('input[type="hidden"]').map { |input| [input['name'], input['value']] })
        .to contain_exactly(%w[scope registered], ['q[gender_eq]', 'male'])
    end
  end

  describe 'GET /admin/athletes/1' do
    let(:athlete) { create(:athlete) }

    before do
      3.times do |i|
        create(:volunteer, activity_params: { date: i.week.ago }, athlete: athlete)
      end

      get admin_athlete_url(athlete)
    end

    it 'renders a successful response' do
      expect(response).to be_successful
    end

    it 'keeps the activity links and explains empty sections' do
      expect(response.body).to include(
        results_admin_athlete_path(athlete),
        volunteering_admin_athlete_path(athlete),
        trophies_admin_athlete_path(athlete),
        'Совпадений по имени нет.',
        'Нет предстоящих волонтёрств.',
      )
    end
  end

  describe 'GET /admin/athletes/1/results' do
    let(:result) { create(:result) }

    before { create(:permission, user: user, action: 'manage', subject_class: 'Athlete') }

    it 'renders a successful response' do
      get results_admin_athlete_url(result.athlete)
      expect(response).to be_successful
    end
  end

  describe 'GET /admin/athletes/1/volunteering' do
    let(:volunteer) { create(:volunteer) }

    before { create(:permission, user: user, action: 'manage', subject_class: 'Athlete') }

    it 'renders a successful response' do
      get volunteering_admin_athlete_url(volunteer.athlete)
      expect(response).to be_successful
    end
  end

  describe 'GET /admin/athletes/1/trophies' do
    let(:badge) { create(:badge, :funrun) }
    let(:trophy) { create(:trophy, badge: badge, date: 1.week.ago.to_date) }

    before { create(:permission, user: user, action: 'manage', subject_class: 'Athlete') }

    it 'renders the date the athlete received the award, not the badge date' do
      get trophies_admin_athlete_url(trophy.athlete)
      expect(response).to be_successful
      format = ActiveAdmin.application.localize_format
      expect(response.body).to include(I18n.l(trophy.date, format:))
      expect(response.body).not_to include(I18n.l(badge.received_date, format:))
    end
  end

  describe 'GET /admin/athletes?scope=duplicates' do
    before do
      create(:athlete, :fiveverst, name: 'Doe JOHN')
      create(:athlete, :fiveverst, name: 'John Doe')
      create(:athlete, name: 'John Doe'.swapcase)

      get admin_athletes_url(scope: :duplicates)
    end

    it 'renders a successful response' do
      expect(response).to be_successful
      expect(response.body).to include 'John Doe', 'Doe JOHN'
    end
  end

  describe 'POST /admin/athletes/batch_action' do
    before do
      user.admin!
      Bullet.unused_eager_loading_enable = false

      post batch_action_admin_athletes_url, params: batch_params
    end

    after do
      Bullet.unused_eager_loading_enable = true
    end

    context 'with valid athletes' do
      let(:athletes) { create_list(:athlete, 2, name: 'Same Name', gender: :male) }
      let(:batch_params) do
        { batch_action: :reunite, batch_action_inputs: '{}', collection_selection: athletes.map(&:id) }
      end

      it 'redirects to duplicates scope' do
        expect(response).to redirect_to admin_athletes_url(scope: :duplicates)
      end
    end

    context 'with invalid attributes' do
      let(:batch_params) do
        { batch_action: :reunite, batch_action_inputs: {}, collection_selection: [] }
      end

      it 'redirects to admin athletes page' do
        expect(response).to redirect_to admin_athletes_url(scope: :duplicates)
      end
    end
  end

  describe 'POST /admin/athletes' do
    let(:result) { create(:result, athlete: nil) }
    let(:valid_attributes) do
      {
        athlete: {
          name: Faker::Name.name,
          result_id: result.id,
        },
      }
    end

    context 'when user is admin' do
      before { user.admin! }

      it 'creates a new contact' do
        expect do
          post admin_athletes_url, params: valid_attributes
        end.to change(Athlete, :count).by(1)
        expect(result.reload.athlete).to be_present
      end
    end

    context 'without Result permission' do
      let(:result) { create(:result, athlete: nil, activity_params: { published: true, date: 1.month.ago }) }

      before { create(:permission, user: user, action: 'manage', subject_class: 'Athlete') }

      it 'does not attach an athlete to an unauthorized result' do
        expect do
          post admin_athletes_url, params: valid_attributes
        end.not_to change(Athlete, :count)

        expect(response).to redirect_to root_path
        expect(result.reload.athlete).to be_nil
      end
    end
  end

  describe 'DELETE /admin/athletes/1' do
    before do
      user.admin!

      delete admin_athlete_url(athlete)
    end

    context 'when athlete is blank' do
      let(:athlete) { create(:athlete) }

      it 'destroy athlete' do
        expect(response).to redirect_to admin_athletes_url
        expect(Athlete).not_to exist(id: athlete.id)
      end
    end

    shared_examples 'not destroy athlete' do
      it 'not destroy athlete' do
        expect(response).to redirect_to admin_athlete_url(athlete)
        expect(athlete.reload).not_to be_nil
      end
    end

    context 'with registered athlete' do
      let(:athlete) { create(:athlete, user_id: user.id) }

      it_behaves_like 'not destroy athlete'
    end

    context 'when athlete with results' do
      let(:athlete) { create(:result).athlete }

      it_behaves_like 'not destroy athlete'
    end

    context 'when athlete with volunteering' do
      let(:athlete) { create(:volunteer).athlete }

      it_behaves_like 'not destroy athlete'
    end
  end
end
