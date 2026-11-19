class AddAdminToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :admin, :boolean, null: false, default: false

    # The seeded admin account (the only one so far).
    reversible { |dir| dir.up { execute "UPDATE users SET admin = TRUE WHERE username = 'admin'" } }
  end
end
