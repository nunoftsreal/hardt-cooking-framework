return function()
	local Progression = require(game:GetService("ReplicatedStorage").HardtCooking).Progression

	it("levels up and carries leftover XP", function()
		local p = Progression.newData()
		local gained = Progression.addXp(p, Progression.xpToNext(1) + 10)
		expect(gained).to.equal(1)
		expect(p.level).to.equal(2)
		expect(p.xp).to.equal(10)
	end)

	it("caps at max level and allows prestige", function()
		local p = Progression.newData()
		Progression.addXp(p, 10_000_000)
		local max = Progression.config().maxLevel
		expect(p.level).to.equal(max)
		expect(Progression.canPrestige(p)).to.equal(true)
		expect(Progression.prestige(p)).to.equal(true)
		expect(p.level).to.equal(1)
		expect(p.prestige).to.equal(1)
		expect(Progression.label(p)).to.equal("Prestige 1 · Level 1")
	end)

	it("applies the prestige XP bonus", function()
		local p = { level = 1, xp = 0, prestige = 2 }
		expect(Progression.scaled(p, 100)).to.equal(110)
	end)

	it("sanitizes broken saves", function()
		local d = Progression.sanitize({ level = "lots", xp = -50, prestige = 99 })
		expect(d.level).to.equal(1)
		expect(d.xp).to.equal(0)
		expect(d.prestige).to.equal(Progression.config().maxPrestige)
	end)
end
