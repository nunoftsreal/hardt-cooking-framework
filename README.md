# HARDT Cooking Framework

Reusable Luau modules for building cooking games on Roblox: ingredients, fridges and hotbars, recipes, step-by-step cooking mechanics with server-side scoring, head-to-head cook-offs with a judge panel, and level/prestige progression.

It is the toolkit behind **Kuisines**, a cooking game in development by HARDT Studios, pulled out into a library so other developers don't have to rebuild the same systems from scratch.

> **Status: early (v0.1.0).** Core modules and TestEZ specs are in place; APIs may change before 1.0. Feedback and pull requests are welcome.

## Why

Most Roblox cooking games end up writing the same plumbing: an item registry, an inventory with stacking, a recipe check, a minigame per dish, and some way to stop exploiters from claiming perfect scores. This framework gives you those pieces as small, independent modules:

- **Plain data, pure logic.** Inventories, recipes, sessions and progression are plain tables and functions. They serialize straight into DataStores and run the same in tests, on the client and on the server.
- **Server-authoritative.** Clients play the mechanic and report what the player did (when they tapped, how long they held). The server scores it. A client can't send "quality = 1".
- **Each dish can feel different.** A recipe is a list of steps, and each step kind is its own mechanic: Tap, Hold, Sequence and Amount ship in the box, and you can register your own.
- **Use what you need.** Want only the inventory? Require only the inventory.

## What's inside

| Module | What it does |
|---|---|
| `Ingredients` | Registry of items with stack sizes, tags and icons |
| `Inventory` | Fixed-slot containers (fridge, pantry, hotbar) with stacking, chest-style click-to-move, shift-click quick move, and safe save/load |
| `Recipes` | Inputs, station, steps and output for each dish; all-or-nothing ingredient consumption |
| `Cooking.Steps` | Mechanic scoring: **Tap** (timing window), **Hold** (heat/sear to a target), **Sequence** (key order), **Amount** (pour/season to a line), plus your own |
| `Cooking.CookSession` | One player cooking one recipe, step by step, with timeouts that burn abandoned food |
| `Cooking.Scoring` | Grades (S to F), reward multipliers and judge panels with different tastes and strictness |
| `Match.CookOff` | A head-to-head battle: lobby, countdown, cooking, judging and results |
| `Progression` | Levels and Call of Duty-style prestige, shared across game modes |
| `Anim.AnimKit` | Easing, Catmull-Rom tracks, CFrame tracks and pose blending for smooth cooking motions and cutscene cameras |
| `Server.KitchenService` | Remotes, station range checks, ingredient consumption and rewards, wired together |

## Install

**Wally** (package publishing is on the roadmap; until then use Rojo or copy `src`)

```toml
[dependencies]
HardtCooking = "hardt-studios/hardt-cooking@0.1.0"
```

**Rojo / manual:** copy `src` into your project as a ModuleScript named `HardtCooking` (for example under `ReplicatedStorage`), or build a model with `rojo build default.project.json -o HardtCooking.rbxm` and insert it.

## Quick start

Define your content once, in a module both the server and client can require:

```lua
local Hardt = require(ReplicatedStorage.HardtCooking)

Hardt.Ingredients.defineAll({
	Eggs = { stack = 12 },
	Butter = { stack = 4 },
	Cheese = { stack = 16 },
	Omelette = { stack = 1 },
})

Hardt.Recipes.define("Omelette", {
	station = "Stove",
	inputs = { Eggs = 3, Butter = 1, Cheese = 1 },
	steps = {
		{ kind = "Sequence", label = "Whisk", keys = { "A", "D", "A", "D" } },
		{ kind = "Hold", label = "Cook", target = 3, tolerance = 0.5, weight = 2 },
		{ kind = "Tap", label = "Fold", window = { 0.4, 0.6 } },
	},
	xp = 25,
})
```

Start the kitchen on the server:

```lua
Hardt.Server.KitchenService.start({
	getInventory = function(player) return fridges[player] end,
	onCooked = function(player, result)
		print(player.Name, result.recipe, result.grade, result.xp)
	end,
})
```

Tag any Part or Model with `HardtStation` and give it a `Station` attribute (`"Stove"`). The client calls the `StartCook` and `SubmitStep` remotes; see [`examples/BasicKitchen`](examples/BasicKitchen) for a complete, minimal client.

### Using the pieces on their own

```lua
local fridge = Hardt.Inventory.new(27)
Hardt.Inventory.add(fridge, "Eggs", 6)
local hotbar = Hardt.Inventory.new(9)
Hardt.Inventory.quickMove(fridge, 1, hotbar)       -- shift-click
local save = Hardt.Inventory.serialize(fridge)     -- straight into a DataStore

local session = Hardt.Cooking.CookSession.new(Hardt.Recipes.get("Omelette"))
session:submit({ pressed = { "A", "D", "A", "D" }, took = 1.8 })
session:submit({ held = 3.1 })
session:submit({ at = 0.8 })
print(session:result().grade) --> "S"
```

## Run the example

```bash
aftman install          # rojo, wally, selene, stylua
wally install
rojo serve example.project.json
```

Connect from Studio with the Rojo plugin, add two Parts tagged `HardtStation` (Station = `Stove` and `Griddle`), press Play, walk up and press **F**.

## Tests

The specs in [`tests`](tests) use TestEZ:

```bash
wally install
rojo build test.project.json -o tests.rbxl
```

Open `tests.rbxl` and press Play (or run it with `run-in-roblox`); results print to the Output.

## Docs

- [Getting started](docs/getting-started.md)
- [Cooking steps and making your own](docs/cooking-steps.md)
- [Architecture and security model](docs/architecture.md)

## Roadmap

- [ ] More step kinds: Stir (circular input), Chop (rhythm), Flip (physics-timed)
- [ ] Freshness and spoilage for stored ingredients
- [ ] Customer orders and ticket queues for restaurant and food-truck games
- [ ] Matchmaking and ranked rating helpers for cook-offs
- [ ] Mobile and gamepad input adapters for every step kind
- [ ] Publish to the Wally registry
- [ ] Documentation site

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE) © 2026 HARDT Studios
