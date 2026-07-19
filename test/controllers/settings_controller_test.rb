require "test_helper"

class SettingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as @user
  end

  test "shows settings" do
    get settings_path
    assert_response :success
    assert_select "h1", "Настройки"
    assert_select "select[data-auto-submit][name='user[locale]']"
  end

  test "updates timezone" do
    patch settings_path, params: { user: { timezone: "America/New_York" } }
    assert_redirected_to settings_path
    assert_equal "America/New_York", @user.reload.timezone
  end

  test "updates interface language" do
    patch settings_path, params: { user: { timezone: "UTC", locale: "en" } }
    assert_redirected_to settings_path
    assert_equal "en", @user.reload.locale

    follow_redirect!
    assert_select "html[lang='en']"
    assert_select "h1", "Settings"
  end

  test "saved language overrides browser language" do
    get settings_path, headers: { "Accept-Language" => "en-US" }
    assert_response :success
    assert_select "html[lang='ru']"
    assert_select "h1", "Настройки"
  end

  test "rejects an invalid timezone" do
    patch settings_path, params: { user: { timezone: "Invalid/Timezone" } }
    assert_response :unprocessable_entity
    assert_equal "UTC", @user.reload.timezone
  end

  test "does not delete account with an incorrect password" do
    assert_no_difference("User.count") do
      delete settings_path, params: { current_password: "incorrect" }
    end
    assert_redirected_to settings_path
  end

  test "deletes account with the current password" do
    assert_difference("User.count", -1) do
      delete settings_path, params: { current_password: "password" }
    end
    assert_redirected_to new_session_path
    assert_empty cookies[:session_id]
  end

  test "deleting account removes diary data and temporary recognition files" do
    series = @user.measurement_series.create!(started_at: 5.minutes.ago)
    reading = @user.readings.create!(
      measurement_series: series, systolic: 120, diastolic: 80, pulse: 65,
      measured_at: Time.current, timezone: @user.timezone,
      input_source: :manual, date_source: :manual, confirmed_at: Time.current
    )
    tag = @user.tags.create!(name: "Личный", kind: :custom)
    reading.tags << tag
    attempt = create_attempt(user: @user, overrides: { measurement_series: series })
    file = build_image_file
    attach_original(attempt, file)
    blob_id = attempt.original_image.blob.id

    delete settings_path, params: { current_password: "password" }

    assert_redirected_to new_session_path
    assert_not User.exists?(@user.id)
    assert_not Reading.exists?(reading.id)
    assert_not MeasurementSeries.exists?(series.id)
    assert_not Tag.exists?(tag.id)
    assert_not RecognitionAttempt.exists?(attempt.id)
    assert_not ActiveStorage::Blob.exists?(blob_id)
  ensure
    file&.close!
  end
end
