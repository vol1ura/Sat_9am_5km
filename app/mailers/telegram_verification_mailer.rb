# frozen_string_literal: true

class TelegramVerificationMailer < ApplicationMailer
  TTL = 5.minutes

  def verification_code
    @user = params[:user]
    @code = params[:code]
    @ttl_minutes = TTL / 1.minute

    I18n.with_locale(@user.country.locale) do
      mail to: email(@user), subject: t('.subject')
    end
  end

  private

  def set_mailer_context
    params[:host] ||= params[:user].country.host
    super
  end
end
