--!strict
--[[
	HARDT Cooking Framework
	Reusable Luau modules for building cooking games on Roblox.

		local Hardt = require(ReplicatedStorage.Packages.HardtCooking)
		Hardt.Ingredients.define("Eggs", { stack = 12 })

	Shared (client + server):
		Ingredients   item registry with stack sizes and tags
		Inventory     fridges, pantries and hotbars with chest-style moves
		Recipes       inputs, station, steps and output for each dish
		Cooking       Steps (mechanic scoring), CookSession, Scoring (grades + judges)
		Match         CookOff, a head-to-head cooking battle flow
		Progression   levels and prestige shared across game modes
		Anim          AnimKit, easing, splines and pose blending for cooking motions

	Server only:
		Server.KitchenService   server-authoritative stations and cooking over remotes
]]

local Framework = {
	VERSION = "0.1.0",
	Ingredients = require(script.Ingredients),
	Inventory = require(script.Inventory),
	Recipes = require(script.Recipes),
	Progression = require(script.Progression),
	Cooking = {
		Steps = require(script.Cooking.Steps),
		CookSession = require(script.Cooking.CookSession),
		Scoring = require(script.Cooking.Scoring),
	},
	Match = {
		CookOff = require(script.Match.CookOff),
	},
	Anim = {
		AnimKit = require(script.Anim.AnimKit),
	},
	Server = {},
}

-- KitchenService touches server-only APIs, so it loads lazily: Framework.Server.KitchenService
setmetatable(Framework.Server, {
	__index = function(t, key)
		if key == "KitchenService" then
			local m = require(script.Server.KitchenService)
			rawset(t, key, m)
			return m
		end
		return nil
	end,
})

return Framework
