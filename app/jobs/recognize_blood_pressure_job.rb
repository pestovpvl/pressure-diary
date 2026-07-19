class RecognizeBloodPressureJob < ApplicationJob
  queue_as :recognition

  def perform(attempt)
    return unless claim(attempt)

    result = recognize(attempt.normalized_image)
    attempt.update!(
      status: result.error_code ? :failed : :review,
      systolic: result.systolic,
      diastolic: result.diastolic,
      pulse: result.pulse,
      confidence: result.confidence,
      provider: result.provider,
      error_code: result.error_code
    )
  rescue StandardError => error
    Rails.logger.error("Recognition failed safely (#{error.class.name})")
    attempt.update!(status: :failed, error_code: "recognition_failed") if attempt&.persisted?
  ensure
    attempt&.purge_images if defined?(@claimed) && @claimed
  end

  private
    def recognize(image)
      BloodPressureRecognizer.call(image: image)
    end

    def claim(attempt)
      @claimed = false

      attempt.with_lock do
        return false unless attempt.processing_status?

        if attempt.expires_at <= Time.current
          expire!(attempt)
          return false
        end

        attempt.update!(status: :recognizing)
        @claimed = true
      end

      true
    end

    def expire!(attempt)
      attempt.purge_images
      attempt.update!(status: :expired, error_code: "expired")
    end
end
