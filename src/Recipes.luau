--!strict
--[[
	Recipes: what goes in, which station it's cooked at, which steps the player performs,
	and what comes out.

		Recipes.define("SmashBurger", {
			name = "Smash Burger",
			station = "Griddle",
			inputs = { BeefPatty = 1, Bread = 1, Cheese = 1 },
			steps = {
				{ kind = "Tap", label = "Smash", window = { 0.45, 0.65 } },
				{ kind = "Hold", label = "Sear", target = 2.5, tolerance = 0.6 },
				{ kind = "Sequence", label = "Season", keys = { "Q", "E", "Q" } },
			},
			output = { id = "SmashBurger", count = 1 },
			xp = 40,
		})

	Step kinds and their fields are described in Cooking/Steps.luau.
]]

local Inventory = require(script.Parent.Inventory)

export type StepSpec = { [string]: any }
export type Recipe = {
	id: string,
	name: string,
	station: string,
	inputs: { [string]: number },
	steps: { StepSpec },
	output: { id: string, count: number },
	xp: number,
	cash: number,
}

local Recipes = {}
local registry: { [string]: Recipe } = {}

function Recipes.define(id: string, spec: { [string]: any }): Recipe
	assert(type(id) == "string" and #id > 0, "Recipes.define: id must be a non-empty string")
	assert(type(spec.inputs) == "table", `Recipes.define("{id}"): inputs table is required`)
	assert(type(spec.steps) == "table" and #spec.steps > 0, `Recipes.define("{id}"): at least one step is required`)
	for ingredient, n in spec.inputs do
		assert(type(n) == "number" and n >= 1, `Recipes.define("{id}"): input {ingredient} needs a count >= 1`)
	end
	local r: Recipe = {
		id = id,
		name = spec.name or id,
		station = spec.station or "Any",
		inputs = spec.inputs,
		steps = spec.steps,
		output = spec.output or { id = id, count = 1 },
		xp = spec.xp or 0,
		cash = spec.cash or 0,
	}
	registry[id] = r
	return r
end

function Recipes.get(id: string): Recipe?
	return registry[id]
end

--[[ Recipes cookable at a station ("Any" recipes work everywhere), sorted by name. ]]
function Recipes.forStation(station: string): { Recipe }
	local out = {}
	for _, r in registry do
		if r.station == station or r.station == "Any" then
			table.insert(out, r)
		end
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	return out
end

--[[ Which inputs are short, as { [ingredientId] = unitsMissing }. Empty table means cookable. ]]
function Recipes.missing(recipe: Recipe, inv: Inventory.Inventory): { [string]: number }
	local out = {}
	for id, need in recipe.inputs do
		local have = Inventory.count(inv, id)
		if have < need then
			out[id] = need - have
		end
	end
	return out
end

function Recipes.canCook(recipe: Recipe, inv: Inventory.Inventory): boolean
	return next(Recipes.missing(recipe, inv)) == nil
end

--[[ Take the inputs out of an inventory. All-or-nothing: returns false and changes
	nothing if anything is short. Call this on the server when a cook session starts. ]]
function Recipes.consume(recipe: Recipe, inv: Inventory.Inventory): boolean
	if not Recipes.canCook(recipe, inv) then
		return false
	end
	for id, need in recipe.inputs do
		Inventory.remove(inv, id, need)
	end
	return true
end

function Recipes._reset()
	table.clear(registry)
end

return Recipes
