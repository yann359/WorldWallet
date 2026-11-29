# Contributing

Read [AGENTS.md](AGENTS.md) and [PROJECT_STATUS.md](PROJECT_STATUS.md) before changing the app. Open an [issue](https://github.com/yann359/WorldWallet/issues/new/choose) for larger changes so the scope and expected data behavior are clear.

1. Fork the repository, then create a branch from `main`.
2. Make the smallest change that solves the issue. Keep SwiftUI design and data compatibility in scope.
3. Run the WorldWallet scheme on an iPhone simulator and include relevant test results. Keep changes to financial inputs and migrations covered by tests using synthetic data.
4. Update relevant docs and submit a PR with a summary and test evidence. Include screenshots for UI changes after checking them for private information.

Ordinary PRs use read-only CI. The [release guide](docs/releasing.md) covers release preparation and publication. By contributing original source or documentation, you agree it can be distributed under the [MIT license](LICENSE).
