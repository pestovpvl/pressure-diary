module Recognizers
  class FakeRecognizerProvider
    PROVIDER_ID = "fake-v1"

    def call(image:)
      image.open do |file|
        decoded = Vips::Image.new_from_file(file.path, access: :sequential, fail_on: :warning)
        raise Vips::Error, "normalized image must be JPEG" unless decoded.get("vips-loader").to_s.start_with?("jpegload")
      end

      BloodPressureRecognizer::Result.new(
        systolic: 120,
        diastolic: 80,
        pulse: 65,
        confidence: { "systolic" => 0.99, "diastolic" => 0.99, "pulse" => 0.99 },
        error_code: nil,
        provider: PROVIDER_ID
      )
    end
  end
end
