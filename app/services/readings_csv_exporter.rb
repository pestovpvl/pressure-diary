require "csv"

class ReadingsCsvExporter
  HEADERS = %w[
    date time timezone systolic diastolic pulse measurement_series_id tags comment input_source date_source
  ].freeze
  FORMULA_PREFIX = /\A\s*[=+\-@]/

  def self.call(user:)
    new(user:).call
  end

  def initialize(user:)
    @user = user
  end

  def call
    csv_data = CSV.generate(headers: HEADERS, write_headers: true) { |csv| csv_rows(csv) }
    "\uFEFF#{csv_data}"
  end

  private
    attr_reader :user

    def readings
      user.readings.where.not(confirmed_at: nil).includes(:tags).order(:measured_at, :id)
    end

    def csv_rows(csv)
      readings.each do |reading|
        local_time = reading.measured_at.in_time_zone(reading.timezone)
        csv << [
          local_time.to_date.iso8601,
          local_time.strftime("%H:%M:%S"),
          reading.timezone,
          reading.systolic,
          reading.diastolic,
          reading.pulse,
          reading.measurement_series_id,
          safe_cell(reading.tags.sort_by(&:display_name).map(&:display_name).join("; ")),
          safe_cell(reading.comment),
          reading.input_source,
          reading.date_source
        ]
      end
    end

    def safe_cell(value)
      text = value.to_s
      FORMULA_PREFIX.match?(text) ? "'#{text}" : text
    end
end
