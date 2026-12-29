# spaeti
The neighborhood Spätkauf for your codebase. Grab a reusable workflow, a Rust crate, or an agent skill on your way to production.

## Layout

| Path | What lives here |
|---|---|
| `.github/workflows/reusable-*.yml` | Reusable workflows (`workflow_call`), consumed by other repositories |
| `.github/workflows/*.yml` (rest) | spaeti's own runners: release-please, the PR-title check, and the self-test that calls our own reusable CI with a data gate |
| `runners/` | Scripts for self-hosted runner hosts |
| `crates/` | Shared Rust crates (workspace members or standalone) — nothing published yet |
| `skills/` | Shared AI agent skills — nothing here yet |

## Reusable workflows

Both are `workflow_call`-only: they run when a consumer's workflow calls them,
never on spaeti's own pushes. Versions are managed by release-please: merging
the release pull request tags `vX.Y.Z`. Consumers pin the exact tag
(`@v0.1.0`) and bump it deliberately — no moving major tag.

### `.github/workflows/reusable-rust-ci.yml`

spaeti hosts the plumbing; the repository owns the checks. There is no house
gate to inherit: `gate` is required, and each of its entries becomes one job,
named after the entry, on every platform in `runners`. An entry is
`{"name": ..., "run": ...}`, plus an optional `"directory"` (relative to the
repository root) for a workspace in a subdirectory.

What the entry job gives you, so the repository does not repeat it: the
checkout, the pinned `toolchain` with the `clippy` and `rustfmt` components,
the `rustfmt-nightly` install, the cache switch, the fork guard
(`trusted-only`), the timeout and the runner matrix — all `shell: bash`, so one
command line works on Linux, macOS, Windows and your own boxes.

| Input | Meaning |
|---|---|
| `gate` | **Required.** JSON array of the repository's own gate steps, one job each: `[{"name": "make ci", "run": "make fetch && make ci"}]` |
| `runners` | JSON array of platforms: `[{"name":"ubuntu","labels":["ubuntu-latest"]},{"name":"macos","labels":["macos-latest"]}]` — one matrix entry each |
| `use-cache` | `true` on GitHub-hosted runners; `false` on self-hosted (they keep cargo home and target) |
| `trusted-only` | `true` on self-hosted runners: skip pull requests from forks |
| `timeout-minutes` | Per-job timeout, so a wedged step fails instead of queueing forever |
| `toolchain` | The repository's pinned toolchain, e.g. `"1.100"` |
| `rustfmt-nightly` | Pinned nightly carrying rustfmt, when `rustfmt.toml` has unstable options; empty = the toolchain's own |

`--locked`, `--all-features`, feature sets and which examples run are the
repository's business, expressed in its commands. A repository that pins a
lockfile writes `--locked` there; one whose features are mutually exclusive
names its sets there; nothing about either reaches this file.

### The gate is the repository's

A repository whose gate is its Makefile asks for exactly that:

```yaml
jobs:
  ci:
    uses: kakilangit/spaeti/.github/workflows/reusable-rust-ci.yml@v0.9.0
    with:
      toolchain: "1.100"
      rustfmt-nightly: "nightly-2026-12-04"
      gate: |
        [
          {"name": "make ci", "run": "make fetch && make ci"}
        ]
```

A repository with more than one feature set, or with a package-scoped build,
spells the commands out — one job each, in the UI, the same commands its
Makefile runs. `nulid` is the worked example: its two sqlx storage mappings are
mutually exclusive and `cargo` unifies features across the workspace, so the
bytea pass has to be `-p nulid`:

```yaml
    with:
      toolchain: "1.100"
      rustfmt-nightly: "nightly-2026-12-04"
      gate: |
        [
          {"name": "fmt-check",      "run": "cargo +nightly-2026-12-04 fmt --all --check"},
          {"name": "clippy uuid",    "run": "cargo clippy --workspace --all-targets --features sqlx-postgres-uuid,serde,derive -- -D warnings"},
          {"name": "clippy bytea",   "run": "cargo clippy -p nulid --all-targets --features sqlx-postgres-bytea,serde,derive -- -D warnings"},
          {"name": "test uuid",      "run": "cargo test --workspace --features sqlx-postgres-uuid,serde,derive"},
          {"name": "test bytea",     "run": "cargo test -p nulid --features sqlx-postgres-bytea,serde,derive"},
          {"name": "doc",            "run": "cargo test --workspace --doc --features sqlx-postgres-uuid,serde,derive"},
          {"name": "bench",          "run": "cargo bench --features sqlx-postgres-uuid -- --test"},
          {"name": "examples",       "run": "make examples"}
        ]
```

`name` and `run` are free text, so a lint set, a bench, a `make` target or a
script are all just entries — none of them becomes another input of this
workflow. Entries run on every platform: two platforms and eight entries is
sixteen jobs, all visible.

Each entry job installs the caller's `toolchain` with the `clippy` and
`rustfmt` components — `cargo clippy` is a rustup proxy and fails outright
without its component. Anything rarer belongs in an entry of the caller's own
(`{"name": "llvm-tools", "run": "rustup component add llvm-tools"}`).

This repository tests that plumbing on itself: `.github/workflows/self-test.yml`
calls this file with two plain entries and a `cargo clippy --version` one, which
is what caught the missing component on 2026-12-11. A caller's own gate needs no
Rust workspace, so the test costs seconds.

### `.github/workflows/reusable-jdk-ci.yml`

The same split for Kotlin and Java: spaeti checks out, installs the pinned
Temurin JDK, caches Gradle's home, guards forks and runs your gate entries;
the checks are the repository's. Inputs: `gate` and `java-version` (required),
`runners`, `timeout-minutes`, `use-cache`, `trusted-only`, as for Rust.

```yaml
jobs:
  ci:
    uses: kakilangit/spaeti/.github/workflows/reusable-jdk-ci.yml@vX.Y.Z
    with:
      java-version: "21"
      gate: '[{"name": "make ci", "run": "make ci"}]'
```

### Multi-platform

One call, several platforms. Every step runs `shell: bash` (present on the
Linux, macOS and Windows GitHub-hosted images), so the same commands work
everywhere:

```yaml
jobs:
  ci:
    uses: kakilangit/spaeti/.github/workflows/reusable-rust-ci.yml@v0.9.0
    with:
      runners: |
        [
          {"name": "linux",   "labels": ["ubuntu-latest"]},
          {"name": "macos",   "labels": ["macos-latest"]},
          {"name": "windows", "labels": ["windows-latest"]}
        ]
      toolchain: "1.100"
      gate: |
        [
          {"name": "make ci", "run": "make ci"}
        ]
```

Platforms multiply the gate: three platforms and two entries is six jobs, all
visible by name in the UI.

### Self-hosted runners

A self-hosted runner carries its own rustup, cargo home and target dir, so the
GitHub cache only costs upload/download time there:

```yaml
jobs:
  ci:
    uses: kakilangit/spaeti/.github/workflows/reusable-rust-ci.yml@v0.9.0
    with:
      runners: '[{"name":"ci-arm64","labels":["self-hosted","ci-arm64"]}]'
      use-cache: false          # nothing to download, nothing to upload
      trusted-only: true        # long-lived hosts never run fork pull requests
      timeout-minutes: 10
      toolchain: "1.100"
```

The labels are the caller's: a Mac, a Linux box and an arm64 board can all run
the same file.

```yaml
jobs:
  ci:
    uses: kakilangit/spaeti/.github/workflows/reusable-rust-ci.yml@v0.9.0
    with:
      toolchain: "1.100"                    # the repo's pinned rust toolchain
      rustfmt-nightly: "nightly-2026-12-04" # when rustfmt.toml has unstable options
      gate: |
        [
          {"name": "make ci", "run": "make ci"}
        ]
```

### `.github/workflows/reusable-rust-release.yml`

The tag-driven release flow: version consistency check, the repository's own
gate, the GitHub Release with its notes from `CHANGELOG.md`, and then either
(or both) of two shapes.

**Crate release** — publish via
[Trusted Publishing](https://crates.io/docs/trusted-publishing) (OIDC — no
long-lived token) and optionally npm for a wasm crate:

```yaml
jobs:
  release:
    uses: kakilangit/spaeti/.github/workflows/reusable-rust-release.yml@v0.9.0
    with:
      toolchain: "1.100"
      gate: |
        [
          {"name": "make ci", "run": "make ci"}
        ]
      packages: "crate-a crate-b"          # space-separated, in publish order; empty = root crate
      publish-command: "make publish"      # or the caller's own publish target
      crates-environment: "release"        # must match the environment in the crate's Trusted Publisher config
      npm-package: ""                      # empty = skip npm
      npm-crate-path: ""                   # the wasm crate directory, when publishing to npm
      npm-environment: "release"           # must match the npm Trusted Publisher config
    secrets: inherit                       # release-token, when release-repository is set
    permissions:
      contents: write                      # the GitHub Release
      id-token: write                      # crates.io Trusted Publishing
```

**App release** — no crates, no npm: `artifacts` builds the packages, one job
per entry on its own runner, and attaches the files to the release. The
repository's own tag checks are a gate entry; signing happens in the entry's
`run`, with the signing secrets (`MACOS_CERTIFICATE`,
`MACOS_CERTIFICATE_PASSWORD`) in its environment when the caller passes them
with `secrets: inherit`. Set `release-repository` (with the `release-token`
secret)
when the source is private and the releases are public — push the tag to the
target repository too, or the release is created at its default branch's HEAD
instead of the built commit. The root `Cargo.toml` must carry the released
version (a workspace-only manifest with no root version fails the check):

```yaml
jobs:
  release:
    uses: kakilangit/spaeti/.github/workflows/reusable-rust-release.yml@v0.11.0
    with:
      runner: '["self-hosted", "ci-amd64"]'
      toolchain: "1.100"
      rustfmt-nightly: "nightly-2026-12-04"
      gate: |
        [
          {"name": "make release-check", "run": "make release-check TAG=${{ github.ref_name }}"}
        ]
      release-repository: "owner/app"      # empty = this repository
      release-title: "App {version}"       # {version} = tag without the v; empty = "Release <version>"
      artifacts: |
        [
          {"name": "Linux (x86_64)",    "labels": ["self-hosted", "ci-amd64"],   "run": "make appimage && make deb", "files": "dist/*.AppImage dist/*.deb"},
          {"name": "macOS (universal)", "labels": ["self-hosted", "flatwhite"], "run": "make dmg UNIVERSAL=1",      "files": "dist/*.dmg"}
        ]
    secrets: inherit                        # release-token, when release-repository is set
    permissions:
      contents: write                       # the GitHub Release and its assets
```

A build that needs another's output splits in two: `artifacts-first`, the same
shape, is built and attached first, and an `artifacts` entry's `fetch` (one glob
of release file names) is downloaded into `fetched/` before its `run`. The token
is given to the download only. Downloaded files are not executable, and one
failed first build skips every `artifacts` build.

The GitHub Release is created before the artifact jobs run; when it already
exists (a rerun), the files are attached again with `--clobber`. Packages are
attached from the job that built them — nothing is stored as a workflow
artifact.

The pre-release gate and the publish are the caller's too, on the same terms as
the CI workflow:

| Input | Meaning |
|---|---|
| `gate` | **Required.** JSON array of the repository's own pre-release gate steps, one job each, exactly as in the CI workflow |
| `publish-command` | Command that publishes the crates, e.g. `make publish`, when the caller's own target owns the order and the feature set. Empty publishes `packages` one at a time and skips what the registry already has. Either way the registry preflight decides whether an OIDC token is requested, and the token reaches the command as `CARGO_REGISTRY_TOKEN`. Crate releases only: a repo that sets neither `packages` nor `publish-command` skips the publish job entirely |

`publish` and `npm` wait for the gate, so a release is never published past a
red gate.

npm publishing is **Trusted Publishing** (OIDC), the only path: register a
Trusted Publisher on npmjs.com (repository, workflow filename, environment, and
*allow direct `npm publish`* — staged publishing alone cannot finish a release
unattended), grant `id-token: write` — the job already does — and no token
exists anywhere in the repository. npm generates provenance automatically. The
environment here and on npmjs.com must be the same value.

The publish job runs in the GitHub environment named by `crates-environment`;
that exact environment must be registered in the crate's Trusted Publisher
config on crates.io (Settings → Trusted Publishers).

## Self-hosted runner hosts

### `runners/cleanup/`

Keeps a runner host from filling its disk: `make dry-run`, then `make install`
on the host (systemd timers on Linux, the runner user's crontab on macOS).
`sh test.sh` checks it against a fake runner; the self-test runs it on Linux
and macOS.

One rule matters if you write your own: never delete single files by age inside
`registry/src` or a target dir. cargo unpacks crates with a 2006 mtime, so
`find -mtime +30 -delete` empties a crate fetched a minute ago and leaves its
`.cargo-ok` marker, and every later build fails with `failed to find <crate> in
path source`. Remove the whole directory; the script also repairs crates that
were already emptied.

## Adding a shared crate or skill

Open a branch + PR here like in any repository. Crates under `crates/` get
their own directory with a `Cargo.toml` that can be consumed by path or
published from here; skills under `skills/` are plain directories an agent
can copy or link into its skill path.
