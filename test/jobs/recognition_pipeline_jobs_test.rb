require "test_helper"

class RecognitionPipelineJobsTest < ActiveJob::TestCase
  test "pending normalizes to processing then review and purges both files" do
    attempt = create_attempt
    file = build_image_file(format: :png)
    attach_original(attempt, file)

    assert_enqueued_with(job: RecognizeBloodPressureJob) do
      NormalizeRecognitionImageJob.perform_now(attempt)
    end

    assert attempt.reload.processing_status?
    assert_not attempt.original_image.attached?
    assert attempt.normalized_image.attached?
    assert_no_difference("Reading.count") do
      RecognizeBloodPressureJob.perform_now(attempt)
    end

    assert attempt.reload.review_status?
    assert_equal [ 120, 80, 65 ], [ attempt.systolic, attempt.diastolic, attempt.pulse ]
    assert_not attempt.normalized_image.attached?
    assert_equal 0, ActiveStorage::Attachment.where(record: attempt).count
  ensure
    file&.close!
  end

  test "normalization failure marks failed and purges every file" do
    attempt = create_attempt
    file = Tempfile.new([ "invalid", ".jpg" ])
    file.write("invalid")
    file.rewind
    attach_original(attempt, file)

    NormalizeRecognitionImageJob.perform_now(attempt)

    assert attempt.reload.failed_status?
    assert_equal "invalid_image", attempt.error_code
    assert_not attempt.original_image.attached?
    assert_not attempt.normalized_image.attached?
  ensure
    file&.close!
  end

  test "duplicate recognition job does not call provider or purge the active job image" do
    attempt = create_attempt(overrides: { status: :recognizing })
    file = build_image_file
    attach_original(attempt, file)
    RecognitionImageNormalizer.call(attempt: attempt)

    RecognizeBloodPressureJob.perform_now(attempt)

    assert attempt.reload.recognizing_status?
    assert attempt.normalized_image.attached?
  ensure
    attempt&.purge_images
    file&.close!
  end

  test "unexpected recognition error is sanitized and purges every file" do
    attempt = create_attempt(overrides: { status: :processing })
    file = build_image_file
    attach_original(attempt, file)
    RecognitionImageNormalizer.call(attempt: attempt)

    job = RecognizeBloodPressureJob.new
    job.define_singleton_method(:recognize) { |_| raise "response body must not be stored" }
    job.perform(attempt)

    assert attempt.reload.failed_status?
    assert_equal "recognition_failed", attempt.error_code
    assert_not attempt.original_image.attached?
    assert_not attempt.normalized_image.attached?
  ensure
    attempt&.purge_images
    file&.close!
  end

  test "provider failure does not create a reading or fall back to fake values" do
    attempt = create_attempt(overrides: { status: :processing })
    file = build_image_file
    attach_original(attempt, file)
    RecognitionImageNormalizer.call(attempt: attempt)
    failed_result = BloodPressureRecognizer::Result.new(
      systolic: nil, diastolic: nil, pulse: nil, confidence: {},
      error_code: "provider_unavailable", provider: "openai:test-model"
    )
    job = RecognizeBloodPressureJob.new
    job.define_singleton_method(:recognize) { |_| failed_result }

    assert_no_difference("Reading.count") { job.perform(attempt) }

    attempt.reload
    assert attempt.failed_status?
    assert_equal "provider_unavailable", attempt.error_code
    assert_equal "openai:test-model", attempt.provider
    assert_nil attempt.systolic
    assert_nil attempt.diastolic
    assert_nil attempt.pulse
    assert_not attempt.original_image.attached?
    assert_not attempt.normalized_image.attached?
  ensure
    attempt&.purge_images
    file&.close!
  end

  test "expired recognition purges every file without calling provider" do
    attempt = create_attempt(overrides: { status: :processing, expires_at: 1.minute.ago })
    file = build_image_file
    attach_original(attempt, file)
    RecognitionImageNormalizer.call(attempt: attempt)

    RecognizeBloodPressureJob.perform_now(attempt)

    assert attempt.reload.expired_status?
    assert_equal "expired", attempt.error_code
    assert_not attempt.normalized_image.attached?
  ensure
    attempt&.purge_images
    file&.close!
  end

  test "expired attempt is purged and destroyed by cleanup" do
    attempt = create_attempt(overrides: { expires_at: 1.minute.ago })
    file = build_image_file
    attach_original(attempt, file)
    blob_id = attempt.original_image.blob.id

    PurgeExpiredRecognitionAttemptsJob.perform_now

    assert_not RecognitionAttempt.exists?(attempt.id)
    assert_not ActiveStorage::Blob.exists?(blob_id)
  ensure
    file&.close!
  end

  test "cleanup purges old unattached blobs" do
    file = build_image_file
    blob = ActiveStorage::Blob.create_and_upload!(
      io: file,
      filename: "#{SecureRandom.hex(20)}.upload",
      content_type: "application/octet-stream",
      identify: false
    )
    blob.update_column(:created_at, 2.hours.ago)

    PurgeExpiredRecognitionAttemptsJob.perform_now

    assert_not ActiveStorage::Blob.exists?(blob.id)
  ensure
    file&.close!
  end
end
