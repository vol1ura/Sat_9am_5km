# frozen_string_literal: true

class ReplaceMobilePairingCodesWithLoginCodes < ActiveRecord::Migration[8.1]
  def change
    drop_table :mobile_pairing_codes do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.string :code_digest, null: false
      t.datetime :expires_at, null: false
      t.datetime :consumed_at
      t.integer :failed_attempts, null: false, default: 0
      t.timestamps
      t.index %i[user_id expires_at]
    end

    create_table :mobile_login_codes do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.string :code_digest, null: false
      t.datetime :expires_at, null: false
      t.datetime :consumed_at
      t.integer :failed_attempts, null: false, default: 0
      t.timestamps
    end

    add_index :mobile_login_codes, %i[user_id expires_at]
  end
end
