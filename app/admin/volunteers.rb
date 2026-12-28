# frozen_string_literal: true

ActiveAdmin.register Volunteer do
  belongs_to :activity

  actions :all, except: :show

  includes :athlete

  permit_params :role, :activity_id, :athlete_id, :comment

  config.sort_order = 'role_asc'
  config.filters = false
  config.paginate = false

  controller do
    def update
      update!(notice: t('.successful', volunteer_name: resource.name)) { collection_path }
    end

    def create
      create!(notice: t('.successful')) { collection_path }
    end
  end

  after_save { |volunteer| volunteer.activity.postprocessing }

  index download_links: [:csv], title: -> { t '.title', date: l(@activity.date) } do
    selectable_column
    column :athlete
    column(:role) { |v| human_volunteer_role v.role }
    column :comment
    actions
  end

  csv do
    column(:role) { |v| human_volunteer_role v.role }
    column :name
    column(:code) { |v| v.athlete.code }
  end

  form partial: 'form'

  action_item :activity, only: :index, if: proc { can?(:read, activity) } do
    link_to 'Просмотр забега', admin_activity_path(activity.id)
  end

  action_item(
    :volunteering_requests,
    only: :index,
    if: proc { can?(:read, VolunteeringRequest.new(activity:)) },
  ) do
    link_to(
      "Заявки на волонтёрство (#{activity.volunteering_requests.pending.count})",
      admin_activity_volunteering_requests_path(activity),
    )
  end

  action_item(
    :volunteering_positions,
    only: :index,
    if: proc { can?(:read, VolunteeringPosition.new(event: activity.event)) },
  ) { link_to 'Настройка позиций', admin_event_volunteering_positions_path(activity.event) }
end
