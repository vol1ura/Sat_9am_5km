# frozen_string_literal: true

class DropPgheroQueryStats < ActiveRecord::Migration[8.1]
  def up
    drop_table :pghero_query_stats, if_exists: true
    drop_table :pghero_queries, if_exists: true
  end

  def down; end
end
