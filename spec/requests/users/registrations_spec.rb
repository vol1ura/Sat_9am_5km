# frozen_string_literal: true

RSpec.describe '/user' do
  describe 'POST /user' do
    before { host! 's95.ru' }

    let(:valid_params) do
      {
        user: {
          first_name: 'Ivan',
          last_name: 'Ivanov',
          email: 'ivan@example.com',
          policy_accepted: '1',
          athlete_attributes: { gender: 'male' },
        },
      }
    end

    context 'with all required fields filled in' do
      let(:expected_attributes) do
        {
          first_name: 'Ivan',
          last_name: 'Ivanov',
          email: 'ivan@example.com',
          policy_accepted: true,
          country: countries(:ru),
        }
      end

      it 'creates the user and redirects to the sign-in page', :aggregate_failures do
        expect { post user_registration_path, params: valid_params }.to change(User, :count).by(1)

        expect(response).to redirect_to new_user_session_path
        user = User.last
        expect(user).to have_attributes expected_attributes
        expect(user.athlete.gender).to eq 'male'
      end

      it 'saves the optional home event when provided', :aggregate_failures do
        event = create(:event)
        params = valid_params.deep_merge(user: { athlete_attributes: { event_id: event.id } })

        expect { post user_registration_path, params: }.to change(User, :count).by(1)
        expect(User.last.athlete.event_id).to eq event.id
      end
    end

    context 'when registering from a country domain' do
      let!(:serbia) { Country.create!(code: 'rs') }

      it 'saves the country of the registration domain' do
        expect do
          post user_registration_path, params: valid_params, headers: { host: 's95.rs' }
        end.to change(User, :count).by(1)

        expect(User.last.country).to eq serbia
      end
    end

    context 'when the honeypot field is filled in' do
      let(:params) { valid_params.deep_merge(user: { nickname: 'spam_bot' }) }

      it 'does not create the user and redirects to the sign-in page' do
        expect { post user_registration_path, params: }.not_to change(User, :count)
        expect(response).to redirect_to new_user_session_path
      end
    end

    context 'without policy_accepted' do
      let(:params) { valid_params.deep_merge(user: { policy_accepted: '0' }) }

      it 'does not create the user and highlights the checkbox with an error', :aggregate_failures do
        expect { post user_registration_path, params: }.not_to change(User, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include(I18n.t('devise.registrations.new.policy_required'))
      end
    end

    context 'without gender' do
      let(:params) { valid_params.deep_merge(user: { athlete_attributes: { gender: '' } }) }

      it 'does not create the user and highlights gender with an error', :aggregate_failures do
        expect { post user_registration_path, params: }.not_to change(User, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include(I18n.t('devise.registrations.new.gender_required'))
      end
    end

    context 'without first name' do
      let(:params) { valid_params.deep_merge(user: { first_name: '' }) }

      it 'does not create the user and highlights first name with an error', :aggregate_failures do
        expect { post user_registration_path, params: }.not_to change(User, :count)

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context 'without last name' do
      let(:params) { valid_params.deep_merge(user: { last_name: '' }) }

      it 'does not create the user and highlights last name with an error', :aggregate_failures do
        expect { post user_registration_path, params: }.not_to change(User, :count)

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context 'without email' do
      let(:params) { valid_params.deep_merge(user: { email: '' }) }

      it 'does not create the user and highlights email with an error', :aggregate_failures do
        expect { post user_registration_path, params: }.not_to change(User, :count)

        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end
end
