# frozen_string_literal: true

RSpec.describe '/api/internal/user' do
  describe 'POST /api/internal/user/auth_link' do
    let(:user) { create(:user) }

    it 'return auth link' do
      expect do
        post auth_link_api_internal_user_url, params: { user_id: user.id, locale: 'ru' }, as: :json
      end.to change { user.reload.auth_token }.from(nil).to(String)
      expect(response).to be_successful
    end
  end

  describe 'POST /api/internal/user/telegram_verification_code' do
    let(:user) { create(:user, :with_email) }

    def send_code(code: '1234')
      post(
        telegram_verification_code_api_internal_user_url,
        params: { user_id: user.id, code: code, locale: 'ru' },
        as: :json,
      )
    end

    it 'sends the telegram verification code' do
      expect { send_code }.to have_enqueued_mail(TelegramVerificationMailer, :verification_code)
      expect(response).to have_http_status(:accepted)
    end

    context 'when the user is not confirmed' do
      before { user.update!(confirmed_at: nil) }

      it 'does not send the code' do
        expect { send_code }.not_to have_enqueued_mail(TelegramVerificationMailer)
        expect(response).to have_http_status(:unprocessable_content)
      end
    end
  end
end
