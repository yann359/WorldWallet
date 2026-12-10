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

v0.3.0 uses the same banner, icon and social preview as v0.2.0 (byte-identical). Screen-based artwork uses the v0.3.0 candidate captures. [Capture source](https://github.com/yann359/WorldWallet/actions/runs/48266087313)
