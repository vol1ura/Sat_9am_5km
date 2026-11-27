# frozen_string_literal: true

RSpec.describe MobileLoginMailer do
  let(:user) { create(:user, :with_email, country_id: 1) }
  let(:mail) { described_class.with(user: user, code: '123456').login_code }

  it 'renders the localized login code email' do
    expect(mail.subject).to eq('Код входа в приложение Волонтёр С95')
    expect(mail.to).to eq([ENV.fetch('ADMIN_EMAIL')])
    expect(mail.body.encoded).to include(user.first_name).and include('123456')
  end
end
