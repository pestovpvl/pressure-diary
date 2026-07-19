class PurgeExpiredRecognitionAttemptsJob < ApplicationJob
  queue_as :maintenance

  def perform
    RecognitionAttempt.expired_before(Time.current).find_each do |attempt|
      attempt.purge_images
      attempt.destroy!
    end

    ActiveStorage::Blob.unattached.where(created_at: ...1.hour.ago).find_each(&:purge)
  end
end
