class MeasurementDateResolver
  Result = Data.define(:measured_at, :timezone, :date_source)

  MIN_YEAR = 2_000
  MAX_YEAR = 2_100
  MAX_FUTURE_SKEW = 24.hours

  FORMATS = [
    {
      regex: /(?<!\d)(?<date>\d{8})[_-](?<time>\d{6})(?:\d{3})?(?!\d)/,
      components: ->(match) {
        [ match[:date][0, 4], match[:date][4, 2], match[:date][6, 2],
          match[:time][0, 2], match[:time][2, 2], match[:time][4, 2] ]
      }
    },
    {
      regex: /(?<!\d)(?<date>\d{8})[_-](?<time>\d{4})(?!\d)/,
      components: ->(match) {
        [ match[:date][0, 4], match[:date][4, 2], match[:date][6, 2],
          match[:time][0, 2], match[:time][2, 2], "0" ]
      }
    },
    {
      regex: /(?<!\d)(?<year>\d{4})-(?<month>\d{2})-(?<day>\d{2})(?:[_-]| at | )(?<hour>\d{2})[-.](?<minute>\d{2})[-.](?<second>\d{2})(?!\d)/,
      components: ->(match) { %i[year month day hour minute second].map { |name| match[name] } }
    },
    {
      regex: /(?<!\d)(?<year>\d{4})_(?<month>\d{2})_(?<day>\d{2})_(?<hour>\d{2})_(?<minute>\d{2})_(?<second>\d{2})(?!\d)/,
      components: ->(match) { %i[year month day hour minute second].map { |name| match[name] } }
    }
  ].freeze

  def self.call(filename:, timezone:, current_time: Time.current)
    new(filename:, timezone:, current_time:).call
  end

  def initialize(filename:, timezone:, current_time:)
    @filename = filename
    @timezone = timezone
    @current_time = current_time
    @zone = Time.find_zone!(timezone)
  end

  def call
    candidates = FORMATS.flat_map { |format| candidates_for(format) }.uniq(&:to_i)
    candidate = candidates.one? ? candidates.first : nil

    if candidate && candidate <= current_time + MAX_FUTURE_SKEW
      Result.new(measured_at: candidate, timezone:, date_source: "filename")
    else
      Result.new(measured_at: fallback_time, timezone:, date_source: "current_time")
    end
  end

  private
    attr_reader :filename, :timezone, :current_time, :zone

    def candidates_for(format)
      basename.to_enum(:scan, format[:regex]).filter_map do
        match = Regexp.last_match
        build_time(*format[:components].call(match).map(&:to_i))
      end
    end

    def build_time(year, month, day, hour, minute, second)
      return unless (MIN_YEAR..MAX_YEAR).cover?(year)
      return unless Date.valid_date?(year, month, day)
      return unless (0..23).cover?(hour) && (0..59).cover?(minute) && (0..59).cover?(second)

      candidate = zone.local(year, month, day, hour, minute, second)
      local = candidate.in_time_zone(zone)
      return unless [ local.year, local.month, local.day, local.hour, local.min, local.sec ] ==
        [ year, month, day, hour, minute, second ]

      candidate
    rescue ArgumentError, TZInfo::PeriodNotFound
      nil
    end

    def basename
      @basename ||= File.basename(
        filename.to_s.encode("UTF-8", invalid: :replace, undef: :replace, replace: "").tr("\\", "/")
      )
    end

    def fallback_time
      current_time.in_time_zone(zone).change(sec: 0)
    end
end
