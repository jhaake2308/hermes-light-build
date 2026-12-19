# hermes-light-build

An unofficial, personal **light / remote-only Windows client** build of
[NousResearch/hermes-agent](https://github.com/NousResearch/hermes-agent).

This is **not** an official Nous Research product. It is a private build
pipeline for my own use; I publish the artifacts only because
GitHub makes that convenient. Use at your own risk.

## What it is

- A GitHub Actions pipeline that builds the upstream `--variant light` desktop
  client (`win-unpacked`, portable EXE, no installer) whenever a new upstream
  release is published, and attaches it to this repo's Releases.
- A small PowerShell launcher (`scripts/update_and_start.ps1`) that on every
  start checks the latest release, updates the local installation (with
  SHA-256 verification), and starts the client. Fail-open: on any error it
  just starts the installed version.
- The client is a **thin GUI shell only** — all agent logic runs on a remote
  gateway you configure yourself. It ships no local runtime/backend.

## First-time install

The launcher is an **auto-updater, not an installer**: it expects an existing
`hermes-light-<sha>` folder next to the script and errors out cleanly if
there is none. To install fresh:

1. Download `hermes-light-<sha>.zip` (plus `sha256sums.txt`) from
   [the latest release](https://github.com/jhaake2308/hermes-light-build/releases/latest)
   — no GitHub account needed.
2. Unpack it so the `hermes-light-<sha>` folder sits **directly next to**
   `update_and_start.ps1`. If your unzip tool nests it
   (`hermes-light-<sha>\hermes-light-<sha>`), move the inner folder up one
   level. Verify the zip against `sha256sums.txt` before running anything.
3. Run `update_and_start.ps1`. It pins the version (`current.txt`) and starts
   the client; from then on it updates by itself on every start.

## Security model, in plain words

- The binaries are **unsigned** — expect SmartScreen/Defender warnings.
- Releases are downloadable without a GitHub account
  (`/releases/latest/download/...`); every asset has a `sha256sums.txt`.
- Trust roots, honestly stated: **my GitHub account** (the only
  entity that can push releases — an account compromise would be the main
  injection vector) and **Nous Research** (upstream code runs during the
  build; a compromised upstream tag would flow into artifacts).
- The launcher talks to exactly three HTTPS endpoints, all GitHub, no
  telemetry, no other endpoints.
- The update state lives next to the installation
  (`current.txt`, `update_log.txt`); connection settings live in the app's
  own appdata store and are your responsibility, not this repo's.

## Use at your own risk

Nothing here is signed, reviewed by anyone but me, or supported in any way.
If a build breaks, misbehaves, or a release is wrong, the correct response is
to stop using it — not to file an angry issue. Issues and pointers are
welcome; support is best-effort and may be nonexistent.

## License

- This repo's own code (workflows, launcher scripts, check scripts): MIT —
  see [LICENSE](LICENSE).
- The built client artifacts are unmodified builds of
  [NousResearch/hermes-agent](https://github.com/NousResearch/hermes-agent)
  and remain subject to that project's MIT license and its additional fork
  notices. This light client runs no local backend and does not use any
  Nous Research OAuth client IDs.
- "Hermes" and the upstream project belong to Nous Research; this is an
  unofficial, unaffiliated personal build.
