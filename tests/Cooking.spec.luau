return function()
	local Hardt = require(game:GetService("ReplicatedStorage").HardtCooking)
	local Ingredients, Inventory, Recipes = Hardt.Ingredients, Hardt.Inventory, Hardt.Recipes
	local Steps, CookSession, Scoring = Hardt.Cooking.Steps, Hardt.Cooking.CookSession, Hardt.Cooking.Scoring
	local CookOff = Hardt.Match.CookOff

	local now = 0
	local function clock()
		return now
	end

	local burger

	beforeEach(function()
		now = 0
		Ingredients._reset()
		Recipes._reset()
		Ingredients.defineAll({ BeefPatty = { stack = 8 }, Bread = { stack = 8 }, Cheese = { stack = 16 } })
		burger = Recipes.define("SmashBurger", {
			station = "Griddle",
			inputs = { BeefPatty = 1, Bread = 1, Cheese = 1 },
			steps = {
				{ kind = "Tap", label = "Smash", window = { 0.45, 0.65 } },
				{ kind = "Hold", label = "Sear", target = 2.5, tolerance = 0.4 },
				{ kind = "Sequence", label = "Build", keys = { "Q", "E", "Q" } },
				{ kind = "Amount", label = "Salt", target = 0.3 },
			},
			xp = 40,
			cash = 12,
		})
	end)

	describe("Steps", function()
		it("gives full marks for a perfect input", function()
			expect(Steps.score({ kind = "Tap", window = { 0.45, 0.65 } }, { at = 0.55 * 1.6 })).to.equal(1)
			expect(Steps.score({ kind = "Hold", target = 2.5, tolerance = 0.4 }, { held = 2.6 })).to.equal(1)
			expect(Steps.score({ kind = "Sequence", keys = { "Q", "E" } }, { pressed = { "Q", "E" }, took = 1 })).to.equal(
				1
			)
			expect(Steps.score({ kind = "Amount", target = 0.3 }, { amount = 0.32 })).to.equal(1)
		end)

		it("punishes undercooking harder than overcooking", function()
			local spec = { kind = "Hold", target = 2.5, tolerance = 0.2 }
			expect(Steps.score(spec, { held = 1.8 }) < Steps.score(spec, { held = 3.2 })).to.equal(true)
		end)

		it("scores junk input as 0 instead of erroring", function()
			expect(Steps.score({ kind = "Tap", window = { 0.4, 0.6 } }, { at = "soon" })).to.equal(0)
			expect(Steps.score({ kind = "Nope" }, {})).to.equal(0)
			expect(Steps.score({ kind = "Hold", target = 2 }, "not a table")).to.equal(0)
		end)
	end)

	describe("Recipes", function()
		it("consumes all-or-nothing", function()
			local inv = Inventory.new(9)
			Inventory.add(inv, "BeefPatty", 1)
			Inventory.add(inv, "Bread", 1)
			expect(Recipes.missing(burger, inv).Cheese).to.equal(1)
			expect(Recipes.consume(burger, inv)).to.equal(false)
			expect(Inventory.count(inv, "Bread")).to.equal(1)
			Inventory.add(inv, "Cheese", 2)
			expect(Recipes.consume(burger, inv)).to.equal(true)
			expect(Inventory.count(inv, "Cheese")).to.equal(1)
		end)
	end)

	describe("CookSession", function()
		it("walks every step and grades the dish", function()
			local s = CookSession.new(burger, { clock = clock })
			s:submit({ at = 0.88 })
			s:submit({ held = 2.5 })
			s:submit({ pressed = { "Q", "E", "Q" }, took = 2 })
			s:submit({ amount = 0.3 })
			expect(s:isDone()).to.equal(true)
			local r = s:result()
			expect(r.grade).to.equal("S")
			expect(r.xp).to.equal(60) -- 40 * 1.5
		end)

		it("burns a step left too long", function()
			local s = CookSession.new(burger, { clock = clock, timeout = 10 })
			now = 11
			expect(s:tick()).to.equal(true)
			expect(s.results[1].quality).to.equal(0)
		end)
	end)

	describe("Scoring", function()
		it("maps quality to grades", function()
			expect(Scoring.grade(0.95)).to.equal("S")
			expect(Scoring.grade(0.7)).to.equal("B")
			expect(Scoring.grade(0.1)).to.equal("F")
		end)

		it("gives a perfect dish 10 from every judge", function()
			local steps = { { kind = "Tap", quality = 1 }, { kind = "Hold", quality = 1 } }
			local _, total = Scoring.panel({ { name = "A", strictness = 1 }, { name = "B", strictness = 0 } }, steps)
			expect(total).to.equal(20)
		end)
	end)

	describe("CookOff", function()
		it("runs a full match and names the better cook", function()
			local m = CookOff.new({ clock = clock, countdown = 3, cookTime = 60, judgeTime = 2 })
			expect(m:join("red", burger)).to.equal(true)
			expect(m:join("blue", burger)).to.equal(true)
			expect(m:start()).to.equal(true)
			now = 3
			m:update()
			expect(m.phase).to.equal("Cooking")
			for _, input in
				{ { at = 0.88 }, { held = 2.5 }, { pressed = { "Q", "E", "Q" }, took = 2 }, { amount = 0.3 } }
			do
				m:submit("red", input)
			end
			for _, input in { { at = 0.1 }, { held = 0.5 }, { pressed = { "E" }, took = 9 }, { amount = 0.9 } } do
				m:submit("blue", input)
			end
			m:update()
			expect(m.phase).to.equal("Judging")
			expect(m.winner).to.equal("red")
			now = 6
			m:update()
			expect(m.phase).to.equal("Results")
			expect(m:standings()[1].id).to.equal("red")
		end)
	end)
end
