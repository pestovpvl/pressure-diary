require "test_helper"

class LocalizationTest < ActionDispatch::IntegrationTest
  test "English is the default and lower priority Russian does not override it" do
    get new_session_path, headers: { "Accept-Language" => "en-US,en;q=0.9,ru;q=0.8" }
    assert_response :success
    assert_select "html[lang='en']"
    assert_select "h1", "Sign in"
    assert_no_match "Translation missing", response.body
  end

  test "an English user sees translated diary screens" do
    user = users(:two)
    sign_in_as user

    [ root_path, new_reading_path, readings_path, statistics_path, tags_path, settings_path ].each do |path|
      get path, headers: { "Accept-Language" => "ru-RU" }
      assert_response :success, path
      assert_select "html[lang='en']"
      assert_no_match "Translation missing", response.body
    end
  end

  test "system tag names follow the interface language" do
    sign_in_as users(:two)
    get tags_path
    assert_select ".tag-list li", text: "Morning"
    assert_select ".tag-list li", text: "Утро", count: 0
  end
end
