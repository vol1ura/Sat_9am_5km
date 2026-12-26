# frozen_string_literal: true

module Ui
  class ModalComponent < ApplicationComponent
    renders_one :title

    def initialize(id:, **html_options)
      super()
      @id = id
      @html_options = html_options
    end

    private

    def dialog_options
      @html_options.except(:data, :class).merge(
        id: @id,
        data: { controller: 'dialog' }.merge(@html_options.fetch(:data, {})),
        class: [
          'fixed inset-0 z-50 m-auto w-[calc(100%-2rem)] max-w-lg rounded-xl border border-line bg-surface',
          'p-0 text-ink shadow-xl backdrop:bg-black/40 open:animate-in',
          @html_options[:class],
        ].compact.join(' '),
        'aria-labelledby': "#{@id}-title",
      ).compact
    end
  end
end
