require "test_helper"

class StatisticsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as @user
  end

  test "shows seven local days by default and only the current user's readings" do
    travel_to Time.find_zone!(@user.timezone).local(2026, 7, 19, 12) do
      create_reading(@user, systolic: 121, measured_at: 1.day.ago)
      create_reading(users(:two), systolic: 299, diastolic: 190, measured_at: 1.day.ago)

      get statistics_path

      assert_response :success
      assert_select "a[aria-current='page']", text: /7/
      assert_select "table.statistics-table tbody tr", count: 7
      assert_select "td", text: "121"
      assert_select "td", text: "299", count: 0
      assert_select "svg[role='img']"
      assert_select "text.chart-axis-label", minimum: 3
      assert_select "line.chart-grid-line", minimum: 3
    end
  end

  test "supports thirty days and explicitly shows dates without data" do
    get statistics_path(period: 30)

    assert_response :success
    assert_select "table.statistics-table tbody tr", count: 30
    assert_select "tr.statistics-table__missing", count: 30
    assert_select "td", text: I18n.t("statistics.no_data", locale: @user.locale)
  end

  private
    def create_reading(user, overrides = {})
      user.readings.create!({
        systolic: 120, diastolic: 80, pulse: 65, measured_at: Time.current,
        timezone: user.timezone, input_source: :manual, date_source: :manual, confirmed_at: Time.current
      }.merge(overrides))
    end
end
