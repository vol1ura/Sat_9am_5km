# frozen_string_literal: true

RSpec.describe MobileLoginCode do
  let(:user) { create(:user, :with_email, :with_athlete) }

  it 'generates a six-digit single-use code without storing the raw value' do
    code = described_class.request_for!(user)
    login_code = user.mobile_login_codes.last

    expect(code).to match(/\A\d{6}\z/)
    expect(login_code.code_digest).not_to include(code)
    expect { login_code.consume!(code) }.to change(login_code, :consumed_at).from(nil)
    expect(login_code.consume!(code)).to be false
  end

  it 'does not replace an active code during the request cooldown' do
    first_code = described_class.request_for!(user)

    expect { expect(described_class.request_for!(user)).to be_nil }
      .not_to change(user.mobile_login_codes, :count)
    expect(user.mobile_login_codes.last.consume!(first_code)).to be true
  end

  it 'replaces the active code after the request cooldown' do
    first_code = described_class.request_for!(user)
    travel described_class::TTL + 1.second

    second_code = described_class.request_for!(user)

    expect(second_code).to match(/\A\d{6}\z/)
    expect(user.mobile_login_codes.first.consume!(first_code)).to be false
    expect(user.mobile_login_codes.last.consume!(second_code)).to be true
  end

  it 'expires and locks after five failed attempts' do
    code = described_class.request_for!(user)
    login_code = user.mobile_login_codes.last
    described_class::MAX_FAILED_ATTEMPTS.times { login_code.consume!('wrong') }

    expect(login_code.reload.failed_attempts).to eq described_class::MAX_FAILED_ATTEMPTS
    expect(login_code.consume!(code)).to be false

    travel described_class::TTL + 1.second
    expect(described_class.request_for!(user)).to match(/\A\d{6}\z/)
  end
end
