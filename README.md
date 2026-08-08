# NimbaseBot

A composite GitHub Action that regenerates and releases Nim HTTP client
packages built with the [Nimbase](https://github.com/nimbase/nimbase) CLI.

Whenever a repo's OpenAPI specs change (or on a schedule / manual dispatch), the
bot:

1. installs the Nim toolchain and the Nimbase CLI,
2. regenerates the client(s) from the specs,
3. auto-bumps the `patch` version in the root `*.nimble`,
4. commits, pushes, tags (`vX.Y.Z`) and creates a GitHub release.

## Usage

Add `.github/workflows/nimbase.yml` to each client repo. See
[`examples/nimbase.yml`](examples/nimbase.yml) for a full annotated copy.

```yaml
name: nimbase
on:
  push:
    branches: [main]
    paths: ['specs/**', '.github/workflows/nimbase.yml']
  workflow_dispatch:
concurrency:
  group: nimbase
  cancel-in-progress: false
jobs:
  regenerate:
    runs-on: ubuntu-latest
    permissions:
      contents: write
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      - uses: nimbase/nimbase_bot@v1
        with:
          token: ${{ secrets.BOT_TOKEN }}
          gen-command: scripts/gen.sh   # optional, see below
```

## Inputs

| Input | Default | Description |
|---|---|---|
| `nim-version` | `stable` | Nim version for `jiro4989/setup-nim-action` |
| `nimbase-ref` | `#head` | Nimbase git ref to install, e.g. `#head` or `#v0.2.0` |
| `gen-command` | *(empty)* | Command to regenerate clients. Empty → default loop over `specs-dir` |
| `specs-dir` | `specs` | Spec directory for the default loop |
| `output-dir` | `.` | Destination for the default loop |
| `config` | *(empty)* | `nimbase.oapi.config.yaml` passed to `nimbase oapi.gen` |
| `bump` | `patch` | `patch` \| `minor` \| `major` \| `none` |
| `test` | `false` | Run `nimble test` after generation before releasing |
| `token` | `${{ github.token }}` | Token for push/tag/release |
| `git-user` / `git-email` | `NimbaseBot` / bot | Bot commit identity |

## Generation strategies

- **Default loop** — repos with a `specs/` directory and plain `nimbase
  oapi.gen` output. Each spec file is generated into `output-dir/<name>`.
- **Custom pipeline** — set `gen-command`. Examples:
  - `scripts/gen.sh` (paypal-api, runs kapsis prescripts/postscripts)
  - `nimbase oapi.gurugen "hetzner:1.0" ./src` (repos without local specs)

## Setup

1. Push this action to `nimbase/nimbase_bot` and tag it `v1`
   (`git tag v1 && git push origin v1`). Client workflows reference
   `nimbase/nimbase_bot@v1`.
2. Create a bot GitHub account and a PAT with the `repo` scope.
3. Add it as the `BOT_TOKEN` secret in **each client repo**. A bot PAT is
   required so the bot's commits/tags re-trigger the repos' existing
   `test.yml`/`docs.yml` workflows — pushes made with `GITHUB_TOKEN` do not.
4. Make sure each client repo has an initial tag matching its root `*.nimble`
   version (e.g. `v0.1.0`) so the first release diffs cleanly.

## Notes

- The bot expects exactly **one** `*.nimble` at the repo root (nested package
  trees are fine, e.g. `src/paypal/paypal_orders/paypal_orders.nimble`).
- No changes after regeneration → the action exits without bumping or releasing.
- Loose multi-package workspaces (e.g. a `packages/` dir with no top-level git
  repo) are out of scope; give each service its own repo.

## License

MIT
