require "test_helper"

class RegistrationsControllerTest < ActionDispatch::IntegrationTest
  test "new is available without authentication" do
    get new_registration_path
    assert_response :success
    assert_select "h1", "Create an account"
    assert_select "select[name='user[timezone]']", count: 0
    assert_select "input[type='hidden'][name='user[timezone]'][value='UTC']", count: 1
  end

  test "falls back to UTC when browser timezone is not submitted" do
    post registration_path, params: {
      user: {
        email_address: "utc-user@example.com",
        password: "long-password-123",
        password_confirmation: "long-password-123"
      }
    }

    assert_redirected_to root_path
    assert_equal "UTC", User.find_by!(email_address: "utc-user@example.com").timezone
  end

  test "creates a user and signs them in" do
    assert_difference("User.count", 1) do
      post registration_path, params: {
        user: {
          email_address: "new-user@example.com",
          password: "long-password-123",
          password_confirmation: "long-password-123",
          timezone: "America/New_York"
        }
      }
    end

    assert_redirected_to root_path
    assert cookies[:session_id]
    assert_equal "America/New_York", User.find_by!(email_address: "new-user@example.com").timezone
    assert_equal "en", User.find_by!(email_address: "new-user@example.com").locale
  end

  test "detects Russian from the browser language" do
    get new_registration_path, headers: { "Accept-Language" => "ru-RU,ru;q=0.9,en;q=0.8" }
    assert_response :success
    assert_select "html[lang='ru']"
    assert_select "h1", "Создать аккаунт"

    post registration_path, headers: { "Accept-Language" => "ru-RU" }, params: {
      user: {
        email_address: "russian-user@example.com",
        password: "long-password-123",
        password_confirmation: "long-password-123",
        timezone: "Europe/Moscow"
      }
    }
    assert_equal "ru", User.find_by!(email_address: "russian-user@example.com").locale
  end

  test "manual language choice overrides the browser and is saved at registration" do
    get language_path("ru", return_to: new_registration_path), headers: { "Accept-Language" => "en-US" }
    follow_redirect!
    assert_select "html[lang='ru']"

    post registration_path, headers: { "Accept-Language" => "en-US" }, params: {
      user: {
        email_address: "manual-russian@example.com",
        password: "long-password-123",
        password_confirmation: "long-password-123",
        timezone: "Europe/Moscow"
      }
    }

    assert_equal "ru", User.find_by!(email_address: "manual-russian@example.com").locale
  end

  test "does not create an invalid user" do
    assert_no_difference("User.count") do
      post registration_path, params: {
        user: {
          email_address: "not-an-email",
          password: "short",
          password_confirmation: "different",
          timezone: "Invalid/Timezone"
        }
      }
    end

    assert_response :unprocessable_entity
  end
end
