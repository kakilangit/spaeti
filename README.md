# spaeti
The neighborhood Spätkauf for your codebase. Grab a reusable workflow, a Rust crate, or an agent skill on your way to production.

## Layout

| Path | What lives here |
|---|---|
| `.github/workflows/reusable-*.yml` | Reusable workflows (`workflow_call`), consumed by other repositories |
| `.github/workflows/*.yml` (rest) | spaeti's own runners: release-please and the PR-title check |
| `crates/` | Shared Rust crates (workspace members or standalone) — nothing published yet |
| `skills/` | Shared AI agent skills — nothing here yet |

## Reusable workflows

Both are `workflow_call`-only: they run when a consumer's workflow calls them,
never on spaeti's own pushes. Versions are managed by release-please: merging
the release pull request tags `vX.Y.Z` and re-points the moving major tag
(`v1`) — pin consumers to the moving major tag (`@v0` while pre-1.0).

### `.github/workflows/reusable-rust-ci.yml`

Runs the house Rust gate as six explicit jobs — `cargo fmt --check`,
`cargo deny check`, `cargo clippy`, `cargo test` (one run per configured
feature set), `cargo test --doc`, and the examples. Every command is visible
in the Actions UI; nothing hides behind a Makefile target, and nothing ever
uses `--all-features` (crates with mutually exclusive features would break).

Feature selection is the caller's:

| Input | Meaning |
|---|---|
| `clippy-features` | `default`, `none` (`--no-default-features`), or a comma list |
| `test-feature-sets` | JSON array, one parallel test run per entry; `["default", "none", "serde,json"]` |
| `examples` | Space-separated example names to run; empty skips the job |

```yaml
jobs:
  ci:
    uses: kakilangit/spaeti/.github/workflows/reusable-rust-ci.yml@v0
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
    uses: kakilangit/spaeti/.github/workflows/reusable-rust-release.yml@v0
    with:
      toolchain: "1.100"
      packages: "crate-a crate-b"          # space-separated, in publish order; empty = root crate
      crates-environment: "release"        # must match the environment in the crate's Trusted Publisher config
      npm-package: ""                      # empty = skip npm
      npm-crate-path: ""                   # the wasm crate directory, when publishing to npm
      clippy-features: "default"
      test-feature-sets: '["default"]'
    secrets: inherit                       # NPM_TOKEN, when publishing to npm
    permissions:
      contents: write                      # the GitHub Release
      id-token: write                      # crates.io Trusted Publishing
```

The publish job runs in the GitHub environment named by `crates-environment`;
that exact environment must be registered in the crate's Trusted Publisher
config on crates.io (Settings → Trusted Publishers).

## Adding a shared crate or skill

Open a branch + PR here like in any repository. Crates under `crates/` get
their own directory with a `Cargo.toml` that can be consumed by path or
published from here; skills under `skills/` are plain directories an agent
can copy or link into its skill path.
