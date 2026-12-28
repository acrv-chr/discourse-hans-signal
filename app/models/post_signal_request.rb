# frozen_string_literal: true

class PostSignalRequest < ActiveRecord::Base
  EMOJI_REGEX = /\p{Extended_Pictographic}|\p{Regional_Indicator}/

  belongs_to :user

  scope :active, -> { where(acknowledged_at: nil) }

  validates :user_id, presence: true
  validates :index_value,
            presence: true,
            numericality: {
              only_integer: true,
              greater_than_or_equal_to: 1,
            }
  validates :emoji, length: { maximum: 16 }, allow_blank: true
  validate :index_within_site_setting_max
  validate :emoji_is_a_single_emoji

  # nil when the user is free to call Hans.
  def self.cooldown_ends_at(user_id:)
    last_call = where(user_id: user_id).maximum(:created_at)
    return if last_call.blank?

    ends_at = last_call + SiteSetting.hans_signal_cooldown_hours.hours
    ends_at if ends_at.future?
  end

  private

  def index_within_site_setting_max
    return if index_value.blank?

    max = SiteSetting.hans_signal_max_index
    errors.add(:base, I18n.t("hans_signal.errors.invalid_index", max: max)) if index_value > max
  end

  def emoji_is_a_single_emoji
    return if emoji.blank?
    return if emoji.match?(/\A\X\z/) && emoji.match?(EMOJI_REGEX)

    errors.add(:base, I18n.t("hans_signal.errors.invalid_emoji"))
  end
end
