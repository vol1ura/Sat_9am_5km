# frozen_string_literal: true

class ReplaceMobilePairingCodesWithLoginCodes < ActiveRecord::Migration[8.1]
  def change
    rename_table :mobile_pairing_codes, :mobile_login_codes
  end
end
