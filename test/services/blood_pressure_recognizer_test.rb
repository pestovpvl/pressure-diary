require "test_helper"

class BloodPressureRecognizerTest < ActiveSupport::TestCase
  test "fake provider receives normalized JPEG and returns structured result" do
    attempt = create_attempt
    file = build_image_file(format: :png)
    attach_original(attempt, file)
    RecognitionImageNormalizer.call(attempt: attempt)

    result = BloodPressureRecognizer.call(image: attempt.normalized_image)

    assert_equal 120, result.systolic
    assert_equal 80, result.diastolic
    assert_equal 65, result.pulse
    assert_equal "fake-v1", result.provider
    assert_equal 0.99, result.confidence["systolic"]
    assert_nil result.error_code
  ensure
    attempt&.purge_images
    file&.close!
  end

  test "disabled provider returns no suggested values" do
    result = Recognizers::DisabledRecognizerProvider.new.call(image: nil)

    assert_equal "recognition_disabled", result.error_code
    assert_equal "disabled", result.provider
    assert_nil result.systolic
    assert_nil result.diastolic
    assert_nil result.pulse
    assert_empty result.confidence
  end
end
