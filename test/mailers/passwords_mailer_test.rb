require "test_helper"

class PasswordsMailerTest < ActionMailer::TestCase
  test "renders reset email in the user's saved language" do
    russian_mail = PasswordsMailer.reset(users(:one))
    assert_equal "Восстановление пароля Pressure Diary", russian_mail.subject
    assert_match "Создать новый пароль", russian_mail.text_part.body.to_s

    english_mail = PasswordsMailer.reset(users(:two))
    assert_equal "Reset your Pressure Diary password", english_mail.subject
    assert_match "Create a new password", english_mail.text_part.body.to_s
  end
end
