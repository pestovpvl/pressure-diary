class CreateManualDiary < ActiveRecord::Migration[8.1]
  SYSTEM_TAGS = {
    morning: "Утро", daytime: "День", evening: "Вечер", night: "Ночь",
    before_meal: "До еды", after_meal: "После еды",
    before_medication: "До лекарства", after_medication: "После лекарства",
    after_exercise: "После тренировки", after_coffee: "После кофе",
    resting: "В покое", stress: "Стресс", unwell: "Плохое самочувствие"
  }.freeze

  def change
    create_table :measurement_series do |t|
      t.references :user, null: false, foreign_key: true
      t.datetime :started_at, null: false
      t.datetime :finished_at
      t.timestamps
    end
    add_index :measurement_series, :user_id, unique: true,
      where: "finished_at IS NULL", name: "index_one_active_series_per_user"
    add_check_constraint :measurement_series, "finished_at IS NULL OR finished_at >= started_at",
      name: "measurement_series_valid_period"

    create_table :readings do |t|
      t.references :user, null: false, foreign_key: true
      t.references :measurement_series, foreign_key: true
      t.integer :systolic, null: false
      t.integer :diastolic, null: false
      t.integer :pulse
      t.datetime :measured_at, null: false
      t.string :timezone, null: false
      t.string :input_source, null: false, default: "manual"
      t.string :date_source, null: false, default: "manual"
      t.text :comment
      t.boolean :excluded_from_series_average, null: false, default: false
      t.datetime :confirmed_at, null: false
      t.timestamps
    end
    add_index :readings, %i[user_id measured_at]
    add_index :readings, %i[measurement_series_id measured_at]
    add_check_constraint :readings, "systolic BETWEEN 40 AND 300", name: "readings_systolic_range"
    add_check_constraint :readings, "diastolic BETWEEN 30 AND 200", name: "readings_diastolic_range"
    add_check_constraint :readings, "pulse IS NULL OR pulse BETWEEN 25 AND 250", name: "readings_pulse_range"
    add_check_constraint :readings, "systolic > diastolic", name: "readings_systolic_above_diastolic"
    add_check_constraint :readings, "input_source IN ('manual', 'photo')", name: "readings_input_source"
    add_check_constraint :readings, "date_source IN ('filename', 'current_time', 'manual')", name: "readings_date_source"

    create_table :tags do |t|
      t.references :user, foreign_key: true
      t.string :code
      t.string :name, null: false
      t.string :normalized_name, null: false
      t.string :kind, null: false
      t.timestamps
    end
    add_index :tags, :code, unique: true, where: "kind = 'system'", name: "index_system_tags_on_code"
    add_index :tags, %i[user_id normalized_name], unique: true,
      where: "kind = 'custom'", name: "index_custom_tags_on_owner_and_name"
    add_check_constraint :tags,
      "(kind = 'system' AND user_id IS NULL AND code IS NOT NULL) OR " \
      "(kind = 'custom' AND user_id IS NOT NULL AND code IS NULL)",
      name: "tags_kind_and_owner"

    create_table :reading_tags do |t|
      t.references :reading, null: false, foreign_key: { on_delete: :cascade }
      t.references :tag, null: false, foreign_key: { on_delete: :cascade }
      t.timestamps
    end
    add_index :reading_tags, %i[reading_id tag_id], unique: true

    reversible do |direction|
      direction.up do
        now = connection.quote(Time.current)
        values = SYSTEM_TAGS.map do |code, name|
          "(#{connection.quote(code.to_s)}, #{connection.quote(name)}, " \
            "#{connection.quote(name.downcase)}, 'system', #{now}, #{now})"
        end.join(", ")
        execute <<~SQL
          INSERT INTO tags (code, name, normalized_name, kind, created_at, updated_at)
          VALUES #{values}
        SQL
      end
    end
  end
end
