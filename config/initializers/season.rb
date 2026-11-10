# EuroLeague season the site follows, e.g. "E2026" for 2026-27.
Rails.application.config.x.season_code = ENV.fetch("EUROLEAGUE_SEASON", "E2026")
