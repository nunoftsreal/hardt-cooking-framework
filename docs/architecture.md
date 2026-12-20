# Architecture

```
src/
  init.luau              exports everything below
  Ingredients.luau       registry (shared)
  Inventory.luau         slot containers (shared, plain data)
  Recipes.luau           recipe registry and ingredient checks (shared)
  Progression.luau       levels and prestige (shared, plain data)
  Cooking/
    Steps.luau           step kinds and their scorers (pure)
    CookSession.luau     one cook, step by step (injectable clock)
    Scoring.luau         grades, rewards, judge panels (pure)
  Match/
    CookOff.luau         head-to-head battle state machine (injectable clock)
  Anim/
    AnimKit.luau         easing, splines, pose helpers
  Server/
    KitchenService.luau  remotes and checks (server only, loaded lazily)
```

## Design choices

**Plain data over objects.** Inventories and progression are tables you can put straight into a DataStore. There are no hidden references to Instances, so saving is `serialize` and loading is `deserialize`/`sanitize`.

**Injectable clocks.** `CookSession` and `CookOff` take a `clock` function. In a game it's `os.clock`; in tests it's a variable you move forward, so timeouts and phases are tested exactly, without waiting.

**Lazy server module.** `Server.KitchenService` is only required when you first index it, so requiring the framework on the client never touches server-only APIs.

## Security model

Treat everything from a client as a claim, not a fact.

| Threat | How the framework handles it |
|---|---|
| Client claims a perfect score | Clients send raw input (`held`, `at`, `pressed`); the server scores it with the same pure functions |
| Cooking without ingredients | `Recipes.consume` runs on the server and is all-or-nothing |
| Cooking from across the map | `KitchenService` checks distance to a tagged station at start and on every submit |
| Spamming submits | A minimum interval between submits per player (`minSubmitInterval`) |
| Starting a cook and leaving it | Steps time out to a score of 0 (`stepTimeout`), and sessions are dropped when the player leaves |
| Garbage or wrong-type input | Scorers are wrapped in `pcall` and return 0 for anything malformed |
| Edited or outdated saves | `Inventory.deserialize` and `Progression.sanitize` drop unknown items and clamp values |

What it doesn't do for you: rate-limit your own remotes, validate purchases (use `MarketplaceService.ProcessReceipt`), or save data. Those stay in your game's code.
