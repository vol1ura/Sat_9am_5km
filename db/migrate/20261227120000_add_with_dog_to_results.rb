# frozen_string_literal: true

class AddWithDogToResults < ActiveRecord::Migration[8.1]
  def change
    add_column :results, :with_dog, :boolean, default: false, null: false
  end
end
