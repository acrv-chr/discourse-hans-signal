# frozen_string_literal: true

class PostSignalRequest < ActiveRecord::Base
  belongs_to :user
  belongs_to :target_user, class_name: "User", optional: true
  belongs_to :topic, optional: true
  belongs_to :post, optional: true

  scope :active, -> { where(acknowledged_at: nil) }

  validates :user_id, presence: true
  validates :index_value, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 1 }
  validates :emoji, length: { maximum: 16 }, allow_blank: true
  validate :index_within_site_setting_max

  def self.recently_requested?(user_id:)
    cooldown = SiteSetting.hans_signal_cooldown_hours.hours.ago
    where(user_id: user_id).where("created_at > ?", cooldown).exists?
  end

  def self.global_aggregate
    row = active.pick(Arel.sql("COUNT(*)"), Arel.sql("COALESCE(SUM(index_value), 0)"))
    emojis = active.where.not(emoji: [nil, ""]).order(created_at: :desc).pluck(:emoji).uniq.first(12)
    { count: row[0].to_i, index_sum: row[1].to_i, emojis: emojis }
  end

  private

  def index_within_site_setting_max
    return if index_value.blank?

    max = SiteSetting.hans_signal_max_index
    errors.add(:index_value, "must be between 1 and #{max}") if index_value > max
  end
end
