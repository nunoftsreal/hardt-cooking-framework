--[[
	Example client: a deliberately small UI that shows how to drive each step kind.
	Walk up to a station and press F to cook; follow the on-screen prompt for each step.
	Replace this with your own animations and UI; the server only needs the inputs.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Hardt = require(ReplicatedStorage.BasicKitchen.Shared)
local Recipes = Hardt.Recipes
local remotes = ReplicatedStorage:WaitForChild("HardtCooking")
local StartCook: RemoteFunction = remotes:WaitForChild("StartCook")
local SubmitStep: RemoteFunction = remotes:WaitForChild("SubmitStep")

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "BasicKitchen"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.AnchorPoint = Vector2.new(0.5, 1)
label.Position = UDim2.new(0.5, 0, 1, -40)
label.Size = UDim2.fromOffset(520, 64)
label.BackgroundColor3 = Color3.fromRGB(20, 18, 26)
label.BackgroundTransparency = 0.15
label.TextColor3 = Color3.new(1, 1, 1)
label.Font = Enum.Font.GothamBold
label.TextSize = 22
label.Text = ""
label.Visible = false
label.Parent = gui

local bar = Instance.new("Frame")
bar.Size = UDim2.new(0, 0, 0, 6)
bar.Position = UDim2.new(0, 0, 1, -6)
bar.BackgroundColor3 = Color3.fromRGB(255, 166, 43)
bar.BorderSizePixel = 0
bar.Parent = label

local function nearestStation(): Instance?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	local best, bestDist = nil, 12
	for _, s in CollectionService:GetTagged("HardtStation") do
		local pos = if s:IsA("BasePart") then s.Position elseif s:IsA("Model") then s:GetPivot().Position else nil
		if pos and (pos - root.Position).Magnitude < bestDist then
			best, bestDist = s, (pos - root.Position).Magnitude
		end
	end
	return best
end

-- Each step kind collects its input differently. These return the input table to submit.
local play = {}

function play.Tap(step)
	local duration = step.duration or 1.6
	local t0 = os.clock()
	label.Text = `{step.label}: press SPACE when the bar is in the zone`
	local pressed: number? = nil
	local conn = UserInputService.InputBegan:Connect(function(input, gp)
		if not gp and input.KeyCode == Enum.KeyCode.Space then
			pressed = os.clock() - t0
		end
	end)
	while not pressed and os.clock() - t0 < duration * 1.5 do
		bar.Size = UDim2.new(math.clamp((os.clock() - t0) / duration, 0, 1), 0, 0, 6)
		RunService.RenderStepped:Wait()
	end
	conn:Disconnect()
	return { at = pressed or duration * 1.5 }
end

function play.Hold(step)
	label.Text = `{step.label}: hold SPACE for about {step.target}s`
	while not UserInputService:IsKeyDown(Enum.KeyCode.Space) do
		RunService.RenderStepped:Wait()
	end
	local t0 = os.clock()
	while UserInputService:IsKeyDown(Enum.KeyCode.Space) do
		bar.Size = UDim2.new(math.clamp((os.clock() - t0) / (step.target * 1.6), 0, 1), 0, 0, 6)
		RunService.RenderStepped:Wait()
	end
	return { held = os.clock() - t0 }
end

function play.Sequence(step)
	label.Text = `{step.label}: press {table.concat(step.keys, " ")}`
	local pressed, t0 = {}, os.clock()
	local done = false
	local conn = UserInputService.InputBegan:Connect(function(input, gp)
		if gp or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		table.insert(pressed, input.KeyCode.Name)
		bar.Size = UDim2.new(#pressed / #step.keys, 0, 0, 6)
		if #pressed >= #step.keys then
			done = true
		end
	end)
	while not done and os.clock() - t0 < (step.timeLimit or #step.keys + 1) * 2 do
		RunService.RenderStepped:Wait()
	end
	conn:Disconnect()
	return { pressed = pressed, took = os.clock() - t0 }
end

function play.Amount(step)
	label.Text = `{step.label}: hold SPACE to pour, release at the line`
	while not UserInputService:IsKeyDown(Enum.KeyCode.Space) do
		RunService.RenderStepped:Wait()
	end
	local amount, last = 0, os.clock()
	while UserInputService:IsKeyDown(Enum.KeyCode.Space) and amount < 1 do
		local now = os.clock()
		amount = math.min(1, amount + (now - last) * 0.4)
		last = now
		bar.Size = UDim2.new(amount, 0, 0, 6)
		RunService.RenderStepped:Wait()
	end
	return { amount = amount }
end

local busy = false
UserInputService.InputBegan:Connect(function(input, gp)
	if gp or busy or input.KeyCode ~= Enum.KeyCode.F then
		return
	end
	local station = nearestStation()
	if not station then
		return
	end
	local recipes = Recipes.forStation(station:GetAttribute("Station") or "Any")
	if #recipes == 0 then
		return
	end
	busy = true
	label.Visible = true
	local ok, step = StartCook:InvokeServer(station, recipes[1].id)
	if not ok then
		label.Text = tostring(step)
		task.wait(1.5)
	else
		while step do
			bar.Size = UDim2.new(0, 0, 0, 6)
			local input = play[step.kind](step)
			local quality, nextOrResult = SubmitStep:InvokeServer(input)
			if type(nextOrResult) == "table" and nextOrResult.grade then
				label.Text = `{recipes[1].name}: grade {nextOrResult.grade}  (+{nextOrResult.xp} XP)`
				task.wait(2)
				step = nil
			elseif quality == nil then
				label.Text = tostring(nextOrResult)
				task.wait(1.5)
				step = nil
			else
				step = nextOrResult
			end
		end
	end
	label.Visible = false
	busy = false
end)
