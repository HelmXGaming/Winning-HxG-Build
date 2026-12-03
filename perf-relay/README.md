# Perf relay

A Cloudflare Worker that takes Perf Logger reports from anyone's PC and stores them in this
(private) repository, branch `perf-reports`, folder `reports/`. Testers need no GitHub account; the
repository's key stays in Cloudflare and is never in the zip.

`worker.js` checks every report and rebuilds it from a fixed list of fields (anything else is
dropped, text is kept short and plain, settings with paths are left out), names the file itself,
keeps no sender address, and takes at most 12 reports an hour from one place.

Live at https://victory-perf.helmxgaming.workers.dev (Perf Logger's `$DefaultRelay`).

## Setting it up (once, about 15 minutes, no programs to install)

1. **A GitHub key for this repository only.** GitHub > Settings > Developer settings > Personal access
   tokens > **Fine-grained tokens** > Generate new token:
   - Name: `victory-perf-relay`; Expiration: a year (renew it then);
   - Repository access: **Only select repositories** > `HelmXGaming/Winning-HxG-Build`;
   - Permissions > Repository permissions > **Contents: Read and write** (nothing else).
   - Generate, and copy the token (it is shown once). Keep it to yourself.
2. **A Cloudflare account** (free plan): https://dash.cloudflare.com/sign-up.
3. **The Worker.** In the Cloudflare dashboard: Compute (Workers) > Workers & Pages > **Create** >
   Start with Hello World > name it `victory-perf` > **Deploy**. Then **Edit code**, replace all of it
   with the contents of `worker.js`, and **Deploy** again.
4. **The key.** The Worker's **Settings** > **Variables and Secrets** > **Add** > type **Secret**, name
   `GITHUB_TOKEN`, value: the token from step 1 > **Deploy**.
5. **Its address.** The Worker's page shows it, like `https://victory-perf.<your-account>.workers.dev`.
   Opening it in a browser shows `{"relay":"VIctory perf relay","post":"/report"}`.
6. Send that address to Claude: it goes into `Perf Logger.ps1` (`$DefaultRelay`) and the next release.

## Looking after it

- New reports: `git fetch mine perf-reports`, or the branch on GitHub.
- A key that leaked or expired: make a new one (step 1) and replace the secret (step 4); the old one
  can be deleted on GitHub.
- To stop uploads: delete the secret or the Worker. Perf Logger then keeps reports on the PC only.
