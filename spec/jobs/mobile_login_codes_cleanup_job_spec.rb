# frozen_string_literal: true

RSpec.describe MobileLoginCodesCleanupJob do
  it 'enqueues on low queue' do
    expect { described_class.perform_later }.to have_enqueued_job.on_queue('low')
  end

  it 'deletes codes expired more than a day ago' do
    user = create(:user, :with_email)
    recent = user.mobile_login_codes.create!(code_digest: 'digest', expires_at: 1.minute.ago)
    stale = user.mobile_login_codes.create!(code_digest: 'digest', expires_at: 2.days.ago)

    expect { described_class.perform_now }.to change(MobileLoginCode, :count).by(-1)
    expect(MobileLoginCode).to exist(recent.id)
    expect(MobileLoginCode).not_to exist(stale.id)
  end
end
