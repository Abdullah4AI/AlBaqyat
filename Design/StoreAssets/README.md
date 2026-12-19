# AlBaqyat App Store brand artwork

Editable original Arabic/English artwork for the dedicated Header and Search Results placements. This extends the repository's own Icon Composer logo: eleven ivory beads, a sage/ivory shoot and a gold continuity bead. The original icon layers were inspected before design and copied byte-for-byte into `Layers/`; no application asset was changed.

## Editing and rendering

- `identity.json`: exact localized names, palette, type sizes, placements and official template safe bounds.
- `Layers/*.svg`: editable original vector shapes, identical to `App/Resources/AppIcon.icon/Assets/*.svg`.
- `render.swift`: native Core Graphics renderer. Core Text shapes the Arabic/English names using installed system fonts, then converts glyphs to paths for crisp output.
- `Compositions/*.svg`: four full-size editable vector compositions. Wordmarks are outlined to remain portable; change the name in `identity.json` and rerender to edit its text. No font files are packaged.

Run from the repository root on this Mac:

```sh
xcrun swift -module-cache-path /tmp/baqyat-store-art-module-cache Design/StoreAssets/render.swift
```

This renders the PNGs and manifest into `analysis/store-screenshots/creative/` and regenerates the outlined SVG compositions. It is a standalone artwork script, not an app or simulator build.

## Composition

One opaque teal/ivory palette works as a self-contained brand image in either surrounding store appearance. The header uses an Arabic right-hand emblem / English left-hand emblem with a single-line name. Search uses a centered emblem above the name. Quiet edge linework is derived from the same growth layer and can crop safely.

The only text is **الباقيات الصالحات** or **AlBaqyat AlSalehat**. No invented product UI, device mockups, religious text, screenshots, promotional claims, prices, endorsements or website addresses appear.

| Placement | Pixels | Official PSD Art Safe Area: left, top, right, bottom |
|---|---|---|
| Header | 3840×1646 | 1097, 493, 2743, 1154 |
| Search Results | 3840×2560 | 836, 765, 3004, 1795 |

The measured union of every logo shape and wordmark outline stays inside the relevant safe area; the renderer asserts this before exporting. Bounds came from the official PSD layers inspected by `adaptive_plan`, not guessed padding. [Apple header template](https://devimages-cdn.apple.com/design/resources/download/app-store/creative_assets-product_page_header_template-static.psd), [Apple search template](https://devimages-cdn.apple.com/design/resources/download/app-store/creative_assets-search_results_template-static.psd). These design guides do not replace final device/crop previews in App Store Connect.

PNG export uses sRGB, 8-bit RGB and no alpha. The four outputs were visually checked for complete names, Arabic shaping, logo integrity and cropping. Hashes and measured bounds are recorded in [manifest.json](../../analysis/store-screenshots/creative/manifest.json), with independent file/channel checks in [verification.json](../../analysis/store-screenshots/creative/verification.json).

Only one image per locale/placement was produced because the inspected account provides no separate appearance upload fields. No App Store Connect upload, review submission, publication or application change was performed by this design task.
