# frozen_string_literal: true

module Notification
  class Newsletter < ApplicationService
    TELEGRAM_CAPTION_LIMIT = 1024

    def initialize(newsletter, user, increment: true)
      @newsletter = newsletter
      @user = user
      @increment = increment
    end

    def call
      if @user.telegram_id
        deliver_by_telegram
      elsif @user.email
        UserNotificationMailer.with(host: @user.country.host).notify(@user, email_html).deliver_now
      else
        return
      end

      @newsletter.with_lock { @newsletter.update!(sent_count: @newsletter.sent_count.next) } if @increment
    rescue StandardError => e
      Rollbar.error e, user_id: @user.id, newsletter_id: @newsletter.id
    end

    private

    def email_html
      html = MarkdownConverter.to_html(@newsletter.body)
      return html unless @newsletter.picture.attached?

      picture_url = Rails.application.routes.url_helpers.url_for(@newsletter.picture.variant(:web))
      "<img src=\"#{picture_url}\" style=\"max-width:600px;width:100%\"><br>#{html}"
    end

    def deliver_by_telegram
      if @newsletter.picture.attached? && @newsletter.body.length <= TELEGRAM_CAPTION_LIMIT
        send_telegram_photo caption: @newsletter.body
      else
        send_telegram_photo if @newsletter.picture.attached?
        Channel::Telegram.deliver @user, text: @newsletter.body, disable_web_page_preview: true
      end
    end

    def send_telegram_photo(caption: nil)
      variant = @newsletter.picture.variant(:web).processed
      form_data = [
        ['chat_id', (Rails.env.local? ? ENV['DEV_TELEGRAM_ID'] : @user.telegram_id).to_s],
        ['photo', StringIO.new(variant.download), { filename: variant.filename.to_s, content_type: variant.content_type }],
        %w[parse_mode Markdown],
        ['reply_markup', Telegram::Bot::MAIN_KEYBOARD.to_json],
      ]
      form_data << ['caption', caption] if caption

      Telegram::Bot.call 'sendPhoto', form_data:
    end
  end
end
