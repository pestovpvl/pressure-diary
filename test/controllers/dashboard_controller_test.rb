require "test_helper"

class DashboardControllerTest < ActionDispatch::IntegrationTest
  test "redirects guests to sign in" do
    get root_path
    assert_redirected_to new_session_path
  end

  test "shows today to an authenticated user" do
    sign_in_as users(:one)
    get root_path
    assert_response :success
    assert_select "h1", "Сегодня"
  end

  test "removes a stale empty active series instead of showing continue" do
    user = users(:one)
    series = user.measurement_series.create!(started_at: 5.minutes.ago)
    sign_in_as user

    assert_difference("MeasurementSeries.count", -1) { get root_path }

    assert_response :success
    assert_not MeasurementSeries.exists?(series.id)
    assert_select "a[href='#{measurement_series_path(series)}']", count: 0
    assert_select "form[action='#{measurement_series_index_path}']"
  end

  test "stores detected language for a user without a preference" do
    user = users(:one)
    user.update_column(:locale, nil)
    sign_in_as user

    get root_path, headers: { "Accept-Language" => "ru-RU" }
    assert_response :success
    assert_equal "ru", user.reload.locale
    assert_select "html[lang='ru']"
  end
end
