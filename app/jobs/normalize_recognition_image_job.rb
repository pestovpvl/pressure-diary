class NormalizeRecognitionImageJob < ApplicationJob
  queue_as :recognition

  def perform(attempt)
    return unless attempt.pending_status?
    expire!(attempt) and return if attempt.expires_at <= Time.current

    attempt.update!(status: :normalizing)
    RecognitionImageNormalizer.call(attempt: attempt)
    attempt.update!(status: :processing)
    RecognizeBloodPressureJob.perform_later(attempt)
  rescue RecognitionImageNormalizer::Error => error
    fail_attempt(attempt, error.code)
  end

  private
    def expire!(attempt)
      attempt.purge_images
      attempt.update!(status: :expired, error_code: "expired")
    end

    def fail_attempt(attempt, code)
      attempt.purge_images
      attempt.update!(status: :failed, error_code: code.to_s)
    end
end
