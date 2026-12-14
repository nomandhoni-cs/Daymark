# Logo candidates: ip-as-logo workflow

Product: **Daymark** (`com.nomandhoni.daymark`): a native macOS countdown
utility. Brand promise: *Time, made friendly.*

**Generation note:** AI image generation was attempted via the configured
provider but blocked (provider requires opt-in to training-on-request-data),
so the six candidates were authored directly as SVG (same ip-as-logo spec:
exactly 3 semantic colours, 4–7 large shapes, corner emergence, readable at
32×32) and rasterised with `qlmanage`. Every candidate is preserved as-is.

## Batch (2 per direction)

| Label | Direction | Corner | Character colours | Background |
|---|---|---|---|---|
| A1 (`A1.png`) | Hourglass buddy: time made friendly | lower-left | deep indigo `#3B3FA6`, warm amber `#F5A623` | muted periwinkle `#AEB8E8` |
| A2 (`A2.png`) | Hourglass buddy | lower-right | deep indigo, warm amber | muted periwinkle |
| B1 (`B1.png`) | Alarm-bell chick: gentle deadline ring | lower-left | warm amber, deep indigo | muted periwinkle |
| B2 (`B2.png`) | Alarm-bell chick | lower-right | deep indigo, warm amber | muted periwinkle |
| C1 (`C1.png`) | Calendar pup: trusted dates | lower-left | deep indigo, warm amber | muted periwinkle |
| C2 (`C2.png`) | Calendar pup | lower-right | warm amber, deep indigo | muted periwinkle |

## Selected winner

**A1: Hourglass buddy.** The hourglass silhouette says “countdown” instantly
at 32×32 without detail, and the indigo/amber pairing carries into the app's
brand palette (`Shared/Brand.swift`: `Brand.indigo`, `Brand.amber`,
`Brand.periwinkle`). Final centred icon: `AppIcon-1024.svg` → the shipped
`AppIcon.appiconset` in `App/Assets.xcassets`.

## Final icon (supersedes the candidates above)

The user generated fresh artwork from `IconGenerationPrompt.md`
(`Daymark-icon-source-2.jpeg`). It was traced with VTracer into three
separate SVG layers (navy body, amber caps and sand, amber face marks),
sampled colours: background `#7F90A8`, body `#1E2642`, amber `#E3973C`.
The layers ship in `AppIcon.icon/` (Icon Composer bundle) and compile via
`actool` to a Liquid Glass `Assets.car` plus an `.icns` fallback. The
earlier flat icon set is kept in `previous-flat-icon/`.
