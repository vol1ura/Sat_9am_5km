# frozen_string_literal: true

RSpec.describe '/api/mobile/auth' do
  let(:athlete) { create(:user, :with_email, :with_athlete).athlete }
  let(:email) { athlete.user.email }

  def request_otp(email: self.email)
    post '/api/mobile/auth/otp', params: { email: }, as: :json
  end

  def exchange_code(code)
    post(
      '/api/mobile/auth/session',
      params: { email: email, otp_code: code, device_name: 'RSpec' },
      as: :json,
    )
  end

  def delivered_code = ActionMailer::Base.deliveries.last.body.encoded.match(/\b\d{6}\b/)[0]

  def issue_token
    exchange_code(MobileLoginCode.request_for!(athlete.user))
    response.parsed_body.fetch('token')
  end

  def authorization_header(token) = { 'Authorization' => "Bearer #{token}" }

  describe 'POST /otp' do
    it 'accepts a normalized email' do
      perform_enqueued_jobs { request_otp(email: " #{email.upcase} ") }

      expect(response).to have_http_status(:accepted)
    end

    shared_examples 'a concealed email' do
      it 'returns the generic response without creating a code or sending mail' do
        expect { request_otp(email: requested_email) }.not_to have_enqueued_mail(MobileLoginMailer)

        expect(response).to have_http_status(:accepted)
        expect(MobileLoginCode.count).to be_zero
      end
    end

    context 'with an unknown email' do
      let(:requested_email) { 'unknown@example.com' }

      it_behaves_like 'a concealed email'
    end

    context 'with an unconfirmed email' do
      let(:unconfirmed_user) { create(:user, :with_email, :with_athlete) }
      let(:requested_email) { unconfirmed_user.email }

      before { unconfirmed_user.update!(confirmed_at: nil) }

      it_behaves_like 'a concealed email'
    end

    it 'does not replace or resend an active code during the cooldown' do
      request_otp

      expect { request_otp }.not_to have_enqueued_mail(MobileLoginMailer)
      expect(response).to have_http_status(:accepted)
      expect(athlete.user.mobile_login_codes.count).to eq 1
    end
  end

  describe 'POST /session' do
    it 'exchanges a delivered code for a session' do
      perform_enqueued_jobs { request_otp(email: " #{email.upcase} ") }

      exchange_code(delivered_code)

      expect(response).to have_http_status(:created)
      expect(response.parsed_body.fetch('athlete_code')).to eq athlete.code
    end

    it 'rejects an invalid code and records the failed attempt' do
      MobileLoginCode.request_for!(athlete.user)
      login_code = athlete.user.mobile_login_codes.last

      exchange_code('000000')

      expect(response).to have_http_status(:unauthorized)
      expect(login_code.reload.failed_attempts).to eq 1
    end

    it 'rejects an expired code' do
      code = MobileLoginCode.request_for!(athlete.user)
      travel MobileLoginCode::TTL + 1.second

      exchange_code(code)

      expect(response).to have_http_status(:unauthorized)
    end

    it 'rejects a replayed code' do
      code = MobileLoginCode.request_for!(athlete.user)

      exchange_code(code)
      expect(response).to have_http_status(:created)
      exchange_code(code)

      expect(response).to have_http_status(:unauthorized)
    end

    it 'rejects a locked code' do
      code = MobileLoginCode.request_for!(athlete.user)
      login_code = athlete.user.mobile_login_codes.last
      MobileLoginCode::MAX_FAILED_ATTEMPTS.times { login_code.consume!('wrong') }

      exchange_code(code)

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'authenticated session' do
    it 'authorizes the athlete endpoint' do
      get '/api/mobile/me', headers: authorization_header(issue_token), as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.dig('athlete', 'code')).to eq athlete.code
    end

    it 'revokes the token on logout' do
      token = issue_token

      delete '/api/mobile/auth/session', headers: authorization_header(token), as: :json
      expect(response).to have_http_status(:no_content)
      get '/api/mobile/me', headers: authorization_header(token), as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end
end
