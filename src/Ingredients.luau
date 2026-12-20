--!strict
--[[
	Ingredients: a registry of everything that can be stored, carried and cooked.

	Define ingredients once (usually in a shared ModuleScript) and every other module
	(Inventory, Recipes, cooking steps) refers to them by id.

		local Ingredients = Framework.Ingredients
		Ingredients.define("Eggs", { name = "Eggs", stack = 12, tags = { "dairy", "protein" } })
		Ingredients.get("Eggs").stack --> 12
]]

export type Ingredient = {
	id: string,
	name: string,
	stack: number, -- most units that fit in one inventory slot
	tags: { [string]: boolean }, -- e.g. tags.protein == true
	icon: string?, -- rbxassetid:// or an emoji for prototype UIs
	cookedInto: string?, -- id this becomes after a heat step (raw patty -> cooked patty)
}

export type IngredientSpec = {
	name: string?,
	stack: number?,
	tags: { string }?,
	icon: string?,
	cookedInto: string?,
}

local Ingredients = {}

local registry: { [string]: Ingredient } = {}

--[[ Register an ingredient. Redefining an id replaces it (handy while iterating in Studio). ]]
function Ingredients.define(id: string, spec: IngredientSpec?): Ingredient
	assert(type(id) == "string" and #id > 0, "Ingredients.define: id must be a non-empty string")
	local s = spec or {}
	local stack = s.stack or 1
	assert(stack >= 1 and stack == math.floor(stack), "Ingredients.define: stack must be a whole number >= 1")
	local tags = {}
	for _, tag in s.tags or {} do
		tags[tag] = true
	end
	local item: Ingredient = {
		id = id,
		name = s.name or id,
		stack = stack,
		tags = tags,
		icon = s.icon,
		cookedInto = s.cookedInto,
	}
	registry[id] = item
	return item
end

--[[ Register many at once: Ingredients.defineAll({ Eggs = {...}, Milk = {...} }) ]]
function Ingredients.defineAll(specs: { [string]: IngredientSpec })
	for id, spec in specs do
		Ingredients.define(id, spec)
	end
end

function Ingredients.get(id: string): Ingredient?
	return registry[id]
end

--[[ Like get, but errors with a clear message when the id is unknown. ]]
function Ingredients.require(id: string): Ingredient
	local item = registry[id]
	if not item then
		error(`Unknown ingredient "{id}". Did you forget Ingredients.define?`, 2)
	end
	return item
end

function Ingredients.has(id: string): boolean
	return registry[id] ~= nil
end

function Ingredients.hasTag(id: string, tag: string): boolean
	local item = registry[id]
	return item ~= nil and item.tags[tag] == true
end

--[[ All ingredient ids, sorted, for building shop or debug UIs. ]]
function Ingredients.list(): { string }
	local ids = {}
	for id in registry do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

--[[ Tests and hot-reload only. ]]
function Ingredients._reset()
	table.clear(registry)
end

return Ingredients
