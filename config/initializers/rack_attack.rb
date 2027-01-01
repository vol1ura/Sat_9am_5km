# frozen_string_literal: true

class Rack::Attack
  WHITELIST_IPS = ENV['RACK_ATTACK_WHITELIST_IPS'].to_s.split(',').freeze

  safelist('ip-whitelist') { |req| req.ip.in?(WHITELIST_IPS) }

  # Throttle requests by IP
  #
  # Key: "rack::attack:#{Time.now.to_i/:period}:req/ip:#{req.ip}"
  [
    [8, 4],
    [16, 15],
    [32, 60],
    [64, 180],
  ].each do |limit, period|
    throttle("req/ip-#{limit}", limit: limit, period: period.seconds) do |req|
      next if req.path.include?('/statistics/')

      req.ip if req.path.start_with?('/activities', '/athletes/', '/user') || req.path == '/pages/submit_feedback'
    end
  end

  throttle('athletes/ip', limit: 50, period: 30.seconds) do |req|
    req.ip if req.path.match?(%r{^/athletes[^/]})
  end

  throttle('auth_links/ip', limit: 10, period: 1.minute) do |req|
    req.ip if req.path.start_with?('/auth_links/')
  end

  throttle('email_sessions/ip', limit: 5, period: 5.minutes) do |req|
    req.ip if req.path.start_with?('/email_sessions') && req.post?
  end

  throttle('mobile_otp_request/ip', limit: 10, period: 5.minutes) do |req|
    req.ip if req.path == '/api/mobile/auth/otp' && req.post?
  end

  throttle('mobile_otp_verify/ip', limit: 15, period: 5.minutes) do |req|
    req.ip if req.path == '/api/mobile/auth/session' && req.post?
  end

  blocklist('form-posts-without-session') do |req|
    !Rails.env.test? && req.post? &&
      %w[/pages/submit_feedback /user].include?(req.path) &&
      req.cookies[Rails.application.config.session_options[:key]].blank?
  end

  blocklist('scrapers') do |req|
    next false unless req.path.match?(%r{\A/(activities|athletes)/\d+})

    Allow2Ban.filter("scraper:#{req.ip}", maxretry: 160, findtime: 15.minutes, bantime: 1.week) do
      !req.path.match?(%r{/(best_result|statistics|duels)})
    end
  end

  blocklist('pentesters') do |req|
    ban_key = "rack_attack:pentesters:ban:#{req.ip}"
    next true if Rails.cache.read(ban_key)

    if req.env['HTTP_ACCEPT'].to_s.include?('../../')
      Rails.cache.write(ban_key, true, expires_in: 2.days)
    else
      false
    end
  end
end

ActiveSupport::Notifications.subscribe(/(?<!safelist)\.rack_attack\z/) do |_name, _start, _finish, _request_id, payload|
  req = payload[:request]
  Rails.logger.warn(
    "RackAttack triggered: IP '#{req.ip}' with type '#{req.env['rack.attack.match_type']}', " \
    "matched by '#{req.env['rack.attack.matched']}', UA: '#{req.user_agent}'",
  )
end
