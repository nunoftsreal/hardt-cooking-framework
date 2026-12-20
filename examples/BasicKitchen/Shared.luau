--[[
	Example content: a few ingredients and two dishes with different mechanics.
	Require this from both the server and the client so they agree on recipes.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Hardt = require(ReplicatedStorage.HardtCooking)

Hardt.Ingredients.defineAll({
	Eggs = { name = "Eggs", stack = 12, tags = { "protein" }, icon = "🥚" },
	Butter = { name = "Butter", stack = 4, tags = { "dairy" }, icon = "🧈" },
	Cheese = { name = "Cheese", stack = 16, tags = { "dairy" }, icon = "🧀" },
	Bread = { name = "Bread", stack = 8, tags = { "grain" }, icon = "🍞" },
	BeefPatty = { name = "Beef patty", stack = 8, tags = { "protein", "raw" }, icon = "🥩" },
	Salt = { name = "Salt", stack = 64, tags = { "seasoning" }, icon = "🧂" },
	Omelette = { name = "Omelette", stack = 1, icon = "🍳" },
	SmashBurger = { name = "Smash burger", stack = 1, icon = "🍔" },
})

-- A breakfast dish: whisk to a rhythm, then pull it off the heat at the right moment.
Hardt.Recipes.define("Omelette", {
	name = "Cheese omelette",
	station = "Stove",
	inputs = { Eggs = 3, Butter = 1, Cheese = 1 },
	steps = {
		{ kind = "Sequence", label = "Whisk", keys = { "A", "D", "A", "D" }, timeLimit = 3 },
		{ kind = "Hold", label = "Cook", target = 3, tolerance = 0.5, weight = 2 },
		{ kind = "Tap", label = "Fold", window = { 0.4, 0.6 } },
	},
	output = { id = "Omelette", count = 1 },
	xp = 25,
	cash = 8,
})

-- A griddle dish: the smash has to land, the sear decides most of the score.
Hardt.Recipes.define("SmashBurger", {
	name = "Smash burger",
	station = "Griddle",
	inputs = { BeefPatty = 1, Bread = 1, Cheese = 1, Salt = 1 },
	steps = {
		{ kind = "Tap", label = "Smash", window = { 0.45, 0.62 } },
		{ kind = "Amount", label = "Season", target = 0.35 },
		{ kind = "Hold", label = "Sear", target = 2.5, tolerance = 0.4, weight = 2 },
		{ kind = "Sequence", label = "Build", keys = { "Q", "E", "Q" } },
	},
	output = { id = "SmashBurger", count = 1 },
	xp = 40,
	cash = 15,
})

return Hardt
