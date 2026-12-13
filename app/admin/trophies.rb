# frozen_string_literal: true

ActiveAdmin.register Trophy do
  belongs_to :badge

  includes :athlete

  actions :all, except: :show

  permit_params :badge_id, :athlete_id, :date

  config.filters = false

  index download_links: false do
    selectable_column
    column :athlete
    column :date
    column :info
    column :updated_at
    actions
  end

  form do |f|
    f.semantic_errors(*f.object.errors.attribute_names)
    f.inputs do
      f.input :badge_id, as: :hidden
      f.input :athlete_id, label: 'ID участника в базе'
      f.input(
        :date,
        as: :date_picker,
        input_html: {
          value: (f.object.date || resource.badge.received_date)&.to_date&.iso8601,
          max: 2.days.from_now.to_date.iso8601,
        },
      )
    end
    f.actions
  end
end
