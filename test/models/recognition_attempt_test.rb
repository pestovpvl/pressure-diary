require "test_helper"

class RecognitionAttemptTest < ActiveSupport::TestCase
  test "rejects a series owned by another user" do
    series = users(:two).measurement_series.create!(started_at: Time.current)
    attempt = create_attempt
    attempt.measurement_series = series
    assert_not attempt.valid?
    assert attempt.errors[:measurement_series].any?
  end

  test "deleting user removes attempt and temporary blob" do
    user = User.create!(
      email_address: "temporary-owner@example.com",
      password: "long-password-123",
      password_confirmation: "long-password-123",
      timezone: "UTC"
    )
    attempt = create_attempt(user: user)
    file = build_image_file
    attach_original(attempt, file)
    blob_id = attempt.original_image.blob.id

    user.destroy!

    assert_not RecognitionAttempt.exists?(attempt.id)
    assert_not ActiveStorage::Blob.exists?(blob_id)
  ensure
    file&.close!
  end
end
