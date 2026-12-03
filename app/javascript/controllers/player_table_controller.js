import { Controller } from "@hotwired/stimulus"

// Single-page player table: loads /api/players once, then sorts and filters in the browser.
// narrow: true shrinks a column to its content, leaving the spare width to the others. groupStart: true draws a
// divider on its left (see GROUP_START). Every column has a title, shown when hovering its header.
const COLUMNS = [
  { key: "name", label: "Name", type: "text", title: "Player name" },
  { key: "position", label: "Pos", type: "text", narrow: true, title: "Position: G = guard, F = forward, C = center, HC = head coach" },
  { key: "team", label: "Team", type: "text", title: "Team (hover a team code for its full name)" },
  { key: "credits", label: "Credits", type: "number", title: "Current fantasy price" },
  { key: "status", label: "Status", type: "status", title: "Availability from the BasketNews injury report (hover a badge marked ⓘ for details)" },
  { key: "ppc", label: "PpC", type: "number", digits: 2, title: "Points per credit: FPA ÷ credits" },
  { key: "fpa", label: "FPA", type: "number", groupStart: true, title: "Fantasy points average this season" },
  { key: "l5_fpa", label: "L5 FPA", type: "number", title: "Average of the games played among the team's last 5" },
  { key: "l3_fpa", label: "L3 FPA", type: "number", title: "Average of the games played among the team's last 3" },
  { key: "dnp", label: "#DNP", type: "number", narrow: true, groupStart: true, title: "Team games in a row (up to the latest) the player didn't play in" },
  { key: "next_opponent", label: "Next opp.", type: "opponent", title: "Next opponent: vs = home game, @ = away game" },
  { key: "gameday", label: "Gameday", type: "text", narrow: true, title: "Game day of the upcoming round (D1 = first day)" },
  { key: "oe", label: "OE", type: "effect", groupStart: true, title: "PIR the next opponent concedes vs the EuroLeague average" },
  { key: "l5_oe", label: "L5 OE", type: "effect", title: "Opponent effect over its last 5 games" },
  { key: "l3_oe", label: "L3 OE", type: "effect", title: "Opponent effect over its last 3 games" },
  { key: "ope", label: "OPE", type: "effect", groupStart: true, title: "Opponent positional effect: PIR the next opponent concedes to this position vs the league average for the position" },
  { key: "l5_ope", label: "L5 OPE", type: "effect", title: "Opponent positional effect over its last 5 games" },
  { key: "l3_ope", label: "L3 OPE", type: "effect", title: "Opponent positional effect over its last 3 games" }
]
// Left border that starts a column group (FPA / L5 / L3, OE / L5 OE / L3 OE, OPE / L5 OPE / L3 OPE);
// also on #DNP, to close the FPA group.
const GROUP_START = "border-l-2 border-slate-200"
const STATUS_ORDER = { available: 0, unsure: 1, unavailable: 2 }
const STATUS_STYLE = {
  available: "bg-emerald-100 text-emerald-800",
  unsure: "bg-amber-100 text-amber-800",
  unavailable: "bg-rose-100 text-rose-800"
}
const POSITION_STYLE = { G: "bg-sky-100 text-sky-800", F: "bg-violet-100 text-violet-800", C: "bg-amber-100 text-amber-800", HC: "bg-slate-200 text-slate-800" }

export default class extends Controller {
  static targets = ["head", "body", "tooltip", "meta", "count", "filterForm", "teamFilter", "league", "syncButton", "gamedayFilter"]
  static values = { playersUrl: String, syncUrl: String }

  connect() {
    this.rows = []
    this.sort = { key: "fpa", dir: -1 }
    this.renderHead()
    this.load()
    this.loadSyncStatus()
  }

  async load() {
    const response = await fetch(this.playersUrlValue, { headers: { Accept: "application/json" } })
    const data = await response.json()
    this.rows = data.rows
    this.leagueTarget.textContent = data.league_pir_allowed ?? "–"
    this.injuriesPublishedAt = data.injuries_published_at
    this.fillTeams()
    this.fillGamedays()
    this.render()
    this.loadSyncStatus()
  }

  async loadSyncStatus() {
    const response = await fetch(this.syncUrlValue, { headers: { Accept: "application/json" } })
    const status = await response.json()
    const last = status.last_success_at ? new Date(status.last_success_at).toLocaleString() : "never"
    const injuries = this.injuriesPublishedAt ? ` · Injury report: ${new Date(this.injuriesPublishedAt).toLocaleString()}` : ""
    this.metaTarget.textContent = status.running ? "Updating data…" : `Data updated: ${last}${injuries}`
    if (this.hasSyncButtonTarget) this.syncButtonTarget.disabled = status.running
    return status
  }

  async sync() {
    const token = document.querySelector("meta[name='csrf-token']")?.content
    const response = await fetch(this.syncUrlValue, { method: "POST", headers: { "X-CSRF-Token": token } })
    if (!response.ok) {
      this.metaTarget.textContent = response.status === 401 ? "Sign in to refresh the data" : "Could not start the refresh"
      return
    }
    this.metaTarget.textContent = "Updating data…"
    this.syncButtonTarget.disabled = true
    const poll = async () => {
      const status = await this.loadSyncStatus()
      if (status.running) { setTimeout(poll, 3000) } else { this.load() }
    }
    setTimeout(poll, 3000)
  }

  // Status badges carry their note in data-note; show it in a floating tooltip right away on hover
  // or keyboard focus (fixed position, so the table's scroll container can't clip it).
  showNote(event) {
    const badge = event.target.closest("[data-note]")
    if (!badge) return
    const tip = this.tooltipTarget
    tip.textContent = badge.dataset.note
    tip.classList.remove("hidden")
    const rect = badge.getBoundingClientRect()
    const left = Math.min(rect.left, window.innerWidth - tip.offsetWidth - 8)
    const below = rect.bottom + 6 + tip.offsetHeight <= window.innerHeight
    tip.style.left = `${Math.max(8, left)}px`
    tip.style.top = `${below ? rect.bottom + 6 : rect.top - tip.offsetHeight - 6}px`
  }

  hideNote(event) {
    const badge = event?.target?.closest?.("[data-note]")
    if (badge && event.relatedTarget && badge.contains(event.relatedTarget)) return
    this.tooltipTarget.classList.add("hidden")
  }

  prevent(event) {
    event.preventDefault()
  }

  filter() {
    this.render()
  }

  sortBy(event) {
    const key = event.currentTarget.dataset.key
    const column = COLUMNS.find((c) => c.key === key)
    this.sort = this.sort.key === key ? { key, dir: -this.sort.dir } : { key, dir: column.type === "text" || column.type === "status" || column.type === "opponent" ? 1 : -1 }
    this.renderHead()
    this.render()
  }

  fillTeams() {
    const teams = [...new Set(this.rows.map((r) => r.team).filter(Boolean))].sort()
    const select = this.teamFilterTarget
    const current = select.value
    select.innerHTML = '<option value="">All teams</option>' + teams.map((t) => `<option value="${escape(t)}">${escape(t)}</option>`).join("")
    select.value = current
  }

  // One checkbox per game day of the upcoming round, labelled with its date. None checked = all days.
  fillGamedays() {
    const dates = {}
    this.rows.forEach((r) => { if (r.gameday && r.next_date) dates[r.gameday] ??= r.next_date })
    const checked = new Set([...this.gamedayFilterTarget.querySelectorAll("input:checked")].map((i) => i.value))
    this.gamedayFilterTarget.innerHTML = Object.keys(dates).sort().map((day) => {
      const label = new Date(dates[day] + "T12:00:00").toLocaleDateString(undefined, { weekday: "short", day: "numeric", month: "numeric" })
      return `<label class="flex h-8 items-center gap-1 rounded border border-slate-300 bg-white px-2 cursor-pointer has-[:checked]:border-slate-900 has-[:checked]:bg-slate-900 has-[:checked]:text-white" title="${escape(label)}">
        <input type="checkbox" name="gameday" value="${day}" class="sr-only" ${checked.has(day) ? "checked" : ""}>${day} <span class="text-xs opacity-70">${escape(label)}</span></label>`
    }).join("")
  }

  filters() {
    const form = new FormData(this.filterFormTarget)
    return {
      q: (form.get("q") || "").toString().trim().toLowerCase(),
      position: form.get("position"),
      team: form.get("team"),
      status: form.get("status"),
      minCredits: parseFloat(form.get("min_credits")),
      maxCredits: parseFloat(form.get("max_credits")),
      played: form.get("played") === "1",
      hideUnavailable: form.get("hide_unavailable") === "1",
      gamedays: form.getAll("gameday")
    }
  }

  visibleRows() {
    const f = this.filters()
    return this.rows.filter((r) =>
      (!f.q || r.name.toLowerCase().includes(f.q)) &&
      (!f.position || r.position === f.position) &&
      (!f.team || r.team === f.team) &&
      (!f.status || r.status === f.status) &&
      (!f.hideUnavailable || r.status !== "unavailable") &&
      (Number.isNaN(f.minCredits) || (r.credits ?? 0) >= f.minCredits) &&
      (Number.isNaN(f.maxCredits) || (r.credits ?? 0) <= f.maxCredits) &&
      (!f.played || r.games > 0) &&
      (f.gamedays.length === 0 || f.gamedays.includes(r.gameday))
    )
  }

  sortedRows(rows) {
    const { key, dir } = this.sort
    const value = (r) => (key === "status" ? STATUS_ORDER[r.status] : r[key])
    return [...rows].sort((a, b) => {
      const x = value(a)
      const y = value(b)
      if (x == null && y == null) return 0
      if (x == null) return 1 // empty values always last
      if (y == null) return -1
      return (typeof x === "string" ? x.localeCompare(y) : x - y) * dir
    })
  }

  renderHead() {
    this.headTarget.innerHTML = `<tr>${COLUMNS.map((c) => {
      const arrow = this.sort.key === c.key ? (this.sort.dir === 1 ? " ▲" : " ▼") : ""
      const align = ["number", "effect"].includes(c.type) ? "text-right" : "text-left"
      return `<th class="cursor-pointer select-none whitespace-nowrap px-2.5 py-2 ${align} ${c.groupStart ? GROUP_START : ""} ${c.narrow ? "w-px" : ""} hover:text-slate-900" data-key="${c.key}" data-action="click->player-table#sortBy" title="${escape(`${c.title}. Click to sort.`)}">${c.label}${arrow}</th>`
    }).join("")}</tr>`
  }

  render() {
    this.hideNote() // the badge it points at is about to be replaced
    const rows = this.sortedRows(this.visibleRows())
    this.countTarget.textContent = `${rows.length} of ${this.rows.length} players`
    if (rows.length === 0) {
      this.bodyTarget.innerHTML = `<tr><td colspan="${COLUMNS.length}" class="px-2.5 py-6 text-center text-slate-400">No players match the filters</td></tr>`
      return
    }
    this.bodyTarget.innerHTML = rows.map((r) => `
      <tr class="hover:bg-slate-50">
        <td class="whitespace-nowrap px-2.5 py-1.5 font-medium">${escape(r.name)}</td>
        <td class="px-2.5"><span class="rounded px-1.5 py-0.5 text-xs font-semibold ${POSITION_STYLE[r.position] || ""}">${escape(r.position || "–")}</span></td>
        <td class="px-2.5 text-slate-600" title="${escape(r.team_name || "")}">${escape(r.team || "–")}</td>
        <td class="px-2.5 text-right font-medium">${fixed(r.credits)}</td>
        <td class="whitespace-nowrap px-2.5">${statusBadge(r)}</td>
        <td class="px-2.5 text-right">${fixed(r.ppc, 2)}</td>
        <td class="${GROUP_START} px-2.5 text-right font-semibold">${fixed(r.fpa)}</td>
        <td class="px-2.5 text-right">${fixed(r.l5_fpa)}</td>
        <td class="px-2.5 text-right">${fixed(r.l3_fpa)}</td>
        <td class="${GROUP_START} px-2.5 text-right ${r.dnp ? "font-medium text-rose-600" : ""}">${r.dnp ? r.dnp : dash()}</td>
        <td class="whitespace-nowrap px-2.5">${opponent(r)}</td>
        <td class="px-2.5">${r.gameday ? `<span class="rounded bg-slate-100 px-1.5 py-0.5 text-xs font-semibold text-slate-700">${escape(r.gameday)}</span>` : '<span class="text-slate-300">–</span>'}</td>
        <td class="${GROUP_START} px-2.5 text-right ${effectClass(r.oe)}">${effect(r.oe)}</td>
        <td class="px-2.5 text-right ${effectClass(r.l5_oe)}">${effect(r.l5_oe)}</td>
        <td class="px-2.5 text-right ${effectClass(r.l3_oe)}">${effect(r.l3_oe)}</td>
        <td class="${GROUP_START} px-2.5 text-right ${effectClass(r.ope)}">${effect(r.ope)}</td>
        <td class="px-2.5 text-right ${effectClass(r.l5_ope)}">${effect(r.l5_ope)}</td>
        <td class="px-2.5 text-right ${effectClass(r.l3_ope)}">${effect(r.l3_ope)}</td>
      </tr>`).join("")
  }
}

function escape(value) {
  return String(value ?? "").replace(/[&<>"']/g, (ch) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[ch])
}

function dash() {
  return '<span class="text-slate-300">–</span>'
}

function fixed(value, digits = 1) {
  return value == null ? '<span class="text-slate-300">–</span>' : value.toFixed(digits)
}

function effect(value) {
  if (value == null) return '<span class="text-slate-300">–</span>'
  return `${value > 0 ? "+" : ""}${value.toFixed(1)}%`
}

function effectClass(value) {
  if (value == null || value === 0) return "text-slate-500"
  return value > 0 ? "text-emerald-600 font-medium" : "text-rose-600 font-medium"
}

function opponent(r) {
  if (!r.next_opponent) return '<span class="text-slate-300">–</span>'
  const style = r.next_home ? "bg-emerald-100 text-emerald-800" : "bg-indigo-100 text-indigo-800"
  return `<span class="rounded px-1.5 py-0.5 text-xs font-medium ${style}" title="${escape(r.next_opponent_name || "")}${r.next_home ? " (home)" : " (away)"}">${r.next_home ? "vs" : "@"} ${escape(r.next_opponent)}</span>`
}

// The injury report's note (round + reason) appears in a tooltip, only on badges marked ⓘ.
function statusBadge(r) {
  const style = `rounded px-1.5 py-0.5 text-xs font-medium ${STATUS_STYLE[r.status]}`
  if (!r.status_note) return `<span class="${style}">${escape(r.status)}</span>`

  const note = escape(r.status_note)
  return `<span class="cursor-help ${style}" tabindex="0" data-note="${note}" aria-label="${escape(r.status)}: ${note}">${escape(r.status)} ⓘ</span>`
}
