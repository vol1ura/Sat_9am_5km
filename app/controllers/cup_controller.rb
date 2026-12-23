# frozen_string_literal: true

class CupController < ApplicationController
  CALLBACK_PATH = '/api/v1/auth/s95/callback'
  ALLOWED_TOP_LEVEL_DOMAINS = %i[ru rs by kz].freeze

  prepend_before_action :ensure_configured!
  before_action :authenticate_user!

  def authorize
    athlete = Athlete.eager_load(:event, user: { image_attachment: :blob }).find_by(user_id: current_user.id)
    return redirect_to(root_path, alert: t('cup.missing_athlete')) unless athlete

    token = ::Cup::SsoToken.build(payload_for(athlete))
    redirect_to callback_url(token), allow_other_host: true
  end

  private

  def ensure_configured!
    return if ::Cup::SsoToken.configured? && ALLOWED_TOP_LEVEL_DOMAINS.include?(top_level_domain)

    render_not_found
  end

  def callback_url(token)
    URI::HTTPS.build(
      host: "cup.s95.#{top_level_domain}",
      path: CALLBACK_PATH,
      query: URI.encode_www_form(token:, state:),
    ).to_s
  end

  def payload_for(athlete)
    image = athlete.user.image
    {
      user_id: current_user.id,
      athlete_id: athlete.id,
      name: athlete.name,
      gender: athlete.gender,
      home_event_code: athlete.event&.code_name,
      avatar_url: image.attached? ? url_for(image.variant(:web)) : nil,
      jti: SecureRandom.uuid,
      state: state,
      exp: 60.seconds.from_now.to_i,
    }
  end

  def state
    @state ||= params[:state].to_s.tap do |value|
      raise ActionController::BadRequest unless value.match?(/\A[0-9a-f]{32,128}\z/)
    end
  end
end
