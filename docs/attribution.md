# Third-party materials and brand rights

The repository owner has confirmed the original source and existing icon are authorized for this project. The MIT license covers original source and associated documentation. The World Wallet name, app icon, logos and promotional artwork are reserved to their respective owners. Project screenshots may be used to describe or link to World Wallet. Brand files and screenshots carry the same terms when distributed in release archives.

- The app uses system SwiftUI fonts and symbols through Apple's SDK. It ships no standalone font files, SF Symbols font files, or third-party Swift packages. Apple materials remain subject to Apple's terms.
- `CurrencyCatalog.swift` is an app-side selection of ISO 4217 currency identifiers, minor units and fallback names. The source is the [SIX maintenance agency list](https://www.six-group.com/en/products-services/financial-information/data-standards.html). The source document and underlying third-party rights remain with their respective owners.
- Daily blended reference rates come from [Frankfurter v2](https://frankfurter.dev/). The fallback [Exchange API](https://github.com/fawazahmed0/exchange-api) publishes its project under [CC0 1.0](https://github.com/fawazahmed0/exchange-api/blob/main/LICENSE). Runtime quotes and service rights are outside this repository’s MIT license. The isolated simulator showcase uses invented sample rates.
- GitHub Actions and FFmpeg run as build tools under their own licenses. The IPA contains neither.
