require "test_helper"

class ReadingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as @user
  end

  test "creates a confirmed manual reading" do
    system_tag = Tag.system_tags.first

    assert_difference("@user.readings.count", 1) do
      post readings_path, params: { reading: valid_params.merge(tag_ids: [ system_tag.id ]) }
    end

    reading = @user.readings.last
    assert_redirected_to root_path
    assert reading.manual_input_source?
    assert reading.manual_date_source?
    assert reading.confirmed_at
    assert_equal @user.timezone, reading.timezone
    assert_includes reading.tags, system_tag
  end

  test "renders validation errors without creating a reading" do
    assert_no_difference("Reading.count") do
      post readings_path, params: { reading: valid_params.merge(systolic: 70, diastolic: 90) }
    end
    assert_response :unprocessable_entity
  end

  test "updates and deletes own reading" do
    reading = create_reading(@user)
    patch reading_path(reading), params: { reading: valid_params.merge(systolic: 125) }
    assert_redirected_to root_path
    assert_equal 125, reading.reload.systolic

    assert_difference("Reading.count", -1) do
      delete reading_path(reading)
    end
    assert_redirected_to readings_path
  end

  test "deleting the last reading removes its empty active series" do
    series = @user.measurement_series.create!(started_at: 5.minutes.ago)
    reading = create_reading(@user, measurement_series: series)

    assert_difference("Reading.count", -1) do
      assert_difference("MeasurementSeries.count", -1) do
        delete reading_path(reading), headers: { "HTTP_REFERER" => measurement_series_url(series) }
      end
    end

    assert_redirected_to root_path
    get root_path
    assert_response :success
    assert_select "a[href='#{measurement_series_path(series)}']", count: 0
    assert_select "form[action='#{measurement_series_index_path}']"
  end

  test "deleting one reading keeps a non-empty active series" do
    series = @user.measurement_series.create!(started_at: 5.minutes.ago)
    reading = create_reading(@user, measurement_series: series)
    remaining_reading = create_reading(@user, measurement_series: series, measured_at: 1.minute.ago)

    assert_no_difference("MeasurementSeries.count") do
      delete reading_path(reading), headers: { "HTTP_REFERER" => measurement_series_url(series) }
    end

    assert_redirected_to measurement_series_url(series)
    assert MeasurementSeries.exists?(series.id)
    assert Reading.exists?(remaining_reading.id)
  end

  test "does not expose another user's reading" do
    foreign_reading = create_reading(users(:two))

    get edit_reading_path(foreign_reading)
    assert_response :not_found

    patch reading_path(foreign_reading), params: { reading: valid_params }
    assert_response :not_found

    delete reading_path(foreign_reading)
    assert_response :not_found
    assert Reading.exists?(foreign_reading.id)
  end

  test "does not accept another user's custom tag" do
    foreign_tag = users(:two).tags.create!(name: "Чужой", kind: :custom)

    assert_no_difference("Reading.count") do
      post readings_path, params: { reading: valid_params.merge(tag_ids: [ foreign_tag.id ]) }
    end
    assert_response :unprocessable_entity
  end

  test "history contains only current user's readings" do
    own = create_reading(@user, comment: "Моя запись")
    foreign = create_reading(users(:two), comment: "Чужая запись")

    get readings_path
    assert_response :success
    assert_select "article.reading-card", count: 1
    assert_select "a[href='#{edit_reading_path(own)}']"
    assert_select "a[href='#{edit_reading_path(foreign)}']", count: 0
    assert_no_match "Чужая запись", response.body
  end

  private
    def valid_params
      { systolic: 120, diastolic: 80, pulse: 65,
        measured_at: Time.current.change(sec: 0).strftime("%Y-%m-%dT%H:%M"), comment: "После отдыха" }
    end

    def create_reading(user, overrides = {})
      user.readings.create!({
        systolic: 120, diastolic: 80, pulse: 65, measured_at: Time.current,
        timezone: user.timezone, input_source: :manual, date_source: :manual, confirmed_at: Time.current
      }.merge(overrides))
    end
end
