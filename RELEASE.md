# ViroLab Release Guide

Single-target iPhone application (`ViroLab.xcodeproj` / scheme `ViroLab`):

- **Display Name**: `ViroLab`（简体中文：`微毒实验室`）
- **Bundle ID**: `com.rookiei1.virolab` (Developer ID `CJD7NU7VJU`, `IN_APP_PURCHASE` enabled via run `52753552359`)
- **SKU**: `virolab-iphone-001`
- **Apple Team ID**: `NGV55K28X8`
- **In-App Purchase (StoreKit 2 Non-Consumable)**: `com.rookiei1.virolab.pro` (Full Atlas Unlock)
- **Pricing & Distribution**: Free download (3 viruses free) + one-time buy-out unlock, global distribution excluding China mainland (`CHN`)
- **Localization**: Native 9 languages (`en`, `zh-Hans`, `zh-Hant`, `ja`, `ko`, `ar` RTL, `es`, `fr`, `de`)
- **Support & Privacy URLs**: `https://kuris.cloud/virolab/` & `https://kuris.cloud/virolab/privacy.html` (`support@kuris.cloud`)
- **Public Code Repo**: `https://github.com/Rookiei1/ViroLab`
- **Zero-Extra-Secrets TestFlight Bridge**: `Rookiei1/pocketsky` → `.github/workflows/publish-virolab.yml` (reuses existing 7 Secrets & `Rookiei1/nofap-signing` `signing-assets-v2` cert `WUS3HDT696`)
