require "test_helper"
require "csv"

class ExportsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as @user
  end

  test "exports only confirmed readings owned by the current user" do
    custom_tag = @user.tags.create!(name: "Дом", kind: :custom)
    own = create_reading(@user, comment: "=HYPERLINK(\"https://example.test\")")
    own.tags << custom_tag
    foreign = create_reading(users(:two), comment: "foreign-private-comment", systolic: 200, diastolic: 100)

    get readings_export_path(format: :csv)

    assert_response :success
    assert_equal "no-store", response.headers["Cache-Control"]
    assert_includes response.media_type, "text/csv"
    assert_match(/attachment/, response.headers["Content-Disposition"])
    rows = CSV.parse(response.body.delete_prefix("\uFEFF"), headers: true)
    assert_equal 1, rows.size
    assert_equal own.systolic.to_s, rows.first["systolic"]
    assert_equal "Дом", rows.first["tags"]
    assert_equal "'=HYPERLINK(\"https://example.test\")", rows.first["comment"]
    assert_not_includes response.body, foreign.comment
    assert_not_includes response.body, foreign.systolic.to_s
  end

  private
    def create_reading(user, overrides = {})
      user.readings.create!({
        systolic: 120, diastolic: 80, pulse: 65, measured_at: Time.current,
        timezone: user.timezone, input_source: :manual, date_source: :manual, confirmed_at: Time.current
      }.merge(overrides))
    end
end
