namespace :sync do
  desc "Refresh all data now: schedule, game stats, fantasy players and the injury report. Fails if a step failed"
  task all: :environment do
    started_at = Time.current
    Sync::All.new.call
    runs = SyncRun.where(started_at: started_at..).order(:started_at)
    runs.each { |run| puts format("%-11s %-9s %s", run.kind, run.status, run.message) }
    abort "Some sync steps failed (see above)." if runs.any? { |run| run.status != "succeeded" }
  end

  # Used by the GitHub workflow: exit status 0 = due, NOT_DUE = not due, anything else = error.
  NOT_DUE = 3

  desc "Exit 0 if an automatic refresh is due by Sync::Timetable, #{NOT_DUE} if not"
  task due: :environment do
    last = SyncRun.maximum(:started_at)
    due = Sync::Timetable.new.due_since?(last)
    puts "#{due ? 'A refresh is due' : 'No refresh due'} (last sync: #{last&.in_time_zone(Sync::Timetable::TIME_ZONE) || 'never'})"
    exit(due ? 0 : NOT_DUE)
  end
end
