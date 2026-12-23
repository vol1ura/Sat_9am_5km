# frozen_string_literal: true

class RemovePictureLinkFromNewsletters < ActiveRecord::Migration[8.1]
  def change
    remove_column :newsletters, :picture_link, :string
  end
end
