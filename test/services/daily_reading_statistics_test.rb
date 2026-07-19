require "test_helper"

class DailyReadingStatisticsTest < ActiveSupport::TestCase
  ReadingValue = Data.define(:measured_at, :systolic, :diastolic, :pulse)

  test "calculates daily averages and preserves missing days in the user's timezone" do
    readings = [
      ReadingValue.new(measured_at: Time.utc(2026, 7, 2, 2), systolic: 120, diastolic: 80, pulse: 60),
      ReadingValue.new(measured_at: Time.utc(2026, 7, 2, 3), systolic: 130, diastolic: 90, pulse: nil),
      ReadingValue.new(measured_at: Time.utc(2026, 7, 4, 1), systolic: 140, diastolic: 88, pulse: 70)
    ]

    result = DailyReadingStatistics.call(
      readings:, start_date: Date.new(2026, 7, 1), end_date: Date.new(2026, 7, 3),
      timezone: "America/New_York"
    )

    assert_equal 3, result.readings_count
    assert_equal [ Date.new(2026, 7, 1), Date.new(2026, 7, 2), Date.new(2026, 7, 3) ], result.days.map(&:date)
    assert_equal [ 125, 85, 60, 2 ], result.days.first.then { |day| [ day.systolic, day.diastolic, day.pulse, day.readings_count ] }
    assert_equal [ nil, nil, nil, 0 ], result.days.second.then { |day| [ day.systolic, day.diastolic, day.pulse, day.readings_count ] }
    assert_equal [ 140, 88, 70, 1 ], result.days.third.then { |day| [ day.systolic, day.diastolic, day.pulse, day.readings_count ] }
  end
end
