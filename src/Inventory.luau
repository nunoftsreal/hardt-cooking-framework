--!strict
--[[
	Inventory: fixed-size slot containers (a fridge, a hotbar, a pantry, a delivery box),
	with stacking, Minecraft-style swap/merge and shift-click quick moves.

	Inventories are plain data, so they serialize straight into a DataStore and are easy
	to test. Nothing here touches Instances; put a server script in front of it and only
	ever mutate inventories on the server.

		local fridge = Inventory.new(27)
		Inventory.add(fridge, "Eggs", 6)
		local hotbar = Inventory.new(9)
		Inventory.quickMove(fridge, 1, hotbar) -- shift-click the eggs into the hotbar
]]

local Ingredients = require(script.Parent.Ingredients)

export type Stack = { id: string, count: number }
export type Inventory = { size: number, slots: { [number]: Stack } }

local Inventory = {}

function Inventory.new(size: number): Inventory
	assert(size >= 1 and size == math.floor(size), "Inventory.new: size must be a whole number >= 1")
	return { size = size, slots = {} }
end

local function maxStack(id: string): number
	local item = Ingredients.get(id)
	return if item then item.stack else 1
end

local function inRange(inv: Inventory, slot: number): boolean
	return type(slot) == "number" and slot >= 1 and slot <= inv.size and slot == math.floor(slot)
end

--[[ Total units of an ingredient across every slot. ]]
function Inventory.count(inv: Inventory, id: string): number
	local n = 0
	for _, s in inv.slots do
		if s.id == id then
			n += s.count
		end
	end
	return n
end

--[[ How many more units of id this inventory could take. ]]
function Inventory.spaceFor(inv: Inventory, id: string): number
	local cap = maxStack(id)
	local space = 0
	for i = 1, inv.size do
		local s = inv.slots[i]
		if s == nil then
			space += cap
		elseif s.id == id then
			space += cap - s.count
		end
	end
	return space
end

--[[
	Add units, topping up existing stacks first, then empty slots in order.
	Returns how many units did NOT fit (0 means everything was added).
]]
function Inventory.add(inv: Inventory, id: string, count: number): number
	assert(count >= 0, "Inventory.add: count must be >= 0")
	local cap = maxStack(id)
	local left = count
	for i = 1, inv.size do
		if left == 0 then
			break
		end
		local s = inv.slots[i]
		if s and s.id == id and s.count < cap then
			local put = math.min(cap - s.count, left)
			s.count += put
			left -= put
		end
	end
	for i = 1, inv.size do
		if left == 0 then
			break
		end
		if inv.slots[i] == nil then
			local put = math.min(cap, left)
			inv.slots[i] = { id = id, count = put }
			left -= put
		end
	end
	return left
end

--[[ Remove units from anywhere (last slots first, so the front of the hotbar stays stocked).
	Removes nothing and returns false if there aren't enough. ]]
function Inventory.remove(inv: Inventory, id: string, count: number): boolean
	if Inventory.count(inv, id) < count then
		return false
	end
	local left = count
	for i = inv.size, 1, -1 do
		if left == 0 then
			break
		end
		local s = inv.slots[i]
		if s and s.id == id then
			local take = math.min(s.count, left)
			s.count -= take
			left -= take
			if s.count == 0 then
				inv.slots[i] = nil
			end
		end
	end
	return true
end

--[[
	Click-to-move between two slots (same or different inventories), like a chest UI:
	  - into an empty slot: the whole stack moves
	  - onto the same ingredient: merge up to the stack limit, remainder stays behind
	  - onto a different ingredient: the two stacks swap
	Returns false for invalid slots or an empty source.
]]
function Inventory.move(from: Inventory, fromSlot: number, to: Inventory, toSlot: number): boolean
	if not (inRange(from, fromSlot) and inRange(to, toSlot)) then
		return false
	end
	if from == to and fromSlot == toSlot then
		return false
	end
	local a = from.slots[fromSlot]
	if a == nil then
		return false
	end
	local b = to.slots[toSlot]
	if b == nil then
		to.slots[toSlot] = a
		from.slots[fromSlot] = nil
	elseif b.id == a.id then
		local cap = maxStack(a.id)
		local put = math.min(cap - b.count, a.count)
		if put <= 0 then
			-- target already full: swap, which is what players expect
			to.slots[toSlot], from.slots[fromSlot] = a, b
		else
			b.count += put
			a.count -= put
			if a.count == 0 then
				from.slots[fromSlot] = nil
			end
		end
	else
		to.slots[toSlot], from.slots[fromSlot] = a, b
	end
	return true
end

--[[ Shift-click: send a whole slot to another inventory, stacking where possible.
	Anything that doesn't fit stays in the source slot. Returns units moved. ]]
function Inventory.quickMove(from: Inventory, fromSlot: number, to: Inventory): number
	if not inRange(from, fromSlot) then
		return 0
	end
	local s = from.slots[fromSlot]
	if s == nil then
		return 0
	end
	local before = s.count
	local left = Inventory.add(to, s.id, s.count)
	if left == 0 then
		from.slots[fromSlot] = nil
	else
		s.count = left
	end
	return before - left
end

--[[ Plain table for DataStores: { size, slots = { ["1"] = {id, count}, ... } }.
	String keys keep sparse slots intact through JSON. ]]
function Inventory.serialize(inv: Inventory): { size: number, slots: { [string]: Stack } }
	local out = {}
	for i, s in inv.slots do
		out[tostring(i)] = { id = s.id, count = s.count }
	end
	return { size = inv.size, slots = out }
end

--[[ Rebuild from serialize(). Drops unknown ingredients and clamps bad counts, so a
	removed item or an edited save can never break a player's data. ]]
function Inventory.deserialize(data: any, size: number?): Inventory
	local inv = Inventory.new(size or (type(data) == "table" and tonumber(data.size)) or 1)
	if type(data) ~= "table" or type(data.slots) ~= "table" then
		return inv
	end
	for key, s in data.slots do
		local i = tonumber(key)
		if i and inRange(inv, i) and type(s) == "table" and type(s.id) == "string" and Ingredients.has(s.id) then
			local n = math.clamp(math.floor(tonumber(s.count) or 0), 0, maxStack(s.id))
			if n > 0 then
				inv.slots[i] = { id = s.id, count = n }
			end
		end
	end
	return inv
end

return Inventory
