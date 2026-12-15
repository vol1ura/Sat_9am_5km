# frozen_string_literal: true

RSpec.describe TelegramVerificationMailer do
  let(:user) { create(:user, :with_email, country_id: 1) }
  let(:mail) { described_class.with(user: user, code: '1234').verification_code }

  it 'renders the localized telegram verification code email' do
    expect(mail.subject).to eq('Код привязки Telegram к профилю С95')
    expect(mail.to).to eq([ENV.fetch('ADMIN_EMAIL')])
    expect(mail.body.encoded).to include(user.first_name).and include('1234')
  end
end
