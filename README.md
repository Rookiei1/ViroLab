# ViroLab

Interactive 3D Virology Lab & Microscopic Combat Game for iPhone (SwiftUI + SceneKit + StoreKit 2).

## Highlights

- **8 Distinct Procedural 3D Virus Models**: Influenza A, SARS-CoV-2, Bacteriophage T4, HIV-1, Adenovirus, Ebola Virus, Rabies Virus, and Hepatitis B Virus (HBV) — built natively in SceneKit with zero third-party dependencies.
- **360° Dissection Lab**: Tap any spike, capsid, matrix, or genome in 3D to highlight and inspect its biology and drug targets; drag the **Explode** slider, toggle **Cutaway X-Ray**, play **Lifecycle Animation**, or enter **3D Dissection Quiz**.
- **Two Real-Time Interactive Game Modes**:
  - **Invasion Simulation**: Steer the virus past neutralizing antibodies and dock onto the real host receptor.
  - **Immune Defense**: Fire neutralizing antibodies and unleash targeted antiviral/vaccine pulses to protect healthy cells.
- **Offline, Privacy-First & 9 Languages**: `en`, `zh-Hans`, `zh-Hant`, `ja`, `ko`, `ar`, `es`, `fr`, `de`.

## Build & Verify

```bash
python3 ci/validate_project.py
xcodegen generate --spec project.yml
```
