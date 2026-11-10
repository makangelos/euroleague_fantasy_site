class CreateSchema < ActiveRecord::Migration[8.1]
  def change
    create_table :teams do |t|
      t.string :code, null: false                # EuroLeague club code, e.g. "RED"
      t.string :tv_code                          # == fantasy abbreviation, e.g. "CZV"
      t.string :name, null: false
      t.timestamps
    end
    add_index :teams, :code, unique: true

    create_table :games do |t|
      t.string :season_code, null: false
      t.integer :game_code, null: false
      t.integer :round, null: false
      t.references :home_team, null: false, foreign_key: { to_table: :teams }
      t.references :away_team, null: false, foreign_key: { to_table: :teams }
      t.datetime :starts_at
      t.date :local_date
      t.boolean :played, null: false, default: false
      t.integer :home_score
      t.integer :away_score
      t.boolean :overtime, null: false, default: false
      t.boolean :stats_imported, null: false, default: false
      t.timestamps
    end
    add_index :games, [ :season_code, :game_code ], unique: true

    create_table :players do |t|
      t.string :el_person_code                   # e.g. "P011157" (box scores)
      t.integer :fantasy_player_id
      t.string :name, null: false
      t.string :first_name
      t.string :last_name
      t.string :normalized_name, null: false
      t.references :team, foreign_key: true
      t.string :position                         # G, F, C or HC
      t.decimal :credits, precision: 5, scale: 1
      t.boolean :injured, null: false, default: false
      t.decimal :probability_of_playing, precision: 4, scale: 3
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :players, :el_person_code, unique: true
    add_index :players, :fantasy_player_id, unique: true
    add_index :players, :normalized_name

    create_table :player_game_stats do |t|
      t.references :player, null: false, foreign_key: true
      t.references :game, null: false, foreign_key: true
      t.references :team, null: false, foreign_key: true
      t.references :opponent_team, null: false, foreign_key: { to_table: :teams }
      t.boolean :home, null: false
      t.integer :seconds, null: false, default: 0
      t.integer :pir, null: false
      t.boolean :team_won, null: false
      t.decimal :fantasy_score, precision: 6, scale: 2, null: false
      t.timestamps
    end
    add_index :player_game_stats, [ :player_id, :game_id ], unique: true

    create_table :coach_game_results do |t|
      t.references :player, null: false, foreign_key: true
      t.references :game, null: false, foreign_key: true
      t.references :team, null: false, foreign_key: true
      t.integer :margin, null: false
      t.decimal :fantasy_score, precision: 6, scale: 2, null: false
      t.timestamps
    end
    add_index :coach_game_results, [ :player_id, :game_id ], unique: true

    create_table :sync_runs do |t|
      t.string :kind, null: false
      t.string :status, null: false, default: "running"
      t.datetime :started_at, null: false
      t.datetime :finished_at
      t.text :message
      t.timestamps
    end
  end
end
