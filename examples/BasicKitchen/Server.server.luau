--[[
	Example server: gives each player a fridge with starter groceries, runs the kitchen,
	and rewards XP when a dish is finished. Place a Part tagged "HardtStation" with a
	string attribute Station = "Stove" (and another with "Griddle") in the workspace.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hardt = require(ReplicatedStorage.BasicKitchen.Shared)
local Inventory, Progression = Hardt.Inventory, Hardt.Progression

local fridges: { [Player]: any } = {}
local progress: { [Player]: any } = {}

Players.PlayerAdded:Connect(function(player)
	-- In a real game, load these from a DataStore with Inventory.deserialize / Progression.sanitize
	local fridge = Inventory.new(27)
	Inventory.add(fridge, "Eggs", 6)
	Inventory.add(fridge, "Butter", 2)
	Inventory.add(fridge, "Cheese", 4)
	Inventory.add(fridge, "Bread", 2)
	Inventory.add(fridge, "BeefPatty", 2)
	Inventory.add(fridge, "Salt", 10)
	fridges[player] = fridge
	progress[player] = Progression.newData()
	player:SetAttribute("Level", 1)
end)

Players.PlayerRemoving:Connect(function(player)
	fridges[player] = nil
	progress[player] = nil
end)

Hardt.Server.KitchenService.start({
	getInventory = function(player)
		return fridges[player]
	end,
	onCooked = function(player, result)
		local p = progress[player]
		if not p then
			return
		end
		local levels = Progression.addXp(p, result.xp)
		player:SetAttribute("Level", p.level)
		print(`{player.Name} cooked {result.recipe}: grade {result.grade}, +{result.xp} XP, +${result.cash}`)
		if levels > 0 then
			print(`{player.Name} reached {Progression.label(p)}`)
		end
	end,
	refundOnCancel = true,
})
