# frozen_string_literal: true

class AddEmojiToPostSignalRequests < ActiveRecord::Migration[7.0]
  def change
    add_column :post_signal_requests, :emoji, :string, limit: 16, null: true
  end
end
