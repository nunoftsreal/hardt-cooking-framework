# Getting started

This walks through adding a working stove to a new Roblox place.

## 1. Add the framework

Install with Wally (`HardtCooking = "hardt-studios/hardt-cooking@0.1.0"`) or copy `src` into `ReplicatedStorage` as a ModuleScript named `HardtCooking`.

## 2. Define ingredients and recipes

Create a ModuleScript in `ReplicatedStorage` (for example `Content`) that both the server and the client require. Defining content in one shared place means the client can show recipes and step prompts without asking the server.

```lua
local Hardt = require(game.ReplicatedStorage.HardtCooking)

Hardt.Ingredients.defineAll({
	Eggs = { name = "Eggs", stack = 12, tags = { "protein" } },
	Butter = { name = "Butter", stack = 4 },
	Omelette = { name = "Omelette", stack = 1 },
})

Hardt.Recipes.define("Omelette", {
	station = "Stove",
	inputs = { Eggs = 3, Butter = 1 },
	steps = {
		{ kind = "Sequence", label = "Whisk", keys = { "A", "D", "A", "D" } },
		{ kind = "Hold", label = "Cook", target = 3, tolerance = 0.5 },
	},
	xp = 25,
	cash = 8,
})

return Hardt
```

- `stack` is how many units fit in one inventory slot.
- `station` must match the `Station` attribute on the stove. Use `"Any"` for dishes that can be made anywhere.
- `output` defaults to `{ id = recipeId, count = 1 }`, so define an ingredient with the same id as the dish.
- `weight` on a step makes it count more toward the final grade.

## 3. Give players somewhere to keep food

```lua
local fridge = Hardt.Inventory.new(27)
Hardt.Inventory.add(fridge, "Eggs", 6)
```

Save with `Inventory.serialize(fridge)` and load with `Inventory.deserialize(saved, 27)`. Loading drops ingredients you've since removed from the game and clamps counts to the stack size, so old saves never break.

## 4. Start the kitchen on the server

```lua
Hardt.Server.KitchenService.start({
	getInventory = function(player) return fridges[player] end,
	onCooked = function(player, result)
		-- result.grade, result.quality, result.xp, result.cash, result.steps
	end,
})
```

`KitchenService` creates `ReplicatedStorage.HardtCooking` remotes, checks the player is near a tagged station, takes the ingredients, scores every step and puts the finished dish back in the inventory.

## 5. Place a station

Add a Part, tag it `HardtStation` with the Tag Editor, and give it a string attribute `Station = "Stove"`.

## 6. Build the client

Your client calls `StartCook:InvokeServer(station, recipeId)`, then for each step plays your animation or minigame and calls `SubmitStep:InvokeServer(input)`. The [BasicKitchen client](../examples/BasicKitchen/Client.client.luau) shows the input each step kind expects in about 200 lines.
