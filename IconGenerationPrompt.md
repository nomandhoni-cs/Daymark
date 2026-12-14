# Daymark icon generation prompt

Paste the block below into your image generator. Save the result to
`~/Downloads/Daymark-icon-source.png` and tell the assistant the file is ready.
The assistant will trace the artwork into separate layers and build a
Liquid Glass icon (Icon Composer `.icon` bundle, compiled with `actool`).

```text
Create one complete full-bleed 1:1 square image.
Background: fill the entire square with solid dusty periwinkle blue. Keep dusty periwinkle blue visible in every open area and in the corners not occupied by the character; the assigned emergence corner must be occupied by the character.
Subject: place one extremely simplified, cute, endearing hourglass buddy character on the background, reduced to one soft rounded continuous silhouette and one defining feature. The character is a rounded hourglass shape with blunt amber caps on top and bottom, a small mound of amber sand in its lower half, two simple amber eyes and one tiny amber smile.
Complexity: use only 4 to 7 large basic shapes and at most two broad internal color regions. Use two simple eyes and add one tiny mouth only when it helps the expression. Remove every nonessential line, outline, anatomical detail, texture, and decoration. Keep the character readable at 32 x 32.
Color behavior: use exactly three semantic colors in the complete image: exactly two character colors plus the background color. The character colors are deep indigo blue and warm amber, organized into broad purposeful masses, and reused for facial marks. Lower the background saturation slightly so it feels gently muted and restrained while remaining clearly chromatic, clean, and intentional rather than gray or muddy. Keep the character, facial marks, and background clearly separated. Treat any example palette as optional inspiration, never as an allowlist.
Composition: keep the character upright and emerging from the assigned lower-left, filling about 85 to 95 percent of the square so it remains visually dominant. Cropping at the bottom or assigned side is welcome when it strengthens the corner emergence. Preserve both paired identifying features. Never center or bottom-center the character.
Style: make simplification, cuteness, and lovable baby-like appeal the strongest qualities. Use large soft forms, compact proportions, thick rounded contours, and an ultra-clean graphic treatment. Prefer one clear shape over several explanatory details. Add an extremely, extremely subtle, almost imperceptible sense of depth through a barely-there neo-skeuomorphic treatment.
Finish: show only the character on the full-canvas background, with clean surfaces and normal square outer corners.
Constraints: Use no text or watermark. Add no borders, frames, cards, or presentation masks. Include one character only, with no extra subjects or scenery. Use no fragile lines, sharp tips, unnecessary outlines, tiny details, or decorative marks. Add no photorealistic material, dramatic bevel, glossy hotspot, deep occlusion, extrusion, strong three-dimensional rendering, or external cast shadow. Keep the background solid and uniform, with no texture, vignette, or lighting variation.
```

## Notes for the layer build

- Request the largest square size your generator offers (around 1536 x 1536). A 1254 x 1254 result is also fine.
- Flat solid shapes trace best. If your generator adds gradients or grain, tell the assistant and it will clean the shapes by colour first.
- Layers planned for Icon Composer, back to front: background fill (periwinkle), indigo hourglass body, amber caps and sand, amber face marks on a front glass layer.
- The finished icon ships as an `AppIcon.icon` bundle (icon.json plus SVG layers), compiled by Xcode's `actool`, with a flat fallback icon for macOS 15.
