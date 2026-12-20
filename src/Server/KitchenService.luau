--!strict
--[[
	KitchenService (server only): wires Recipes, Inventory and CookSession to the network
	with server-authoritative checks. The client plays the mechanic and reports what
	the player did; the server decides what that was worth.

		local Kitchen = Framework.Server.KitchenService
		Kitchen.start({
			getInventory = function(player) return playerData[player].fridge end,
			onCooked = function(player, result) -- give XP, cash, update quests
				print(player.Name, "cooked", result.recipe, "grade", result.grade)
			end,
		})

	Stations are any Instance tagged "HardtStation" (CollectionService) with a string
	attribute "Station" (e.g. "Griddle"). Players must be within `range` studs of one.

	Remotes created under ReplicatedStorage.HardtCooking:
		StartCook  (RemoteFunction)  client -> server: (station: Instance, recipeId: string) -> (ok, stepOrError)
		SubmitStep (RemoteFunction)  client -> server: (input: table) -> (quality?, nextStep? | result)
		CancelCook (RemoteEvent)     client -> server
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Root = script.Parent.Parent
local Recipes = require(Root.Recipes)
local Inventory = require(Root.Inventory)
local CookSession = require(Root.Cooking.CookSession)

type Options = {
	getInventory: (Player) -> Inventory.Inventory?,
	onCooked: ((Player, CookSession.Result) -> ())?,
	range: number?, -- studs from a station (default 12)
	stepTimeout: number?, -- seconds before an idle step burns (default 15)
	refundOnCancel: boolean?, -- give ingredients back if a cook is cancelled (default false)
	minSubmitInterval: number?, -- anti-spam, seconds between submits (default 0.15)
}

local KitchenService = {}

local active: { [Player]: { session: any, recipe: any, station: Instance, lastSubmit: number } } = {}
local started = false

local function remote(folder: Instance, class: string, name: string): any
	local r = folder:FindFirstChild(name)
	if not r then
		r = Instance.new(class)
		r.Name = name
		r.Parent = folder
	end
	return r
end

local function nearStation(player: Player, station: Instance, range: number): boolean
	if not CollectionService:HasTag(station, "HardtStation") then
		return false
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	local pos: Vector3
	if station:IsA("BasePart") then
		pos = station.Position
	elseif station:IsA("Model") then
		pos = station:GetPivot().Position
	else
		return false
	end
	return (root.Position - pos).Magnitude <= range
end

-- what the client needs to play a step: the spec minus anything server-only
local function publicStep(spec: { [string]: any }?, index: number, total: number)
	if not spec then
		return nil
	end
	local out = table.clone(spec)
	out.secret = nil
	out.index = index
	out.total = total
	return out
end

function KitchenService.start(options: Options)
	assert(RunService:IsServer(), "KitchenService runs on the server")
	assert(not started, "KitchenService.start was already called")
	assert(type(options.getInventory) == "function", "KitchenService.start needs getInventory(player)")
	started = true
	local range = options.range or 12
	local minGap = options.minSubmitInterval or 0.15

	local folder = ReplicatedStorage:FindFirstChild("HardtCooking")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "HardtCooking"
		folder.Parent = ReplicatedStorage
	end
	local startCook: RemoteFunction = remote(folder, "RemoteFunction", "StartCook")
	local submitStep: RemoteFunction = remote(folder, "RemoteFunction", "SubmitStep")
	local cancelCook: RemoteEvent = remote(folder, "RemoteEvent", "CancelCook")

	startCook.OnServerInvoke = function(player: Player, station: any, recipeId: any)
		if active[player] then
			return false, "Already cooking"
		end
		if typeof(station) ~= "Instance" or type(recipeId) ~= "string" then
			return false, "Bad request"
		end
		local recipe = Recipes.get(recipeId)
		if not recipe then
			return false, "Unknown recipe"
		end
		local stationName = station:GetAttribute("Station")
		if recipe.station ~= "Any" and stationName ~= recipe.station then
			return false, `Needs a {recipe.station}`
		end
		if not nearStation(player, station, range) then
			return false, "Too far from the station"
		end
		local inv = options.getInventory(player)
		if not inv then
			return false, "No inventory"
		end
		if not Recipes.consume(recipe, inv) then
			return false, "Missing ingredients"
		end
		local session = CookSession.new(recipe, { timeout = options.stepTimeout })
		active[player] = { session = session, recipe = recipe, station = station, lastSubmit = 0 }
		return true, publicStep(session:currentStep(), 1, #recipe.steps)
	end

	submitStep.OnServerInvoke = function(player: Player, input: any)
		local a = active[player]
		if not a then
			return nil, "Not cooking"
		end
		local now = os.clock()
		if now - a.lastSubmit < minGap then
			return nil, "Too fast"
		end
		a.lastSubmit = now
		if not nearStation(player, a.station, range * 1.5) then
			a.session:cancel()
			active[player] = nil
			return nil, "Left the station"
		end
		local quality = a.session:submit(if type(input) == "table" then input else {})
		if not a.session:isDone() then
			return quality, publicStep(a.session:currentStep(), a.session.index, #a.recipe.steps)
		end
		local result = a.session:result()
		active[player] = nil
		if result then
			local inv = options.getInventory(player)
			if inv then
				Inventory.add(inv, result.output.id, result.output.count)
			end
			if options.onCooked then
				task.spawn(options.onCooked, player, result)
			end
		end
		return quality, result
	end

	cancelCook.OnServerEvent:Connect(function(player: Player)
		local a = active[player]
		if not a then
			return
		end
		a.session:cancel()
		active[player] = nil
		if options.refundOnCancel then
			local inv = options.getInventory(player)
			if inv then
				for id, n in a.recipe.inputs do
					Inventory.add(inv, id, n)
				end
			end
		end
	end)

	-- burn steps nobody finished, and forget players who leave
	task.spawn(function()
		while true do
			task.wait(1)
			for _, a in active do
				a.session:tick()
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		active[player] = nil
	end)
end

function KitchenService.isCooking(player: Player): boolean
	return active[player] ~= nil
end

return KitchenService
