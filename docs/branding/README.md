# World Wallet visual assets

The artwork uses the existing Meridian app icon, forest and mint colors from the SwiftUI design system, and original simulator captures where a screen is shown. [Brand terms](../attribution.md)

| File | Purpose |
| --- | --- |
| [banner.png](banner.png) | README banner |
| [logo.png](logo.png) | Original 1024 × 1024 app icon |
| [social-preview.png](social-preview.png) | 1280 × 640 GitHub Social Preview |

Upload the social preview in **Settings → General → Social preview → Edit → Upload an image**. [GitHub instructions](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/customizing-your-repositorys-social-media-preview)

Run `python Scripts/compose_branding.py` with Pillow and a complete screenshot set to regenerate the artwork. `--identity-only` regenerates the logo, banner and social preview.
