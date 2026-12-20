# Changelog

## Unreleased

## 0.1.0 (2026-12-20)

First public release.

- `Ingredients` registry with stack sizes, tags and icons
- `Inventory` slot containers: stacking, chest-style move/merge/swap, shift-click quick move, safe serialize/deserialize
- `Recipes` with stations, all-or-nothing consumption and missing-ingredient reports
- `Cooking.Steps` with Tap, Hold, Sequence and Amount mechanics, plus `Steps.register` for custom kinds
- `Cooking.CookSession` step-by-step cooking with timeouts and an injectable clock
- `Cooking.Scoring` grades, reward multipliers and judge panels
- `Match.CookOff` head-to-head battle flow
- `Progression` levels and prestige
- `Anim.AnimKit` easing, splines, CFrame tracks and pose helpers
- `Server.KitchenService` server-authoritative stations over remotes
- BasicKitchen example and TestEZ specs
