class DailyReadingStatistics
  Day = Data.define(:date, :systolic, :diastolic, :pulse, :readings_count)
  Result = Data.define(:days, :readings_count)

  def self.call(readings:, start_date:, end_date:, timezone:)
    new(readings:, start_date:, end_date:, timezone:).call
  end

  def initialize(readings:, start_date:, end_date:, timezone:)
    @readings = readings
    @start_date = start_date
    @end_date = end_date
    @timezone = timezone
  end

  def call
    grouped_readings = readings.group_by { |reading| reading.measured_at.in_time_zone(timezone).to_date }
    days = (start_date..end_date).map { |date| summarize(date, grouped_readings.fetch(date, [])) }

    Result.new(days:, readings_count: readings.size)
  end

  private
    attr_reader :readings, :start_date, :end_date, :timezone

    def summarize(date, readings_for_day)
      Day.new(
        date:,
        systolic: average(readings_for_day, :systolic),
        diastolic: average(readings_for_day, :diastolic),
        pulse: average(readings_for_day, :pulse),
        readings_count: readings_for_day.size
      )
    end

    def average(items, attribute)
      values = items.filter_map { |item| item.public_send(attribute) }
      (values.sum.fdiv(values.size)).round if values.any?
    end
end
