class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :recognition_attempts, dependent: :destroy
  has_many :readings, dependent: :destroy
  has_many :measurement_series, dependent: :destroy
  has_many :tags, dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :email_address, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 12 }, if: -> { password.present? }
  validates :locale, inclusion: { in: %w[en ru] }, allow_nil: true
  validate :timezone_must_be_valid

  private
    def timezone_must_be_valid
      TZInfo::Timezone.get(timezone)
    rescue TZInfo::InvalidTimezoneIdentifier
      errors.add(:timezone, :invalid_timezone)
    end
end
