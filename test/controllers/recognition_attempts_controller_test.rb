require "test_helper"

class RecognitionAttemptsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @user = users(:one)
    sign_in_as @user
  end

  test "upload creates only a pending attempt with a technical filename" do
    file = build_image_file(format: :png)
    upload = Rack::Test::UploadedFile.new(file.path, "image/jpeg", original_filename: "medical-private-name.jpg")

    assert_no_difference("Reading.count") do
      assert_enqueued_with(job: NormalizeRecognitionImageJob) do
        post recognition_attempts_path, params: { recognition_attempt: { image: upload } }
      end
    end

    attempt = @user.recognition_attempts.last
    assert_redirected_to recognition_attempt_path(attempt)
    assert attempt.pending_status?
    assert attempt.original_image.attached?
    assert_match(/\A[0-9a-f]{40}\.upload\z/, attempt.original_image.filename.to_s)
    assert_not_equal "medical-private-name.jpg", attempt.original_image.filename.to_s
  ensure
    attempt&.purge_images
    file&.close!
  end

  test "upload resolves date from original filename without storing that filename" do
    travel_to Time.utc(2026, 7, 20, 12) do
      file = build_image_file(format: :png)
      upload = Rack::Test::UploadedFile.new(file.path, "image/png", original_filename: "IMG_20260718_081023.png")

      post recognition_attempts_path, params: { recognition_attempt: { image: upload } }

      attempt = @user.recognition_attempts.last
      expected = Time.find_zone!(@user.timezone).local(2026, 7, 18, 8, 10, 23)
      assert_equal expected, attempt.suggested_measured_at
      assert attempt.filename_suggested_date_source?
      assert_not_equal "IMG_20260718_081023.png", attempt.original_image.filename.to_s
    ensure
      attempt&.purge_images
      file&.close!
    end
  end

  test "rejects an upload larger than 10 MB before attachment" do
    file = Tempfile.new("large-upload")
    file.truncate(RecognitionImageNormalizer::MAX_BYTES + 1)
    upload = Rack::Test::UploadedFile.new(file.path, "image/jpeg")

    assert_no_difference([ "RecognitionAttempt.count", "ActiveStorage::Blob.count" ]) do
      post recognition_attempts_path, params: { recognition_attempt: { image: upload } }
    end

    assert_response :unprocessable_entity
  ensure
    file&.close!
  end

  test "disabled recognition does not create an attempt or upload a photo" do
    file = build_image_file(format: :png)
    upload = Rack::Test::UploadedFile.new(file.path, "image/png", original_filename: "private-photo.png")

    with_recognition_disabled do
      assert_no_difference([ "RecognitionAttempt.count", "ActiveStorage::Blob.count" ]) do
        post recognition_attempts_path, params: { recognition_attempt: { image: upload } }
      end
    end

    assert_response :service_unavailable
    assert_select "[role='alert'][aria-live='assertive']", text: /#{Regexp.escape(translated("recognition.disabled_heading"))}/
    assert_select "a.button--primary[href='#{new_reading_path}']", text: translated("dashboard.manual_entry")
    assert_select "a.button--ghost[href='#{root_path}']", text: translated("common.cancel")
    assert_select "input[type='file']", count: 0
  ensure
    file&.close!
  end

  test "disabled recognition screen offers manual entry as the primary action" do
    with_recognition_disabled do
      assert_no_difference("RecognitionAttempt.count") { get new_recognition_attempt_path }
    end

    assert_response :success
    assert_select "[role='alert']", text: /#{Regexp.escape(translated("recognition.disabled_message"))}/
    assert_select "a.button--primary[href='#{new_reading_path}']", text: translated("dashboard.manual_entry")
    assert_select "a.button--ghost", text: translated("common.cancel")
  end

  test "review does not create reading before explicit confirmation" do
    attempt = review_attempt
    assert_no_difference("Reading.count") do
      get recognition_attempt_path(attempt)
    end
    assert_response :success
    assert_select "form[action='#{confirm_recognition_attempt_path(attempt)}']"
  end

  test "confirmation creates photo reading and destroys attempt" do
    attempt = review_attempt

    assert_difference("@user.readings.count", 1) do
      assert_difference("RecognitionAttempt.count", -1) do
        post confirm_recognition_attempt_path(attempt), params: { reading: confirmation_params }
      end
    end

    reading = @user.readings.last
    assert_redirected_to root_path
    assert reading.photo_input_source?
    assert reading.current_time_date_source?
    assert_equal [ 122, 81, 66 ], [ reading.systolic, reading.diastolic, reading.pulse ]
    assert_not reading.respond_to?(:image)
    assert_equal 0, ActiveStorage::Attachment.where(record_type: "Reading", record_id: reading.id).count
  end

  test "edited proposed time is marked manual" do
    attempt = review_attempt
    params = confirmation_params.merge(measured_at: 1.hour.ago.strftime("%Y-%m-%dT%H:%M"))
    post confirm_recognition_attempt_path(attempt), params: { reading: params }
    assert @user.readings.last.manual_date_source?
  end

  test "unchanged filename time remains marked as filename" do
    measured_at = 1.day.ago.change(sec: 23)
    attempt = review_attempt
    attempt.update!(suggested_measured_at: measured_at, suggested_date_source: :filename)

    post confirm_recognition_attempt_path(attempt), params: {
      reading: confirmation_params.merge(measured_at: measured_at.strftime("%Y-%m-%dT%H:%M"))
    }

    assert @user.readings.last.filename_date_source?
  end

  test "changing filename time by one visible minute is marked manual" do
    measured_at = 1.day.ago.change(sec: 59)
    attempt = review_attempt
    attempt.update!(suggested_measured_at: measured_at, suggested_date_source: :filename)

    post confirm_recognition_attempt_path(attempt), params: {
      reading: confirmation_params.merge(measured_at: (measured_at + 1.minute).strftime("%Y-%m-%dT%H:%M"))
    }

    assert @user.readings.last.manual_date_source?
  end

  test "invalid confirmation preserves attempt and creates no reading" do
    attempt = review_attempt

    assert_no_difference([ "Reading.count", "RecognitionAttempt.count" ]) do
      post confirm_recognition_attempt_path(attempt), params: {
        reading: confirmation_params.merge(systolic: 70, diastolic: 90)
      }
    end
    assert_response :unprocessable_entity
  end

  test "recognition failure creates no reading and prioritizes manual entry" do
    attempt = create_attempt(overrides: {
      status: :failed, error_code: "provider_unavailable",
      systolic: nil, diastolic: nil, pulse: nil, provider: "openai:test-model"
    })

    assert_no_difference("Reading.count") { get recognition_attempt_path(attempt) }

    assert_response :success
    assert_select "[role='alert'][aria-live='assertive']", text: /#{Regexp.escape(translated("recognition.failed_message"))}/
    assert_select "a.button--primary[href='#{new_reading_path}']", text: translated("dashboard.manual_entry")
    assert_select "a.button--secondary[href='#{new_recognition_attempt_path}']", text: translated("recognition.try_again")
    assert_select "form.button_to button.button--ghost", text: translated("common.cancel")
    assert_no_match(/API|key|exception|response/i, response.body)
  end

  test "cancel purges attached files and destroys attempt" do
    attempt = create_attempt
    file = build_image_file
    attach_original(attempt, file)
    blob_id = attempt.original_image.blob.id

    delete recognition_attempt_path(attempt)

    assert_redirected_to root_path
    assert_not RecognitionAttempt.exists?(attempt.id)
    assert_not ActiveStorage::Blob.exists?(blob_id)
  ensure
    file&.close!
  end

  test "another user's attempt is not visible or confirmable" do
    foreign = review_attempt(user: users(:two))
    get recognition_attempt_path(foreign)
    assert_response :not_found
    post confirm_recognition_attempt_path(foreign), params: { reading: confirmation_params }
    assert_response :not_found
    delete recognition_attempt_path(foreign)
    assert_response :not_found
    assert RecognitionAttempt.exists?(foreign.id)
  end

  private
    def translated(key)
      I18n.t(key, locale: @user.locale)
    end

    def with_recognition_disabled
      factory = Recognizers::ProviderFactory
      original_method = factory.method(:available?)
      factory.define_singleton_method(:available?) { false }
      yield
    ensure
      factory.define_singleton_method(:available?, original_method)
    end

    def review_attempt(user: @user)
      create_attempt(user: user, overrides: {
        status: :review, systolic: 120, diastolic: 80, pulse: 65,
        confidence: { "systolic" => 0.99 }, provider: "fake-v1"
      })
    end

    def confirmation_params
      {
        systolic: 122, diastolic: 81, pulse: 66,
        measured_at: Time.current.change(sec: 0).strftime("%Y-%m-%dT%H:%M"),
        comment: "Checked by user", tag_ids: []
      }
    end
end
