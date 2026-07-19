class RecognitionAttempt < ApplicationRecord
  HARD_TTL = 30.minutes

  belongs_to :user
  belongs_to :measurement_series, optional: true
  has_one_attached :original_image, dependent: :purge
  has_one_attached :normalized_image, dependent: :purge

  enum :status, {
    pending: "pending", normalizing: "normalizing", processing: "processing",
    recognizing: "recognizing", review: "review", failed: "failed", expired: "expired"
  }, suffix: true

  enum :suggested_date_source, {
    filename: "filename", current_time: "current_time", manual: "manual"
  }, suffix: true

  before_destroy :purge_images

  validates :suggested_measured_at, :suggested_timezone, :expires_at, presence: true
  validate :series_belongs_to_user
  validate :timezone_must_be_valid

  scope :expired_before, ->(time) { where(expires_at: ..time) }

  def purge_images
    original_image.purge if original_image.attached?
    normalized_image.purge if normalized_image.attached?
  end

  private
    def series_belongs_to_user
      return if measurement_series.blank? || measurement_series.user == user

      errors.add(:measurement_series, :unavailable)
    end

    def timezone_must_be_valid
      TZInfo::Timezone.get(suggested_timezone) if suggested_timezone.present?
    rescue TZInfo::InvalidTimezoneIdentifier
      errors.add(:suggested_timezone, :invalid_timezone)
    end
end
