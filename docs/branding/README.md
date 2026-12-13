# World Wallet visual assets

The artwork uses the existing Meridian app icon, forest and mint colors from the SwiftUI design system, and original simulator captures where a screen is shown. [Brand terms](../attribution.md)

| File | Purpose |
| --- | --- |
| [banner.png](banner.png) | README banner |
| [logo.png](logo.png) | Original 1024 × 1024 app icon |
| [social-preview.png](social-preview.png) | 1280 × 640 GitHub Social Preview |
| [features.png](features.png) | Wallets, exchange and transactions |
| [light-dark.png](light-dark.png) | Light and dark appearance |
| [wallets.png](wallets.png) | Multi-currency wallets and asset allocation |
| [exchange.png](exchange.png) | Currency conversion and picker |
| [ledger.png](ledger.png) | Recurring entries and calculator |
| [social-cover.png](social-cover.png) | General social post cover |

Upload the social preview in **Settings → General → Social preview → Edit → Upload an image**. [GitHub instructions](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/customizing-your-repositorys-social-media-preview)

Run `python Scripts/compose_branding.py` with Pillow and a complete screenshot set to regenerate the artwork. `--identity-only` regenerates the logo, banner and social preview.

The [v0.5.0 capture](https://github.com/yann359/WorldWallet/actions/runs/49060132277) supplies the exchange, features, social cover, wallet and light/dark artwork. The original identity assets and ledger panel remain unchanged.

The v0.4.1 keyboard update retains the existing repository artwork. The v0.4.0 repository artwork uses the verified simulator gallery. The release archive regenerates the artwork from the tagged commit. [Capture source](https://github.com/yann359/WorldWallet/actions/runs/48709724528)
