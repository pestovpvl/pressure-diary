require "test_helper"

class MeasurementSeriesTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @series = @user.measurement_series.create!(started_at: 10.minutes.ago)
  end

  test "allows only one active series per user" do
    duplicate = @user.measurement_series.new(started_at: Time.current)
    assert_not duplicate.valid?
    assert duplicate.errors[:base].any?
  end

  test "calculates rounded averages and ignores excluded reading" do
    create_reading(systolic: 120, diastolic: 80, pulse: 60)
    create_reading(systolic: 130, diastolic: 85, pulse: 70)
    excluded = create_reading(systolic: 200, diastolic: 100, pulse: 100)
    excluded.update!(excluded_from_series_average: true)

    assert_equal 125, @series.average_for(:systolic)
    assert_equal 83, @series.average_for(:diastolic)
    assert_equal 65, @series.average_for(:pulse)
    assert_equal 2, @series.included_readings_count
    assert_equal 3, @series.readings.count
  end

  test "pulse average ignores missing values" do
    create_reading(pulse: nil)
    create_reading(pulse: 70)
    assert_equal 70, @series.average_for(:pulse)
  end

  private
    def create_reading(overrides = {})
      @series.readings.create!({
        user: @user, systolic: 120, diastolic: 80, pulse: 65,
        measured_at: Time.current, timezone: "UTC", input_source: :manual,
        date_source: :manual, confirmed_at: Time.current
      }.merge(overrides))
    end
end
