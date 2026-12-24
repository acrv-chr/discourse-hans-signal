# frozen_string_literal: true

class CreatePostSignalRequests < ActiveRecord::Migration[7.0]
  def change
    create_table :post_signal_requests do |t|
      t.integer :user_id, null: false
      t.integer :target_user_id, null: true
      t.integer :topic_id, null: true
      t.integer :post_id, null: true
      t.integer :index_value, null: false, default: 1
      t.datetime :acknowledged_at, null: true

      t.timestamps
    end

    add_index :post_signal_requests, :user_id
    add_index :post_signal_requests, :target_user_id
    add_index :post_signal_requests, :topic_id
    add_index :post_signal_requests, :post_id
    add_index :post_signal_requests,
              :user_id,
              unique: true,
              where: "acknowledged_at IS NULL",
              name: "idx_post_signal_unique_active_user"
  end
end
