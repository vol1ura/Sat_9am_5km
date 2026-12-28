# frozen_string_literal: true

ActiveAdmin.register VolunteeringRequest do
  belongs_to :activity

  actions :index, :destroy

  includes :athlete

  config.batch_actions = false
  config.filters = false
  config.paginate = true
  config.sort_order = 'created_at_desc'

  scope :pending, default: true
  scope :accepted
  scope :rejected
  scope :all

  action_item :activity, only: :index do
    link_to 'Просмотр забега', admin_activity_path(activity.id)
  end

  action_item :results, only: :index, if: proc { can?(:update, activity) } do
    link_to 'Редактор результатов', admin_activity_results_path(activity)
  end

  action_item :volunteers, only: :index, if: proc { can?(:update, activity) } do
    link_to 'Редактор волонтёров', admin_activity_volunteers_path(activity)
  end

  controller do
    def apply_sorting(chain)
      chain.reorder(created_at: :desc, id: :desc)
    end

    def scoped_collection
      if current_user.admin?
        end_of_association_chain
      else
        event_ids = current_user.permissions.where(subject_class: 'Volunteer').select(:event_id).distinct
        end_of_association_chain.joins(:activity).where(activity: { event_id: event_ids })
      end
    end

    def destroy
      authorize! :manage, resource
      VolunteeringRequests::DeleteRejected.call resource
      redirect_to collection_path, notice: t('.success')
    rescue VolunteeringRequests::Failure => e
      redirect_to collection_path, alert: e.message
    end
  end

  member_action :accept, method: :patch do
    authorize! :manage, resource
    VolunteeringRequests::Accept.call resource, reviewer: current_user
    redirect_to collection_path, notice: t('.success')
  rescue VolunteeringRequests::Failure => e
    redirect_to collection_path, alert: e.message
  end

  member_action :reject, method: :patch do
    authorize! :manage, resource
    VolunteeringRequests::Reject.call resource, reviewer: current_user
    redirect_to collection_path, notice: t('.success')
  rescue VolunteeringRequests::Failure => e
    redirect_to collection_path, alert: e.message
  end

  index download_links: false, title: -> { t '.title', date: l(@activity.date, format: :brief) } do
    column(:athlete) do |volunteering_request|
      link_to volunteering_request.athlete.name, admin_athlete_path(volunteering_request.athlete)
    end
    column(:role) { human_volunteer_role it.role }
    column :comment
    column(:status) do |volunteering_request|
      statuses = { 'pending' => 'На рассмотрении', 'accepted' => 'Принята', 'rejected' => 'Отклонена' }
      status = statuses.fetch(volunteering_request.status)
      removed = volunteering_request.accepted? && volunteering_request.volunteer_id.nil?
      removed ? "#{status} (волонтёр удалён)" : status
    end
    column :created_at
    column :reviewed_at
    actions(name: :actions, defaults: false) do |volunteering_request|
      name = volunteering_request.athlete.name
      if volunteering_request.pending?
        item(
          'Принять',
          accept_admin_activity_volunteering_request_path(volunteering_request.activity_id, volunteering_request),
          method: :patch,
          data: {
            confirm: "Принять заявку #{name}? Участник получит уведомление об одобрении, заявка станет окончательной.",
          },
        )
        item(
          'Отклонить',
          reject_admin_activity_volunteering_request_path(volunteering_request.activity_id, volunteering_request),
          method: :patch,
          data: { confirm: "Отклонить заявку #{name}? Участник получит уведомление, а место освободится." },
        )
      elsif volunteering_request.rejected?
        item(
          'Удалить',
          admin_activity_volunteering_request_path(volunteering_request.activity_id, volunteering_request),
          method: :delete,
          data: {
            confirm: "Удалить отклонённую заявку #{name}? После этого участник сможет снова подать заявку на эту роль.",
          },
        )
      end
    end
  end
end
