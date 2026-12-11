# spaeti
The neighborhood Spätkauf for your codebase. Grab a reusable workflow, a Rust crate, or an agent skill on your way to production.

## Layout

| Path | What lives here |
|---|---|
| `.github/workflows/reusable-*.yml` | Reusable workflows (`workflow_call`), consumed by other repositories |
| `.github/workflows/*.yml` (rest) | spaeti's own runners: release-please, the PR-title check, and the self-test that calls our own reusable CI with a data gate |
| `crates/` | Shared Rust crates (workspace members or standalone) — nothing published yet |
| `skills/` | Shared AI agent skills — nothing here yet |

## Reusable workflows

Both are `workflow_call`-only: they run when a consumer's workflow calls them,
never on spaeti's own pushes. Versions are managed by release-please: merging
the release pull request tags `vX.Y.Z`. Consumers pin the exact tag
(`@v0.1.0`) and bump it deliberately — no moving major tag.

### `.github/workflows/reusable-rust-ci.yml`

Runs the house Rust gate as six explicit jobs — `cargo fmt --check`,
`cargo deny check`, `cargo clippy`, `cargo test` (one run per configured
feature set), `cargo test --doc`, and the examples. Every command is visible
in the Actions UI; nothing hides behind a Makefile target, and nothing ever
uses `--all-features` (crates with mutually exclusive features would break).

That is the default, and it is one of two shapes. A repository whose gate the
house jobs cannot spell — a second feature set that needs `-p`, an example per
feature combination, a `make ci` that already is the gate — passes its own
commands as data instead. Same file, same plumbing, no new input: see
[A gate is data](#a-gate-is-data) below.

Feature selection is the caller's:

| Input | Meaning |
|---|---|
| `runners` | JSON array of platforms: `[{"name":"ubuntu","labels":["ubuntu-latest"]},{"name":"macos","labels":["macos-latest"]}]` — one matrix entry each |
| `crate-kind` | `binary` commits Cargo.lock and builds `--locked`; `library` (default) ignores the lockfile and never passes it |
| `use-cache` | `true` on GitHub-hosted runners; `false` on self-hosted (they keep cargo home and target) |
| `trusted-only` | `true` on self-hosted runners: skip pull requests from forks |
| `timeout-minutes` | Per-job timeout, so a wedged step fails instead of queueing forever |
| `clippy-features` | `default`, `none` (`--no-default-features`), or a comma list |
| `test-feature-sets` | JSON array, one parallel test run per entry; `["default", "none", "serde,json"]` |
| `examples` | Space-separated example names to run; empty skips the job |
| `gate` | JSON array of the caller's own gate steps, one job each: `[{"name":"make ci","run":"make fetch && make ci"}]`. Empty (the default) runs the six house jobs above |

### A gate is data

When the house jobs cannot spell a repository's gate, pass it in `gate`. Each
entry is one job, named after `name`, run on every platform in `runners`, with
the same checkout, toolchain, cache, fork guard and timeout the house jobs get.
An entry is `{"name": ..., "run": ...}`, plus an optional `"directory"`
(relative to the repository root) for a workspace in a subdirectory.

A repository whose gate is its Makefile asks for exactly that:

```yaml
jobs:
  ci:
    uses: kakilangit/spaeti/.github/workflows/reusable-rust-ci.yml@v0.8.0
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
      crate-kind: library          # Cargo.lock is ignored here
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

This repository tests that plumbing on itself, with a placeholder gate in
`.github/workflows/self-test.yml` — two plain entries and a `cargo clippy
--version` one, which is what caught the missing component on 2026-12-11. The
house cargo path needs a Rust workspace and is exercised by the first consumer
instead.

### Multi-platform

One call, several platforms. Every step runs `shell: bash` (present on the
Linux, macOS and Windows GitHub-hosted images), so the same commands work
everywhere:

```yaml
jobs:
  ci:
    uses: kakilangit/spaeti/.github/workflows/reusable-rust-ci.yml@v0.4.0
    with:
      runners: |
        [
          {"name": "linux",   "labels": ["ubuntu-latest"]},
          {"name": "macos",   "labels": ["macos-latest"]},
          {"name": "windows", "labels": ["windows-latest"]}
        ]
      crate-kind: library     # binary ⇒ Cargo.lock committed, builds --locked
      toolchain: "1.100"
```

`test` multiplies platforms by feature sets — two platforms and two sets is
four jobs, all visible by name in the UI.

### Binaries and libraries

| `crate-kind` | Cargo.lock | Cargo commands |
|---|---|---|
| `binary` | committed by policy | `--locked` on clippy, test, doc and examples; `cargo fetch --locked` before the audit |
| `library` (default) | ignored (Cargo resolves per build) | never `--locked` |

### Self-hosted runners

A self-hosted runner carries its own rustup, cargo home and target dir, so the
GitHub cache only costs upload/download time there:

```yaml
jobs:
  ci:
    uses: kakilangit/spaeti/.github/workflows/reusable-rust-ci.yml@v0.2.0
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
    uses: kakilangit/spaeti/.github/workflows/reusable-rust-ci.yml@v0.1.0
    with:
      toolchain: "1.100"                    # the repo's pinned rust toolchain
      rustfmt-nightly: "nightly-2026-12-04" # when rustfmt.toml has unstable options
      clippy-features: "default"
      test-feature-sets: '["default"]'
      examples: "table"                      # or "" to skip
```

### `.github/workflows/reusable-rust-release.yml`

The tag-driven release flow: version consistency check, full CI, crates.io
publish via [Trusted Publishing](https://crates.io/docs/trusted-publishing)
(OIDC — no long-lived token), optional npm publish for a wasm crate, and the
GitHub Release.

```yaml
jobs:
  release:
    uses: kakilangit/spaeti/.github/workflows/reusable-rust-release.yml@v0.1.0
    with:
      toolchain: "1.100"
      packages: "crate-a crate-b"          # space-separated, in publish order; empty = root crate
      crates-environment: "release"        # must match the environment in the crate's Trusted Publisher config
      npm-package: ""                      # empty = skip npm
      npm-crate-path: ""                   # the wasm crate directory, when publishing to npm
      npm-auth: "oidc"                     # or "token" (legacy NPM_TOKEN)
      npm-environment: "release"           # must match the npm Trusted Publisher config
      clippy-features: "default"
      test-feature-sets: '["default"]'
    secrets: inherit                       # NPM_TOKEN, when publishing to npm
    permissions:
      contents: write                      # the GitHub Release
      id-token: write                      # crates.io Trusted Publishing
```

The pre-release gate and the publish are the caller's too, on the same terms as
the CI workflow:

| Input | Meaning |
|---|---|
| `gate` | JSON array of the caller's own pre-release gate steps, one job each, exactly as in the CI workflow. Empty (the default) runs the house gate: deny, fmt, clippy, the tests |
| `publish-command` | Command that publishes the crates, e.g. `make publish`, when the caller's own target owns the order and the feature set. Empty publishes `packages` one at a time and skips what the registry already has. Either way the registry preflight decides whether an OIDC token is requested, and the token reaches the command as `CARGO_REGISTRY_TOKEN` |

Exactly one of the house gate and `gate` runs; `publish` and `npm` wait for
whichever it was, so a skipped job never strands a release.

npm publishing defaults to **Trusted Publishing** (OIDC): register a Trusted
Publisher on npmjs.com (repository, workflow filename, environment, and
*allow direct `npm publish`* — staged publishing alone cannot finish a release
unattended), grant `id-token: write` — the job already does — and no
`NPM_TOKEN` is needed. npm generates provenance automatically. The environment
here and on npmjs.com must be the same value. Set `npm-auth: "token"` only for
accounts without Trusted Publishing.

The publish job runs in the GitHub environment named by `crates-environment`;
that exact environment must be registered in the crate's Trusted Publisher
config on crates.io (Settings → Trusted Publishers).

## Adding a shared crate or skill

Open a branch + PR here like in any repository. Crates under `crates/` get
their own directory with a `Cargo.toml` that can be consumed by path or
published from here; skills under `skills/` are plain directories an agent
can copy or link into its skill path.
