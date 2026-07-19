class AddRecognizingStatusToRecognitionAttempts < ActiveRecord::Migration[8.1]
  def up
    remove_check_constraint :recognition_attempts, name: "recognition_attempts_status"
    add_check_constraint :recognition_attempts,
      "status IN ('pending', 'normalizing', 'processing', 'recognizing', 'review', 'failed', 'expired')",
      name: "recognition_attempts_status"
  end

  def down
    execute "UPDATE recognition_attempts SET status = 'processing' WHERE status = 'recognizing'"
    remove_check_constraint :recognition_attempts, name: "recognition_attempts_status"
    add_check_constraint :recognition_attempts,
      "status IN ('pending', 'normalizing', 'processing', 'review', 'failed', 'expired')",
      name: "recognition_attempts_status"
  end
end
