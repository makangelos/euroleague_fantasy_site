# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_20_090000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "coach_game_results", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "game_id", null: false
    t.bigint "team_id", null: false
    t.integer "margin", null: false
    t.decimal "fantasy_score", precision: 6, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_id"], name: "index_coach_game_results_on_game_id"
    t.index ["player_id", "game_id"], name: "index_coach_game_results_on_player_id_and_game_id", unique: true
    t.index ["player_id"], name: "index_coach_game_results_on_player_id"
    t.index ["team_id"], name: "index_coach_game_results_on_team_id"
  end

  create_table "games", force: :cascade do |t|
    t.string "season_code", null: false
    t.integer "game_code", null: false
    t.integer "round", null: false
    t.bigint "home_team_id", null: false
    t.bigint "away_team_id", null: false
    t.datetime "starts_at"
    t.date "local_date"
    t.boolean "played", default: false, null: false
    t.integer "home_score"
    t.integer "away_score"
    t.boolean "overtime", default: false, null: false
    t.boolean "stats_imported", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["away_team_id"], name: "index_games_on_away_team_id"
    t.index ["home_team_id"], name: "index_games_on_home_team_id"
    t.index ["season_code", "game_code"], name: "index_games_on_season_code_and_game_code", unique: true
  end

  create_table "player_game_stats", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "game_id", null: false
    t.bigint "team_id", null: false
    t.bigint "opponent_team_id", null: false
    t.boolean "home", null: false
    t.integer "seconds", default: 0, null: false
    t.integer "pir", null: false
    t.boolean "team_won", null: false
    t.decimal "fantasy_score", precision: 6, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_id"], name: "index_player_game_stats_on_game_id"
    t.index ["opponent_team_id"], name: "index_player_game_stats_on_opponent_team_id"
    t.index ["player_id", "game_id"], name: "index_player_game_stats_on_player_id_and_game_id", unique: true
    t.index ["player_id"], name: "index_player_game_stats_on_player_id"
    t.index ["team_id"], name: "index_player_game_stats_on_team_id"
  end

  create_table "players", force: :cascade do |t|
    t.string "el_person_code"
    t.integer "fantasy_player_id"
    t.string "name", null: false
    t.string "first_name"
    t.string "last_name"
    t.string "normalized_name", null: false
    t.bigint "team_id"
    t.string "position"
    t.decimal "credits", precision: 5, scale: 1
    t.boolean "injured", default: false, null: false
    t.decimal "probability_of_playing", precision: 4, scale: 3
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "injury_status"
    t.string "injury_round"
    t.text "injury_note"
    t.index ["el_person_code"], name: "index_players_on_el_person_code", unique: true
    t.index ["fantasy_player_id"], name: "index_players_on_fantasy_player_id", unique: true
    t.index ["normalized_name"], name: "index_players_on_normalized_name"
    t.index ["team_id"], name: "index_players_on_team_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "source_updates", force: :cascade do |t|
    t.string "source", null: false
    t.datetime "published_at"
    t.datetime "fetched_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["source"], name: "index_source_updates_on_source", unique: true
  end

  create_table "sync_runs", force: :cascade do |t|
    t.string "kind", null: false
    t.string "status", default: "running", null: false
    t.datetime "started_at", null: false
    t.datetime "finished_at"
    t.text "message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "teams", force: :cascade do |t|
    t.string "code", null: false
    t.string "tv_code"
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_teams_on_code", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "username", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "admin", default: false, null: false
    t.index ["username"], name: "index_users_on_username", unique: true
  end

  add_foreign_key "coach_game_results", "games"
  add_foreign_key "coach_game_results", "players"
  add_foreign_key "coach_game_results", "teams"
  add_foreign_key "games", "teams", column: "away_team_id"
  add_foreign_key "games", "teams", column: "home_team_id"
  add_foreign_key "player_game_stats", "games"
  add_foreign_key "player_game_stats", "players"
  add_foreign_key "player_game_stats", "teams"
  add_foreign_key "player_game_stats", "teams", column: "opponent_team_id"
  add_foreign_key "players", "teams"
  add_foreign_key "sessions", "users"
end
