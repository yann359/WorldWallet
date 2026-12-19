<p align="center"><img src="docs/branding/banner.png" alt="World Wallet, your money, your currencies, one wallet"></p>

[简体中文](README.zh-CN.md)

[![Swift](https://img.shields.io/badge/Swift-native-F05138)](https://www.swift.org/)
[![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-0D6552)](https://developer.apple.com/swiftui/)
[![iOS](https://img.shields.io/badge/iOS-17%2B-173832)](docs/installation/README.md)
[![GitHub Release](https://img.shields.io/github/v/release/yann359/WorldWallet)](https://github.com/yann359/WorldWallet/releases/latest)
[![iOS CI](https://github.com/yann359/WorldWallet/actions/workflows/ios.yml/badge.svg)](https://github.com/yann359/WorldWallet/actions/workflows/ios.yml)
[![License](https://img.shields.io/badge/license-MIT-0D6552)](LICENSE)
[![GitHub Stars](https://img.shields.io/github/stars/yann359/WorldWallet)](https://github.com/yann359/WorldWallet)
[![GitHub Downloads](https://img.shields.io/github/downloads/yann359/WorldWallet/total)](https://github.com/yann359/WorldWallet/releases)

<img align="right" width="92" src="docs/branding/logo.png" alt="World Wallet app icon">

# World Wallet

A native SwiftUI personal ledger for your money across currencies. Manage wallets, record everyday transactions and check reference exchange rates on iPhone.

[Download the latest IPA](https://github.com/yann359/WorldWallet/releases/latest) · [Sign and install on iPhone](docs/installation/README.md) · [Report an issue](https://github.com/yann359/WorldWallet/issues/new/choose)

## What you can do

| Area | Features |
| --- | --- |
| Wallets | Track opening balances and current values, customize and reorder wallets, view net assets and currency allocation, and hide amounts. |
| Currency exchange | Convert between 155 fiat codes in either direction. Enter an amount or swap currencies for an immediate result from the on-device cache. Frankfurter v2 and Exchange API supply dated reference rates. [Coverage and offline use](docs/exchange.md) |
| [Transactions](docs/dashboard.md) | Review daily totals by currency, accounts and transfers. Search and filter the list, overview and table together, explore trends, categories and wallet flows, and export CSV, Excel or PDF on device. |
| [Backup & Restore](docs/backup.md) | Daily local copies, encrypted file export, per-wallet reconciliation and recovery from a failed launch. |
| Settings | Choose a base currency, English or Simplified Chinese, light or dark appearance and haptics. Clear local data after confirmation. |
| Recurring investments | Schedule local contributions between existing wallets. Review pending entries, retry missing inputs and reconcile actual fees. |
| Fees | Fixed, percentage, mixed and whole-amount tiers, limits, rounding and a separate paying wallet. The actual fee takes priority. |
| Calculator | Evaluate Decimal expressions in Transactions, copy the result, reuse history or prefill an entry. |

World Wallet records personal finances locally. A recurring plan must be enabled by the user. [Plans, fees and calculator guide](docs/planned-entries.md) · [Privacy](PRIVACY.md).

## Screens and motion

These images and clips show World Wallet running on an iPhone simulator with fictional balances, transactions and reference rates.

| Wallet · Light | Wallet · Dark | Currency exchange |
| --- | --- | --- |
| <img src="docs/screenshots/en-US/light/02-wallet-home.png" width="230" alt="Wallet home in light mode"> | <img src="docs/screenshots/en-US/dark/02-wallet-home.png" width="230" alt="Wallet home in dark mode"> | <img src="docs/screenshots/en-US/light/07-exchange.png" width="230" alt="Currency converter"> |

<p align="center"><img src="docs/previews/preview.gif" width="250" alt="A recording of the wallet switching amount visibility and expanding a wallet"></p>

**Transactions · List, overview and table (Chinese interface)**

<img src="docs/screenshots/zh-CN/light/09-cash-flow.png" width="210" alt="Entries grouped by day"> <img src="docs/screenshots/zh-CN/light/18-dashboard.png" width="210" alt="Overview"> <img src="docs/screenshots/zh-CN/light/19-statement.png" width="210" alt="Scrollable table">

**Calculator · Fee rules · Recurring plan**

<img src="docs/screenshots/en-US/light/14-calculator.png" width="210" alt="Calculator"> <img src="docs/screenshots/en-US/light/15-fee-rule.png" width="210" alt="Editable fee rule"> <img src="docs/screenshots/en-US/light/16-recurring-plan.png" width="210" alt="Recurring investment settings">

[Full screenshot gallery](docs/screenshots/) · [v0.5.0 videos](docs/previews/)

## Install on iPhone

The Xcode source in this release line is **v0.7.0**. The live badge and latest release link show the current public version. **iOS 17 or later** is required. Verify the SHA-256 file and sign the unsigned IPA with valid Apple signing credentials before installing on a physical iPhone.

Before switching devices, uninstalling or changing signatures, export an encrypted backup outside the app and keep its password separately. On earlier versions, preserve the existing installation and back up the device first.

Keep the original signing identity, bundle ID and app groups. If the system selects an unexpected storage location, World Wallet stops before opening that file. **Start a new ledger** creates a separate, empty ledger in private app storage only after confirmation. Existing entries and investment plans are not imported. If you need your previous records, keep the original app and check the storage location before continuing.

Wallet balances use the decimal keypad. Tap ± beside the active field for a negative opening balance. Quick entry and Quick expense ask iOS for numeric amounts. Open Settings → Quick entry to choose a preferred expense wallet and set up your Action Button. [Shortcuts guide](docs/shortcuts.md) · [Quick entry screenshot](docs/screenshots/en-US/light/17-quick-entry.png)

[Release history and per-version IPA links](CHANGELOG.md) · [Windows and macOS installation steps](docs/installation/README.md)

## Build and contribute

Open `WorldWallet.xcodeproj` on macOS with Xcode 16.4 or later and an installed iPhone simulator. Select the shared **WorldWallet** scheme, press **⌘R** to run and **⌘U** to test. The Swift 5 language-mode project uses native SwiftUI, SwiftData and Swift Charts. Ledger arithmetic uses Decimal. The app ships no third-party Swift packages.

[Architecture](docs/architecture/) · [Contributing](CONTRIBUTING.md) · [Roadmap](ROADMAP.md) · [Development status](PROJECT_STATUS.md)

GitHub Actions runs the simulator tests on pushes to main and pull requests. By default, version tags run the full automated tests, security and package checks, capture affected screens as needed and publish the unsigned IPA, SHA-256, manifest and release notes. Unchanged previews carry over. Full media generation requires an explicit full release request. [Release workflow and recovery](docs/releasing.md)

The original code and associated documentation are under the [MIT license](LICENSE). See [material attribution and brand rights](docs/attribution.md) and [private vulnerability reporting](SECURITY.md).
