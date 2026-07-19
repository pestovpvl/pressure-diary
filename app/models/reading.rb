class Reading < ApplicationRecord
  MAX_FUTURE_SKEW = 5.minutes

  belongs_to :user
  belongs_to :measurement_series, optional: true
  has_many :reading_tags, dependent: :destroy
  has_many :tags, through: :reading_tags

  enum :input_source, { manual: "manual", photo: "photo" }, suffix: true
  enum :date_source, { filename: "filename", current_time: "current_time", manual: "manual" }, suffix: true

  validates :systolic, inclusion: { in: 40..300 }
  validates :diastolic, inclusion: { in: 30..200 }
  validates :pulse, inclusion: { in: 25..250 }, allow_nil: true
  validates :measured_at, :timezone, :confirmed_at, presence: true
  validates :comment, length: { maximum: 2_000 }
  validate :systolic_is_above_diastolic
  validate :measured_at_is_not_far_in_future
  validate :timezone_must_be_valid
  validate :series_belongs_to_user
  validate :series_is_active_for_new_reading, on: :create
  validate :tags_are_available_to_user

  scope :recent_first, -> { order(measured_at: :desc) }

  private
    def systolic_is_above_diastolic
      return if systolic.blank? || diastolic.blank? || systolic > diastolic

      errors.add(:systolic, :not_above_diastolic)
    end

    def measured_at_is_not_far_in_future
      return if measured_at.blank? || measured_at <= Time.current + MAX_FUTURE_SKEW

      errors.add(:measured_at, :future)
    end

    def timezone_must_be_valid
      TZInfo::Timezone.get(timezone) if timezone.present?
    rescue TZInfo::InvalidTimezoneIdentifier
      errors.add(:timezone, :invalid_timezone)
    end

    def series_belongs_to_user
      return if measurement_series.blank? || measurement_series.user == user

      errors.add(:measurement_series, :unavailable)
    end

    def series_is_active_for_new_reading
      return if measurement_series.blank? || measurement_series.active?

      errors.add(:measurement_series, :finished)
    end

    def tags_are_available_to_user
      return if tags.all? { |tag| tag.system_kind? || tag.user == user }

      errors.add(:tags, :unavailable)
    end
end
