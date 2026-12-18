# Pixel Planet Generator asset export

Source: https://github.com/Deep-Fold/PixelPlanets
Upstream commit: 8ec6ee305527946ae415f4e7875587c974add273
Author: Deep-Fold. MIT license is retained in LICENSE.
Product page: https://deep-fold.itch.io/pixel-planet-generator

Only the LandMasses and DryTerran scenes and dependencies are vendored, unchanged.
`export.gd` supplies deterministic seeds, custom palettes, 1024×1024 transparent
viewports and fixed rotation time. It exports static PNGs; no AI image generation.
The nested project is excluded from the game's import/export by `.gdignore`.

From the repository root, with a graphics display available:

```sh
godot --headless --path tools/pixel_planets --editor --quit
godot --path tools/pixel_planets --script export.gd -- "$PWD/02 sprite/planets"
```

Terra uses LandMasses, seed 314, water/vegetation/cloud palette.
Aurelia uses DryTerran, seed 728, golden ochre palette.
The generated PNGs are runtime assets; the generator is not needed to play.
