class AddLocaleToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :locale, :string
    add_check_constraint :users, "locale IS NULL OR locale IN ('en', 'ru')", name: "users_supported_locale"
  end
end
