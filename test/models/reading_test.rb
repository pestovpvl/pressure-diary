require "test_helper"

class ReadingTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @attributes = {
      user: @user, systolic: 120, diastolic: 80, pulse: 65,
      measured_at: Time.current, timezone: "UTC", input_source: :manual,
      date_source: :manual, confirmed_at: Time.current
    }
  end

  test "accepts a valid confirmed manual reading" do
    assert Reading.new(@attributes).valid?
  end

  test "validates technical input ranges" do
    { systolic: 301, diastolic: 29, pulse: 251 }.each do |attribute, value|
      reading = Reading.new(@attributes.merge(attribute => value))
      assert_not reading.valid?, "#{attribute} should be invalid"
      assert reading.errors[attribute].any?
    end
  end

  test "requires systolic above diastolic" do
    reading = Reading.new(@attributes.merge(systolic: 80, diastolic: 90))
    assert_not reading.valid?
    assert reading.errors[:systolic].any?
  end

  test "rejects an implausibly future measurement" do
    reading = Reading.new(@attributes.merge(measured_at: 10.minutes.from_now))
    assert_not reading.valid?
    assert reading.errors[:measured_at].any?
  end

  test "rejects a series owned by another user" do
    series = users(:two).measurement_series.create!(started_at: Time.current)
    reading = Reading.new(@attributes.merge(measurement_series: series))
    assert_not reading.valid?
    assert reading.errors[:measurement_series].any?
  end

  test "does not add a new reading to a finished series" do
    series = @user.measurement_series.create!(started_at: 10.minutes.ago, finished_at: Time.current)
    reading = Reading.new(@attributes.merge(measurement_series: series))
    assert_not reading.valid?
    assert reading.errors[:measurement_series].any?
  end
end
