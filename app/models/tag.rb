class Tag < ApplicationRecord
  belongs_to :user, optional: true
  has_many :reading_tags, dependent: :destroy
  has_many :readings, through: :reading_tags

  enum :kind, { system: "system", custom: "custom" }, suffix: true

  before_validation :normalize_name

  validates :name, presence: true, length: { maximum: 50 }
  validates :normalized_name, presence: true, uniqueness: { scope: :user_id }, if: :custom_kind?
  validates :code, presence: true, uniqueness: true, if: :system_kind?
  validates :user, presence: true, if: :custom_kind?
  validates :user, absence: true, if: :system_kind?
  validates :code, absence: true, if: :custom_kind?

  scope :system_tags, -> { system_kind.order(:name) }
  scope :custom_tags, -> { custom_kind.order(:name) }

  def display_name
    system_kind? ? I18n.t("system_tags.#{code}") : name
  end

  private
    def normalize_name
      self.name = name.to_s.strip.gsub(/\s+/, " ")
      self.normalized_name = name.downcase
    end
end
