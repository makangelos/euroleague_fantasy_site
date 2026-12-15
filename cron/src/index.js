// Starts a "Timetable check" run of the GitHub workflow. GitHub answers 204 when the run is queued;
// anything else is thrown, so it shows as a failed invocation in the Worker's logs.
export default {
  async scheduled(controller, env, ctx) {
    const url = `https://api.github.com/repos/${env.REPOSITORY}/actions/workflows/${env.WORKFLOW}/dispatches`
    const response = await fetch(url, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${env.GITHUB_TOKEN}`,
        Accept: "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
        "User-Agent": "euroleague-fantasy-cron"
      },
      body: JSON.stringify({ ref: env.BRANCH, inputs: { force: "false" } })
    })
    if (response.status !== 204) {
      throw new Error(`GitHub answered ${response.status}: ${await response.text()}`)
    }
    console.log(`Started a timetable check (cron ${controller.cron})`)
  }
}
