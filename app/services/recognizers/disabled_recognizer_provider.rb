module Recognizers
  class DisabledRecognizerProvider
    PROVIDER_ID = "disabled"

    def call(image:)
      BloodPressureRecognizer::Result.new(
        systolic: nil,
        diastolic: nil,
        pulse: nil,
        confidence: {},
        error_code: "recognition_disabled",
        provider: PROVIDER_ID
      )
    end
  end
end
