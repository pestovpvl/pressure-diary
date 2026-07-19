require "test_helper"

class MeasurementSeriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as @user
  end

  test "creates a series and redirects to its first reading" do
    assert_difference("@user.measurement_series.count", 1) do
      post measurement_series_index_path
    end

    series = @user.measurement_series.last
    assert_redirected_to new_reading_path(measurement_series_id: series.id)
    assert series.active?
  end

  test "supports three readings and finishing the series" do
    series = @user.measurement_series.create!(started_at: 10.minutes.ago)
    [ [ 120, 80, 60 ], [ 125, 82, 64 ], [ 130, 84, 68 ] ].each do |values|
      create_reading(series, *values)
    end

    patch finish_measurement_series_path(series)
    assert_redirected_to measurement_series_path(series)
    assert series.reload.finished_at?
    assert_equal 3, series.readings.count
    assert_equal 125, series.average_for(:systolic)
    assert_equal 82, series.average_for(:diastolic)
    assert_equal 64, series.average_for(:pulse)
  end

  test "does not finish an empty series" do
    series = @user.measurement_series.create!(started_at: Time.current)
    patch finish_measurement_series_path(series)
    assert_redirected_to measurement_series_path(series)
    assert_not series.reload.finished_at?
  end

  test "does not expose another user's series" do
    foreign = users(:two).measurement_series.create!(started_at: Time.current)
    get measurement_series_path(foreign)
    assert_response :not_found
    patch finish_measurement_series_path(foreign)
    assert_response :not_found
    delete measurement_series_path(foreign)
    assert_response :not_found
  end

  test "deleting series also deletes its readings" do
    series = @user.measurement_series.create!(started_at: Time.current)
    create_reading(series, 120, 80, 60)

    assert_difference("Reading.count", -1) do
      assert_difference("MeasurementSeries.count", -1) do
        delete measurement_series_path(series)
      end
    end
    assert_redirected_to readings_path
  end

  private
    def create_reading(series, systolic, diastolic, pulse)
      series.readings.create!(
        user: @user, systolic: systolic, diastolic: diastolic, pulse: pulse,
        measured_at: Time.current, timezone: @user.timezone,
        input_source: :manual, date_source: :manual, confirmed_at: Time.current
      )
    end
end
