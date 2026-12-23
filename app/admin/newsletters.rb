# frozen_string_literal: true

ActiveAdmin.register Newsletter do
  menu priority: 99
  includes picture_attachment: :blob
  permit_params :body, :picture

  config.filters = false
  config.sort_order = 'created_at_desc'

  index download_links: false do
    selectable_column
    id_column
    column(:body) { |nl| simple_format nl.body.truncate(200) }
    column(:picture) { |nl| nl.picture.attached? }
    column :sent_count
    actions
  end

  show do
    attributes_table do
      row(:picture) { |nl| image_tag nl.picture.variant(:web), class: 'img-badge' if nl.picture.attached? }
      row(:body) { |nl| simple_format nl.body }
      row :sent_count
      row :updated_at
      row :created_at
    end
  end

  form partial: 'form'

  member_action :notify, method: :post do
    authorize! :manage, resource
    Notification::Newsletter.call resource, current_user, increment: false
    redirect_to admin_newsletter_path(resource), notice: I18n.t('active_admin.newsletters.notified')
  end

  action_item :notify, only: :show do
    link_to 'Отправить себе', notify_admin_newsletter_path(resource), method: :post
  end

  sidebar :markdown_help, only: %i[show edit] do
    para 'Для выделения текста используйте следующие символы:'
    ul do
      li '*жирный текст*'
      li '_наклонный текст_'
      li '[ссылка](http://www.example.com/)'
      li '`моноширный текст`'
    end
    para a('Подробнее', href: 'https://core.telegram.org/bots/api#markdown-style', target: '_blank')
  end
end
