class MeasurementSeries < ApplicationRecord
  belongs_to :user
  has_many :readings, dependent: :destroy

  validates :started_at, presence: true
  validate :finished_at_is_not_before_start
  validate :only_one_active_series, if: -> { finished_at.nil? }

  scope :recent_first, -> { order(started_at: :desc) }

  def active?
    finished_at.nil?
  end

  def included_readings
    readings.reject(&:excluded_from_series_average?)
  end

  def average_for(attribute)
    values = included_readings.filter_map { |reading| reading.public_send(attribute) }
    (values.sum.fdiv(values.size)).round if values.any?
  end

  def included_readings_count
    included_readings.size
  end

  def destroy_if_empty_and_active!
    return false unless active?

    with_lock do
      return false if readings.exists? || RecognitionAttempt.exists?(measurement_series: self)

      destroy!
    end

    true
  end

  private
    def finished_at_is_not_before_start
      return if finished_at.blank? || started_at.blank? || finished_at >= started_at

      errors.add(:finished_at, :before_start)
    end

    def only_one_active_series
      return unless user&.measurement_series&.where(finished_at: nil)&.where&.not(id: id)&.exists?

      errors.add(:base, :active_series_exists)
    end
end
