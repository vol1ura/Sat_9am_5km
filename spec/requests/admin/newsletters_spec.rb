# frozen_string_literal: true

RSpec.describe '/admin/newsletters' do
  let(:user) { create(:user, :admin) }

  before { sign_in user }

  describe 'GET /admin/newsletters' do
    it 'renders a successful response' do
      create_list(:newsletter, 2)
      get admin_newsletters_url
      expect(response).to be_successful
    end
  end

  describe 'GET /admin/newsletters/1' do
    it 'renders a successful response' do
      newsletter = create(:newsletter, :with_picture)
      get admin_newsletter_url(newsletter)
      expect(response).to be_successful
      expect(response.body).to include('/rails/active_storage/representations/proxy/')
    end
  end

  describe 'GET /admin/newsletters/new' do
    it 'renders a successful response' do
      get new_admin_newsletter_url
      expect(response).to be_successful
    end
  end

  describe 'GET /admin/newsletters/1/edit' do
    it 'renders a successful response' do
      get edit_admin_newsletter_url(create(:newsletter))
      expect(response).to be_successful
    end
  end

  describe 'POST /admin/newsletters' do
    let(:valid_attributes) do
      {
        newsletter: {
          body: Faker::Lorem.paragraph,
          picture: fixture_file_upload('default.png', 'image/png'),
        },
      }
    end

    it 'creates a new newsletter' do
      expect do
        post admin_newsletters_url, params: valid_attributes
      end.to change(Newsletter, :count).by(1)
      expect(Newsletter.last.picture).to be_attached
    end
  end

  describe 'POST /admin/newsletters/1/notify' do
    before { allow(Notification::Newsletter).to receive(:call) }

    it 'redirects to show page' do
      newsletter = create(:newsletter)
      post notify_admin_newsletter_url(newsletter)
      expect(response).to redirect_to(admin_newsletter_url(newsletter))
    end
  end
end
