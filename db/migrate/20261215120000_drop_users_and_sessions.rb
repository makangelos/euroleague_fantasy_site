# The published site is static, so there is nothing to sign in to.
class DropUsersAndSessions < ActiveRecord::Migration[8.1]
  def change
    drop_table :sessions do |t|
      t.references :user, null: false, foreign_key: true
      t.string :ip_address
      t.string :user_agent
      t.timestamps
    end

    drop_table :users do |t|
      t.string :username, null: false
      t.string :password_digest, null: false
      t.boolean :admin, null: false, default: false
      t.timestamps
      t.index :username, unique: true
    end
  end
end
