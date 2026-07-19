class CreateRecognitionAttempts < ActiveRecord::Migration[8.1]
  def change
    create_table :recognition_attempts do |t|
      t.references :user, null: false, foreign_key: true
      t.references :measurement_series, foreign_key: true
      t.string :status, null: false, default: "pending"
      t.integer :systolic
      t.integer :diastolic
      t.integer :pulse
      t.jsonb :confidence, null: false, default: {}
      t.string :provider
      t.string :error_code
      t.datetime :suggested_measured_at, null: false
      t.string :suggested_timezone, null: false
      t.string :suggested_date_source, null: false, default: "current_time"
      t.datetime :expires_at, null: false
      t.timestamps
    end

    add_index :recognition_attempts, %i[user_id created_at]
    add_index :recognition_attempts, :expires_at
    add_check_constraint :recognition_attempts,
      "status IN ('pending', 'normalizing', 'processing', 'review', 'failed', 'expired')",
      name: "recognition_attempts_status"
    add_check_constraint :recognition_attempts,
      "suggested_date_source IN ('filename', 'current_time', 'manual')",
      name: "recognition_attempts_date_source"
  end
end
