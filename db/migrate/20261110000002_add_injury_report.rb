class AddInjuryReport < ActiveRecord::Migration[8.1]
  def change
    # Latest BasketNews injury report entry for the player (nil = not in the report).
    add_column :players, :injury_status, :string   # Out, Doubtful, Uncertain, Ready, Expected, ...
    add_column :players, :injury_round, :string    # e.g. "Round 11", "Round 11-14", "Out for season"
    add_column :players, :injury_note, :text

    # When an external source was last published / fetched (e.g. the injury report).
    create_table :source_updates do |t|
      t.string :source, null: false
      t.datetime :published_at
      t.datetime :fetched_at, null: false
      t.timestamps
    end
    add_index :source_updates, :source, unique: true
  end
end
