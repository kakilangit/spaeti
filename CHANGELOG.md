# Changelog

## [0.15.0](https://github.com/kakilangit/spaeti/compare/v0.14.0...v0.15.0) (2026-12-29)


### Features

* **ci:** add a reusable JDK CI workflow ([#56](https://github.com/kakilangit/spaeti/issues/56)) ([723dfb4](https://github.com/kakilangit/spaeti/commit/723dfb407bc7d76cb5f0d3552c4a2d49c8a29acbf32a6eb51d8fa056d26a27e7))

## [0.14.0](https://github.com/kakilangit/spaeti/compare/v0.13.4...v0.14.0) (2026-12-13)


### Features

* **release:** build some artifacts first and let later builds fetch them ([#54](https://github.com/kakilangit/spaeti/issues/54)) ([76f5532](https://github.com/kakilangit/spaeti/commit/76f55321d42bbb15b45b19ed12ad5d59f560c01c3aa65f6be404e316dd972e1e))

## [0.13.4](https://github.com/kakilangit/spaeti/compare/v0.13.3...v0.13.4) (2026-12-12)


### Bug Fixes

* **release:** let an app repository release without id-token or packages permission ([#52](https://github.com/kakilangit/spaeti/issues/52)) ([16d9499](https://github.com/kakilangit/spaeti/commit/16d9499572dfa2183f50444d2b60b6bc0e716933b74bd1983119bb007802225b))

## [0.13.3](https://github.com/kakilangit/spaeti/compare/v0.13.2...v0.13.3) (2026-12-12)


### Bug Fixes

* **runners:** add a runner disk cleaner that never half-deletes a crate ([#50](https://github.com/kakilangit/spaeti/issues/50)) ([0f328c4](https://github.com/kakilangit/spaeti/commit/0f328c41b802ce9fca20d27b0e22f8238879a51c1fdeeae7688ea7e8c140cc6e))

## [0.13.2](https://github.com/kakilangit/spaeti/compare/v0.13.1...v0.13.2) (2026-12-11)


### Security

* **workflows:** pin the shared actions by commit SHA ([#47](https://github.com/kakilangit/spaeti/issues/47)) ([0e1a146](https://github.com/kakilangit/spaeti/commit/0e1a146035af8832c25fdcf910d453cae47f23af242f77c6fc298e4a05ba8fa2))

## [0.13.1](https://github.com/kakilangit/spaeti/compare/v0.13.0...v0.13.1) (2026-12-11)


### Bug Fixes

* **images:** hand the run's token to the build entries as GITHUB_TOKEN ([#45](https://github.com/kakilangit/spaeti/issues/45)) ([760556e](https://github.com/kakilangit/spaeti/commit/760556e475f83b45464094c7b2e8cd259c02174b84982fe2c4f1f01903cc78a7))

## [0.13.0](https://github.com/kakilangit/spaeti/compare/v0.12.0...v0.13.0) (2026-12-11)


### Features

* **images:** container image builds for main pushes and version tags ([#43](https://github.com/kakilangit/spaeti/issues/43)) ([cf05e90](https://github.com/kakilangit/spaeti/commit/cf05e9096eda4ba63b9461135c383ab9c0af629519e54dcb40c631089425af3a))

## [0.12.0](https://github.com/kakilangit/spaeti/compare/v0.11.0...v0.12.0) (2026-12-11)


### Features

* **release:** container releases, one manifest merge per image ([#41](https://github.com/kakilangit/spaeti/issues/41)) ([be1348c](https://github.com/kakilangit/spaeti/commit/be1348ca1a66bfb459809cf707b1d2c0d480c4f7289ea0aa74d9b3700f7459d5))

## [0.11.0](https://github.com/kakilangit/spaeti/compare/v0.10.0...v0.11.0) (2026-12-11)


### Features

* **release:** name the release with the caller's release-title ([#40](https://github.com/kakilangit/spaeti/issues/40)) ([e712590](https://github.com/kakilangit/spaeti/commit/e7125905731647b2947b9155888f5e161819744dca59f9ee04d8360219c683f7))
* **release:** put the caller's signing secrets in artifact runs ([#38](https://github.com/kakilangit/spaeti/issues/38)) ([76e63b0](https://github.com/kakilangit/spaeti/commit/76e63b0ee0a594293325f05cae9378ee00bcdc00b4af737e0bd5a7ed20eeea70))

## [0.10.0](https://github.com/kakilangit/spaeti/compare/v0.9.0...v0.10.0) (2026-12-11)


### ⚠ BREAKING CHANGES

* **release:** binary-asset releases, Trusted Publishing only ([#36](https://github.com/kakilangit/spaeti/issues/36))

### Features

* **release:** binary-asset releases, Trusted Publishing only ([#36](https://github.com/kakilangit/spaeti/issues/36)) ([53904d3](https://github.com/kakilangit/spaeti/commit/53904d3660ff76c404f796f4de0190250febc5878c971249a4217d02fc08363c))

## [0.9.0](https://github.com/kakilangit/spaeti/compare/v0.8.1...v0.9.0) (2026-12-11)


### ⚠ BREAKING CHANGES

* **workflows:** no house gate, the repository's gate is required ([#34](https://github.com/kakilangit/spaeti/issues/34))

### Features

* **workflows:** no house gate, the repository's gate is required ([#34](https://github.com/kakilangit/spaeti/issues/34)) ([dbf8b41](https://github.com/kakilangit/spaeti/commit/dbf8b414170f646db48fb4a2d5ce6e1374295b5eb709eb77852cdcfe8ac37ad9))

## [0.8.1](https://github.com/kakilangit/spaeti/compare/v0.8.0...v0.8.1) (2026-12-11)


### Bug Fixes

* **workflows:** the gate job installs clippy and rustfmt ([#32](https://github.com/kakilangit/spaeti/issues/32)) ([7044747](https://github.com/kakilangit/spaeti/commit/7044747dfb18d8a69bc00094b58bd539a7b048ed5f4ac281831dfb1436ba37ca))

## [0.8.0](https://github.com/kakilangit/spaeti/compare/v0.7.2...v0.8.0) (2026-12-11)


### Features

* **workflows:** a gate as data for the reusable CI and release ([#30](https://github.com/kakilangit/spaeti/issues/30)) ([a1768bb](https://github.com/kakilangit/spaeti/commit/a1768bb54d363bc3963e34f98666e5f9034f7bb870098119dfe4345413d9b14a))

## [0.7.2](https://github.com/kakilangit/spaeti/compare/v0.7.1...v0.7.2) (2026-12-11)


### Bug Fixes

* **release:** publish to crates.io even when the GitHub release already exists ([#28](https://github.com/kakilangit/spaeti/issues/28)) ([39935c3](https://github.com/kakilangit/spaeti/commit/39935c349d5d045bed3b3951e1d8a0c6e98cf17a22c844f86185d2db6e12d155))

## [0.7.1](https://github.com/kakilangit/spaeti/compare/v0.7.0...v0.7.1) (2026-12-11)


### Bug Fixes

* **release:** poll the registries instead of failing on the first look ([#26](https://github.com/kakilangit/spaeti/issues/26)) ([530e3ba](https://github.com/kakilangit/spaeti/commit/530e3ba6dce6ed06d58d1c7baa4448507d1083f90b10b30acb047759d28748cc))

## [0.7.0](https://github.com/kakilangit/spaeti/compare/v0.6.0...v0.7.0) (2026-12-11)


### Features

* **release:** npm job runs in the environment the Trusted Publisher names ([#24](https://github.com/kakilangit/spaeti/issues/24)) ([49b3c80](https://github.com/kakilangit/spaeti/commit/49b3c8092d11d7c7775a2385506b798ca4f7e8237f4ce0899ae5dea30177efe3))

## [0.6.0](https://github.com/kakilangit/spaeti/compare/v0.5.2...v0.6.0) (2026-12-11)


### Features

* **release:** npm publish via Trusted Publishing (OIDC), token path kept as an option ([#22](https://github.com/kakilangit/spaeti/issues/22)) ([1f56884](https://github.com/kakilangit/spaeti/commit/1f56884b6c6e51143102f4575e899e7450a2653dbd33e2b10f1050469aaef316))

## [0.5.2](https://github.com/kakilangit/spaeti/compare/v0.5.1...v0.5.2) (2026-12-11)


### Bug Fixes

* **release:** ask the registry before asking for credentials ([#20](https://github.com/kakilangit/spaeti/issues/20)) ([3225e5a](https://github.com/kakilangit/spaeti/commit/3225e5ad91d96141d2e10833dbcb16388c1db647ecb909e11b16efede99b6de6))

## [0.5.1](https://github.com/kakilangit/spaeti/compare/v0.5.0...v0.5.1) (2026-12-11)


### Bug Fixes

* **release:** npm publish no longer waits on crates.io ([#17](https://github.com/kakilangit/spaeti/issues/17)) ([8e44369](https://github.com/kakilangit/spaeti/commit/8e44369eafe707ad2461942c9fc6e535a81ff612642391ec4aa2020a7455e5d1))
* **release:** strip the version comment before building registry URLs ([#19](https://github.com/kakilangit/spaeti/issues/19)) ([d7e03e1](https://github.com/kakilangit/spaeti/commit/d7e03e1c9d565da8ee3675f20ac4a37c71c1da6560b4d5303f6774597492df1c))

## [0.5.0](https://github.com/kakilangit/spaeti/compare/v0.4.0...v0.5.0) (2026-12-11)


### Features

* **workflows:** multi-platform runner matrix, binary/library lockfile policy ([#15](https://github.com/kakilangit/spaeti/issues/15)) ([f120f00](https://github.com/kakilangit/spaeti/commit/f120f00d90a4cc088f3fa3934c03c5780ac29dd4dd20efbdb5990bb1b2184bc5))

## [0.4.0](https://github.com/kakilangit/spaeti/compare/v0.3.0...v0.4.0) (2026-12-11)


### Features

* **workflows:** make the locked-fetch step opt-in (not every repo commits Cargo.lock) ([#13](https://github.com/kakilangit/spaeti/issues/13)) ([bd4e649](https://github.com/kakilangit/spaeti/commit/bd4e64911159a7a86a71f650b569eb8f19c7c6a99be908f5f1c3ea2f58c60b77))

## [0.3.0](https://github.com/kakilangit/spaeti/compare/v0.2.0...v0.3.0) (2026-12-11)


### Features

* **workflows:** configurable runners, cache off on self-hosted, fork guard, timeouts ([#11](https://github.com/kakilangit/spaeti/issues/11)) ([a63354c](https://github.com/kakilangit/spaeti/commit/a63354c7b3b1efaaac15ffcf3d945a56e4e7441aa3e6900e650d4c26ec941229))

## [0.2.0](https://github.com/kakilangit/spaeti/compare/v0.1.0...v0.2.0) (2026-12-11)


### Features

* **workflows:** explicit CI steps, caller-chosen feature sets, fix the major-tag push ([#9](https://github.com/kakilangit/spaeti/issues/9)) ([d6f3593](https://github.com/kakilangit/spaeti/commit/d6f35937575567dfd4aed6b6b5c0f4fb5d86975a76d428c7b21fa6bd6dbdab84))


### Bug Fixes

* **release:** derive the moving major tag from release tags ([#6](https://github.com/kakilangit/spaeti/issues/6)) ([5db081c](https://github.com/kakilangit/spaeti/commit/5db081c901187c2fb7d462366c0603e28c5406270899af1ed549433e9b11ceec))

## 0.1.0 (2026-12-11)


### Features

* reusable rust-ci and rust-release workflows, crates and skills layout ([#1](https://github.com/kakilangit/spaeti/issues/1)) ([a396c46](https://github.com/kakilangit/spaeti/commit/a396c4650d6a95e1b7dbfcd14b9df2c7aea50cf88f15b213c1411bc5f509a128))
