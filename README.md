# EuroLeague Fantasy · Player picker

A single-page site that lists every EuroLeague Fantasy Challenge player with the stats that help you pick
players. It uses the same sources as `../euroleague_fantasy`.

## Setup

```bash
docker compose up -d        # Postgres 14 on 127.0.0.1:55434
bin/setup --skip-server
bin/rails runner 'Sync::All.new.call'   # first data load (~1 minute)
bin/dev                     # http://localhost:3010 (web + Tailwind + Solid Queue worker; PORT=… bin/dev to change)
```

`FANTASY_API_TOKEN` in `.env` (git-ignored) is needed for credits, positions and status. See the
optimizer project's README for how to get it from the fantasy app.

Data refreshes nightly and late on game nights (`config/recurring.yml`), or with **Refresh data** on the page.

## Columns

| Column | Meaning |
|---|---|
| Credits | Current fantasy price |
| Status | From the [BasketNews injury report](https://basketnews.com/news-212393-euroleague-injury-report-updated.html): Out / Doubtful = `unavailable`, Uncertain = `unsure`, Ready / Expected or not in the report = `available`. Hover the badge for the round and reason. "Hide unavailable players" leaves `available` and `unsure` |
| PpC | Points per credit: FPA ÷ credits |
| FPA | Average fantasy points this season (PIR, +10% when the team wins; coaches score by win/loss margin) |
| L5 / L3 FPA | Same over the player's last 5 / 3 games |
| Next opp. | Next opponent: green `vs` = home, indigo `@` = away |
| Gameday | D1 / D2 / D3: which day of the upcoming round the next game is on (filter by one or more days with the Gameday buttons) |
| OE | Opponent effect: PIR the next opponent concedes per game vs the EuroLeague average, in %. Green = concedes more (good for you), red = less |
| L5 / L3 OE | Same using only the opponent's last 5 / 3 games (still against the season-long league average) |
| OPE | Opponent positional effect: like OE, but counting only PIR by players of the same position (G/F/C) against the next opponent, vs the league average for that position. Empty for coaches |

Sorting and filtering happen in the browser. Click a column header to sort, and use the filters for name,
position, team, status, max credits and "played this season".

## Code

- `app/services/basketnews/injury_report.rb` + `app/services/sync/injuries.rb`: injury report scraping and
  player matching (full name, else unique last name in the team, else initial + last name).
- `app/services/sync/*`: schedule and game stats from `api-live.euroleague.net` (falls back to
  `live.euroleague.net` when the API answers with XML), and the fantasy player list from `fantaking-api.dunkest.com`.
- `app/services/player_table.rb`: all column calculations; served at `GET /api/players`.
- `app/javascript/controllers/player_table_controller.js`: the table UI.

```bash
bin/rails test
```
