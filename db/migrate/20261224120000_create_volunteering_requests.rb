# frozen_string_literal: true

class CreateVolunteeringRequests < ActiveRecord::Migration[8.1]
  def change
    create_table :volunteering_requests do |t|
      t.references :activity, null: false, foreign_key: true, index: false
      t.references :athlete, null: false, foreign_key: true, index: false
      t.integer :role, null: false
      t.text :comment
      t.integer :status, null: false, default: 0
      t.references :volunteer, foreign_key: { on_delete: :nullify }
      t.references :reviewed_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.datetime :reviewed_at
      t.timestamps
    end

    add_index :volunteering_requests, %i[athlete_id activity_id role],
              unique: true,
              name: 'index_volunteering_requests_on_athlete_activity_role'
    add_index :volunteering_requests, %i[activity_id status]
  end
end
