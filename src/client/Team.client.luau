-- Co-op team strip (docs/coop.md): with two or more heroes in a run, one small pill per teammate beside the Ping
-- button shows their name and mana. Tap a pill once and it asks "Give 50?"; tap again within 3 s and 50 of your
-- mana goes to them (Config.Coop.Give, State on the server). Two taps, so a missed tap never costs mana.
-- It also tells the server you are playing (Remotes.Here): a player who is away gets no mana share.
-- 6A: quiet, no effect; the mana counter pops where the mana lands.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer
local GameState = ReplicatedStorage:WaitForChild("GameState")
local GIVE = Config.Coop.Give
local ASK_SECONDS = 3

-- "I am playing": any input, at most every 15 s
local lastHere = 0
UserInputService.InputBegan:Connect(function()
	if os.clock() - lastHere > 15 then
		lastHere = os.clock()
		Remotes.Here:FireServer()
	end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "TeamHud"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local root = Ui.make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui })
Ui.fitRoot(gui, root, 930, 480) -- (the HUD's left column scale, like the Ping button)
local strip = Ui.make("Frame", { Name = "Strip", BackgroundTransparency = 1, Size = UDim2.fromOffset(300, 44),
	Visible = false, Parent = root }, {
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder }),
})

local pills = {} -- [teammate] = { button, askUntil }

local function pillText(mate, pill)
	if os.clock() < pill.askUntil then
		return "Give " .. GIVE .. "?"
	end
	return mate.DisplayName .. "\n" .. (mate:GetAttribute("Mana") or 0) .. " mana"
end

local function refreshPill(mate)
	local pill = pills[mate]
	if not pill then
		return
	end
	pill.button.Text = pillText(mate, pill)
	local away = mate:GetAttribute("Away") == true
	pill.button.BackgroundColor3 = os.clock() < pill.askUntil and Color3.fromRGB(70, 60, 130)
		or away and Color3.fromRGB(55, 50, 50) or Color3.fromRGB(50, 42, 70)
	pill.button.TextTransparency = away and 0.35 or 0
end

local function addPill(mate)
	if mate == player or pills[mate] then
		return
	end
	local b = Ui.button({ Name = "Mate_" .. mate.UserId, Size = UDim2.fromOffset(92, 44), Text = "",
		TextWrapped = true, TextSize = 13, BackgroundColor3 = Color3.fromRGB(50, 42, 70), LayoutOrder = mate.UserId % 1000,
		Parent = strip })
	local pill = { button = b, askUntil = 0 }
	pills[mate] = pill
	b.Activated:Connect(function()
		if os.clock() >= pill.askUntil then
			pill.askUntil = os.clock() + ASK_SECONDS
			refreshPill(mate)
			task.delay(ASK_SECONDS + 0.05, refreshPill, mate)
			return
		end
		pill.askUntil = 0
		local ok, why = Remotes.GiveMana:InvokeServer(mate)
		refreshPill(mate)
		if ok then
			Ui.pop(b, 1.1)
		elseif why then
			b.Text = why
			task.delay(1.5, refreshPill, mate)
		end
	end)
	mate.AttributeChanged:Connect(function(name)
		if name == "Mana" or name == "Away" then
			refreshPill(mate)
		end
	end)
	refreshPill(mate)
end

local function layout()
	local s = GameState:GetAttribute("State")
	local inRun = s == "Wave" or s == "Break"
	local many = #Players:GetPlayers() >= 2
	strip.Visible = inRun and many
	-- beside the Ping button on touch (it sits at 10, 226 and is 64 wide); where it would be on a computer
	strip.Position = UDim2.fromOffset(UserInputService.TouchEnabled and 80 or 10, 226)
end

for _, p in Players:GetPlayers() do
	addPill(p)
end
Players.PlayerAdded:Connect(function(p)
	addPill(p)
	layout()
end)
Players.PlayerRemoving:Connect(function(p)
	local pill = pills[p]
	if pill then
		pill.button:Destroy()
		pills[p] = nil
	end
	task.defer(layout)
end)
GameState:GetAttributeChangedSignal("State"):Connect(layout)
layout()

