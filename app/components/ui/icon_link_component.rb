# frozen_string_literal: true

module Ui
  class IconLinkComponent < ApplicationComponent
    TONES = {
      default: 'text-ink-muted hover:text-ink',
      success: 'text-success hover:opacity-70',
      danger: 'text-danger hover:opacity-70',
    }.freeze

    def initialize(href:, icon:, label:, tone: :default, **html_options)
      super()
      @href = href
      @icon = icon
      @label = label
      @tone = tone
      @html_options = html_options
    end

    def call
      classes = [
        'inline-flex items-center justify-center leading-none transition-opacity p-1',
        'rounded-sm focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-focus-ring',
        TONES.fetch(@tone, TONES[:default]),
        @html_options[:class],
      ].compact.join(' ')

      opts = @html_options.except(:class, :aria).merge(
        class: classes,
        title: @html_options.fetch(:title, @label),
        aria: { label: @label }.merge(@html_options.fetch(:aria, {})),
      )

      link_to(@href, **opts) do
        tag.i(class: "fa-solid fa-#{@icon}", aria: { hidden: true })
      end
    end
  end
end
