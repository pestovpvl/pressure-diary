require "test_helper"

class LanguagesControllerTest < ActionDispatch::IntegrationTest
  test "switches guest language and remembers it" do
    get language_path("ru", return_to: new_registration_path), headers: { "Accept-Language" => "en-US" }
    assert_redirected_to new_registration_path

    follow_redirect!
    assert_select "html[lang='ru']"
    assert_select "h1", "Создать аккаунт"
    assert_select ".language-switch__link[aria-current='page']", "Русский"
  end

  test "switches language from the registration select route" do
    get language_preference_path(locale: "ru", return_to: new_registration_path),
      headers: { "Accept-Language" => "en-US" }
    assert_redirected_to new_registration_path

    follow_redirect!
    assert_select "select[data-auto-submit][name='locale'] option[selected][value='ru']", "Русский"
    assert_select "html[lang='ru']"
  end

  test "does not redirect to an external host" do
    get language_path("ru", return_to: "//example.com")
    assert_redirected_to new_session_path
  end
end
