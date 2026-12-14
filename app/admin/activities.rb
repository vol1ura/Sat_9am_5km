# frozen_string_literal: true

ActiveAdmin.register Activity do
  includes :event

  permit_params :description, :published, :event_id, :date

  menu priority: 2

  filter :date
  filter :event, label: 'Забег', collection: -> { Event.authorized_for(current_user) }, as: :searchable_select

  scope :all
  scope :published
  scope :unpublished

  config.batch_actions = false
  config.sort_order = 'date_desc'

  index download_links: false do
    column :date
    column :event_name
    column :published
    actions
  end

  show(title: ->(a) { "Забег №#{a.number}" }) { render activity }

  form title: 'Загрузка забега', multipart: true, partial: 'form'

  controller do
    def destroy
      unless resource.published?
        resource.clear_live_results! if resource.token
        return super
      end

      flash[:error] = t '.forbidden_for_published'
      redirect_to resource_path
    end
  end

  after_save do |activity|
    if activity.valid?
      TimerProcessingService.call activity, params[:activity][:timer]
      scanners = params[:activity][:scanners]&.compact_blank || []
      scanners.each { |file| ScannerProcessingService.call activity, file }
      flash[:notice] = t '.success_upload' if params[:activity][:timer] || scanners.any?
    end
  rescue CSV::MalformedCSVError
    flash[:error] = t '.failed_upload'
  rescue TimerProcessingService::FormatError => e
    flash[:error] = t '.bad_timer_format', message: e.message
  rescue ActiveRecord::RecordInvalid
    flash[:error] = t '.bad_data'
  rescue StandardError => e
    Rollbar.error e
    flash[:error] = t '.bad_files'
  end

  config.remove_action_item :destroy

  action_item :results, only: %i[show edit], priority: 1, if: proc { resource.token.nil? && can?(:update, resource) } do
    link_to 'Редактор результатов', admin_activity_results_path(resource)
  end

  action_item :volunteers, only: %i[show edit], priority: 2, if: proc { can?(:update, resource) } do
    link_to 'Редактор волонтёров', admin_activity_volunteers_path(resource)
  end

  action_item :toggle_mode, only: %i[show edit], priority: 11, if: proc { resource.mode_switchable? } do
    link_to(
      resource.token ? 'Ручной режим' : 'Авто режим',
      toggle_mode_admin_activity_path(resource),
      method: :patch,
      data: { confirm: t("admin.activities.toggle_mode.#{resource.token ? 'manual' : 'auto'}.confirm") },
    )
  end

  action_item :publish, only: :show, priority: 12, class: 'activity-publish', if: proc {
    can?(:update, resource) && resource.token.nil? && !resource.published &&
      resource.results.exists? && resource.correct?
  } do
    link_to(
      'Опубликовать',
      publish_admin_activity_path(resource),
      method: :patch,
      data: { confirm: t('admin.activities.publish.confirm') },
    )
  end

  action_item :destroy, only: :show, priority: 13, class: 'activity-delete', if: proc {
    controller.action_methods.include?('destroy') && authorized?(ActiveAdmin::Auth::DESTROY, resource)
  } do
    localizer = ActiveAdmin::Localizers.resource(active_admin_config)
    link_to localizer.t(:delete_model), resource_path(resource), method: :delete,
                                                                 data: { confirm: localizer.t(:delete_confirmation) }
  end

  member_action :publish, method: :patch do
    authorize! :update, resource
    raise ActiveAdmin::AccessDenied.new(current_user, :update, resource) if resource.published? || resource.token?

    errors = Activities::Publish.call(resource)
    if errors.include?('empty_protocol')
      flash[:error] = t '.empty_protocol'
    elsif errors.include?('doubled_results')
      flash[:error] = t '.has_doubled_results'
    elsif errors.any?
      flash[:error] = t '.incorrect_protocol'
    else
      flash[:notice] = t '.successfully_published'
    end
    redirect_to admin_activity_path(resource)
  end

  member_action :toggle_mode, method: :patch do
    authorize! :update, resource
    raise ActiveAdmin::AccessDenied.new(current_user, :update, resource) unless resource.mode_switchable?

    Activities::ToggleMode.call(resource, automatic: !resource.token?)
    redirect_path = request.referer&.end_with?('edit') ? edit_admin_activity_path(resource) : admin_activity_path(resource)
    redirect_to redirect_path, notice: t(".#{resource.token ? 'auto' : 'manual'}.success")
  end
end
