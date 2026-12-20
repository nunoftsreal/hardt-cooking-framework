return function()
	local Hardt = require(game:GetService("ReplicatedStorage").HardtCooking)
	local Ingredients, Inventory = Hardt.Ingredients, Hardt.Inventory

	beforeEach(function()
		Ingredients._reset()
		Ingredients.define("Eggs", { stack = 12 })
		Ingredients.define("Milk", { stack = 1 })
	end)

	describe("add", function()
		it("fills existing stacks before empty slots", function()
			local inv = Inventory.new(3)
			expect(Inventory.add(inv, "Eggs", 6)).to.equal(0)
			expect(Inventory.add(inv, "Eggs", 10)).to.equal(0)
			expect(inv.slots[1].count).to.equal(12)
			expect(inv.slots[2].count).to.equal(4)
		end)

		it("returns what didn't fit", function()
			local inv = Inventory.new(2)
			expect(Inventory.add(inv, "Milk", 3)).to.equal(1)
			expect(Inventory.count(inv, "Milk")).to.equal(2)
		end)
	end)

	describe("remove", function()
		it("is all-or-nothing", function()
			local inv = Inventory.new(2)
			Inventory.add(inv, "Eggs", 5)
			expect(Inventory.remove(inv, "Eggs", 6)).to.equal(false)
			expect(Inventory.count(inv, "Eggs")).to.equal(5)
			expect(Inventory.remove(inv, "Eggs", 5)).to.equal(true)
			expect(inv.slots[1]).to.equal(nil)
		end)
	end)

	describe("move", function()
		it("moves into empty, merges same, swaps different", function()
			local a, b = Inventory.new(3), Inventory.new(3)
			Inventory.add(a, "Eggs", 10)
			b.slots[1] = { id = "Eggs", count = 5 }
			b.slots[2] = { id = "Milk", count = 1 }

			expect(Inventory.move(a, 1, b, 1)).to.equal(true) -- merge: 5 + 7 = 12, 3 left behind
			expect(b.slots[1].count).to.equal(12)
			expect(a.slots[1].count).to.equal(3)

			expect(Inventory.move(a, 1, b, 2)).to.equal(true) -- swap with the milk
			expect(b.slots[2].id).to.equal("Eggs")
			expect(a.slots[1].id).to.equal("Milk")

			expect(Inventory.move(a, 1, b, 3)).to.equal(true) -- into empty
			expect(a.slots[1]).to.equal(nil)
			expect(b.slots[3].id).to.equal("Milk")
		end)

		it("rejects bad slots", function()
			local a = Inventory.new(2)
			expect(Inventory.move(a, 0, a, 1)).to.equal(false)
			expect(Inventory.move(a, 1, a, 9)).to.equal(false)
			expect(Inventory.move(a, 1.5 :: any, a, 2)).to.equal(false)
		end)
	end)

	describe("quickMove", function()
		it("leaves the remainder when the target fills", function()
			local fridge, hotbar = Inventory.new(3), Inventory.new(1)
			Inventory.add(fridge, "Eggs", 12)
			hotbar.slots[1] = { id = "Eggs", count = 8 }
			expect(Inventory.quickMove(fridge, 1, hotbar)).to.equal(4)
			expect(fridge.slots[1].count).to.equal(8)
		end)
	end)

	describe("serialize", function()
		it("round-trips and drops unknown or bad entries", function()
			local inv = Inventory.new(4)
			Inventory.add(inv, "Eggs", 7)
			local data = Inventory.serialize(inv)
			data.slots["3"] = { id = "Dragonfruit", count = 2 }
			data.slots["4"] = { id = "Eggs", count = 999 }
			local back = Inventory.deserialize(data)
			expect(back.slots[1].count).to.equal(7)
			expect(back.slots[3]).to.equal(nil)
			expect(back.slots[4].count).to.equal(12)
		end)
	end)
end
