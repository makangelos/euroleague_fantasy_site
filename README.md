# EuroLeague Fantasy · Player picker

A single-page site that lists every EuroLeague Fantasy Challenge player with the stats that help you pick
players. It uses the same sources as `../euroleague_fantasy`.

## Local development

```bash
docker compose up -d        # Postgres 14 on 127.0.0.1:55434
bin/setup --skip-server
bin/rails sync:all          # load or refresh the local data (~1 minute the first time)
bin/dev                     # http://localhost:3010 (web + Tailwind; PORT=… bin/dev to change)
```

`FANTASY_API_TOKEN` in `.env` (git-ignored) is needed for credits, positions and status. See the
optimizer project's README for how to get it from the fantasy app.

## The published site

The published site is static: a page, `players.json` and the compiled assets on Cloudflare Pages. There
is no server, so nothing on the site can change data.

`.github/workflows/sync.yml` runs every 30 minutes, started by a Cloudflare cron Worker (`cron/`). GitHub's
own schedule is a backup only: on its own it often runs hours late or not at all. When `Sync::Timetable`
says a refresh is due, the workflow syncs into a hosted Postgres database, builds the site
(`bin/rails assets:precompile site:build`) and publishes it. The timetable, in Athens time:

- Every day: 10:00 and 20:00.
- Day before a round's first game day: every 2 hours from 10:00 to 22:00.
- A round's first game day: every hour from 09:00, then every 30 minutes in the last 2 hours before the
  first game starts.
- From a round's first tip-off until the end of its last game day: none.

To refresh the published site now, from your machine:

```bash
bin/refresh                 # starts the workflow regardless of the timetable and follows it (needs gh)
```

Failed runs show in the repository's Actions tab, and GitHub emails you about them.

### One-time setup

1. A hosted Postgres database (e.g. a free [Neon](https://neon.tech) project). Its connection string is
   the `DATABASE_URL` secret; the first run creates the tables and loads the whole season.
2. A Cloudflare Pages project named `euroleague-fantasy`, created for direct upload with `master` as its
   production branch:
   `npx wrangler pages project create euroleague-fantasy --production-branch=master`.
3. Repository secrets (Settings → Secrets and variables → Actions): `DATABASE_URL`, `FANTASY_API_TOKEN`,
   `CLOUDFLARE_API_TOKEN` (with the "Cloudflare Pages: Edit" permission) and `CLOUDFLARE_ACCOUNT_ID`.

4. The cron Worker: a fine-grained GitHub token for this repository only, with "Actions: Read and write",
   saved as the Worker's secret, then deployed:
   `cd cron && npx wrangler secret put GITHUB_TOKEN && npx wrangler deploy`. When the token expires, put a
   new one the same way. The Worker's logs are in the Cloudflare dashboard (Workers & Pages →
   euroleague-fantasy-cron).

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
position, team, status, min/max credits and "played this season".

## Code

- `app/services/basketnews/injury_report.rb` + `app/services/sync/injuries.rb`: injury report scraping and
  player matching (full name, else unique last name in the team, else initial + last name).
- `app/services/sync/*`: schedule and game stats from `api-live.euroleague.net` (falls back to
  `live.euroleague.net` when the API answers with XML), and the fantasy player list from `fantaking-api.dunkest.com`.
- `app/services/player_table.rb`: all column calculations; `players.json` (`bin/dev` serves it too).
- `app/services/sync/timetable.rb`: when the workflow refreshes; `lib/tasks/{sync,site}.rake`: the tasks it runs.
- `app/javascript/controllers/player_table_controller.js`: the table UI.

```bash
bin/rails test
```
