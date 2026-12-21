-- The Raid of the Week screen (shared/Raid, RaidService): this week's raid and its rules in three lines, your week
-- (cleared or not, best time), the weekly track with the next reward, and the board of the week's fastest teams.
-- Opens when the raid is picked on the map table (or when someone who can't pick it yet taps it: it says why).
-- No button in the dock (it has 11): the raid lives with the other modes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Raid = require(ReplicatedStorage.Shared.Raid)
local Store = require(ReplicatedStorage.Shared.Store)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local make, corner, stroke, label, button = Ui.make, Ui.corner, Ui.stroke, Ui.label, Ui.button

local player = Players.LocalPlayer
local GameState = ReplicatedStorage:WaitForChild("GameState")

local gui = make("ScreenGui", { Name = "RaidHud", ResetOnSpawn = false, DisplayOrder = 4,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui })
Ui.fitRoot(gui, root, 744, 404)

local W, H = 720, 380
local panel = make("Frame", { Size = UDim2.fromOffset(W, H), Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.DARK, Visible = false, ZIndex = 30, Parent = root },
	{ corner(18), stroke(Color3.fromRGB(255, 205, 90), 3) })
label({ Size = UDim2.fromOffset(400, 34), Position = UDim2.fromOffset(16, 10), Text = "Raid of the Week",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = panel })
local closeButton = button({ Size = UDim2.fromOffset(Ui.isTouch and 56 or 44, Ui.isTouch and 56 or 44), Position = UDim2.new(1, -12, 0, 8),
	AnchorPoint = Vector2.new(1, 0), Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 31, Parent = panel })

-- fixed text sizes (scaled text shrank long lines to 6-8 px on a phone, device pass 2026-12-12)
local function line(props)
	props.TextScaled = false
	props.TextSize = props.TextSize or 18
	props.TextWrapped = true
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.TextYAlignment = Enum.TextYAlignment.Top
	props.ZIndex = 31
	props.Parent = props.Parent or panel
	return label(props)
end

-- left: the raid, its rules, your week, the track
local LEFT = 16
-- this week's painted banner (raid_banner_<id>, once uploaded) as a small picture right of the name
local Art = require(ReplicatedStorage.Shared.Art)
local bannerPicture = make("ImageLabel", { Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(LEFT + 380 - 52, 48),
	BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, ZIndex = 31, Parent = panel }, { corner(8) })
local nameLabel = line({ Size = UDim2.fromOffset(380 - 60, 26), Position = UDim2.fromOffset(LEFT, 50), Text = "", TextSize = 22,
	Font = Enum.Font.GothamBlack })
local whereLabel = line({ Size = UDim2.fromOffset(380 - 60, 22), Position = UDim2.fromOffset(LEFT, 78), Text = "",
	Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM })
local rules = make("Frame", { Size = UDim2.fromOffset(380, 108), Position = UDim2.fromOffset(LEFT, 106),
	BackgroundColor3 = Ui.PANEL, ZIndex = 31, Parent = panel }, { corner(10) })
line({ Size = UDim2.new(1, -20, 1, -12), Position = UDim2.fromOffset(10, 8), Parent = rules, Font = Enum.Font.Gotham,
	Text = "8 waves with bigger crowds, then the raid boss.\n"
		.. "At 70% and 35% it hides behind Seals, one per hero. Break them all within a few seconds of each other.\n"
		.. "1-4 heroes. Friends make the chest bigger." })
local weekLabel = line({ Size = UDim2.fromOffset(380, 44), Position = UDim2.fromOffset(LEFT, 222), Text = "", TextColor3 = Ui.GOLD })
local trackLabel = line({ Size = UDim2.fromOffset(380, 44), Position = UDim2.fromOffset(LEFT, 268), Text = "",
	Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM })
local playButton = button({ Name = "PlayRaid", Size = UDim2.fromOffset(250, Ui.isTouch and 56 or 48),
	Position = UDim2.fromOffset(LEFT, H - 12), AnchorPoint = Vector2.new(0, 1), BackgroundColor3 = Color3.fromRGB(150, 50, 40),
	Text = "Pick the raid", ZIndex = 31, Parent = panel })

-- right: the board
local RIGHT = 412
local boardBack = make("Frame", { Size = UDim2.fromOffset(W - RIGHT - 16, H - 62), Position = UDim2.fromOffset(RIGHT, 50),
	BackgroundColor3 = Ui.PANEL, ZIndex = 31, Parent = panel }, { corner(10) })
line({ Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 8), Text = "Fastest this week", TextSize = 20,
	Font = Enum.Font.GothamBlack, Parent = boardBack })
local rows = {}
for i = 1, Raid.Board do
	rows[i] = line({ Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 36 + (i - 1) * 25), Text = "",
		Font = Enum.Font.Gotham, Parent = boardBack })
	rows[i].TextTruncate = Enum.TextTruncate.AtEnd
	rows[i].TextWrapped = false
end

local data = nil

local function trackText(weeks)
	local m = Raid.NextMilestone(weeks)
	if not m then
		return string.format("Raid weeks: %d. Every reward on the track is yours", weeks)
	end
	local what = {}
	if m.Gems then
		table.insert(what, m.Gems .. " gems")
	end
	if m.Title then
		local t = Config.FindById(Config.Titles, m.Title)
		table.insert(what, "the title " .. (t and t.Name or m.Title))
	end
	if m.Skin then
		local skin = Store.Skins[m.Skin]
		table.insert(what, "the " .. (skin and skin.Name or m.Skin))
	end
	return string.format("Raid weeks: %d. Next: week %d gives %s", weeks, m.At, table.concat(what, " and "))
end

local function show(d)
	data = d
	if not d then
		return
	end
	nameLabel.Text = d.Name
	bannerPicture.Image = Art.Image("raid_banner_" .. tostring(d.Id)) or ""
	nameLabel.TextColor3 = d.Color
	panel:FindFirstChildOfClass("UIStroke").Color = d.Color
	whereLabel.Text = d.MapName .. " · Boss: " .. d.BossName
	if not d.Unlocked then
		weekLabel.Text = Raid.UnlockText .. ". You can join a friend's raid before that"
		weekLabel.TextColor3 = Ui.BAD
	elseif d.Cleared then
		weekLabel.Text = "Won this week · your best " .. Raid.Time(d.Best) .. (d.Rank and (" · your team is #" .. d.Rank) or "")
		weekLabel.TextColor3 = Color3.fromRGB(140, 255, 160)
	else
		weekLabel.Text = "Not won yet this week: your first win gives a Legendary chest"
		weekLabel.TextColor3 = Ui.GOLD
	end
	trackLabel.Text = trackText(d.Weeks or 0)
	for i, row in rows do
		local entry = d.Top and d.Top[i]
		if entry then
			row.Text = string.format("%d.  %s  ·  %s", i, Raid.Time(entry.Time), table.concat(entry.Names, ", "))
			row.TextColor3 = i == d.Rank and Ui.GOLD or Color3.new(1, 1, 1)
		elseif i == 1 then
			row.Text = d.Online and "Nobody has won it yet this week. Be the first!"
				or "The board shows in the live game"
			row.TextColor3 = Ui.TEXT_DIM
		else
			row.Text = ""
		end
	end
	local picked = GameState:GetAttribute("Mode") == "Raid"
	local inLobby = GameState:GetAttribute("State") == "Lobby"
	playButton.Visible = d.Unlocked and inLobby
	playButton.Text = picked and "Start the raid" or "Pick the raid"
end

local function refresh()
	local ok, d = pcall(function()
		return Remotes.GetRaid:InvokeServer()
	end)
	if ok then
		show(d)
	end
end

local function open()
	if not panel.Visible then
		panel.Visible = true
		Ui.pop(panel, 0.85)
	end
	refresh()
end

playButton.Activated:Connect(function()
	if GameState:GetAttribute("Mode") == "Raid" then
		panel.Visible = false
		Remotes.StartRun:FireServer()
	else
		Remotes.PickMode:FireServer("Raid")
	end
end)
GameState:GetAttributeChangedSignal("Mode"):Connect(function()
	if panel.Visible then
		show(data)
	end
end)
closeButton.Activated:Connect(function()
	panel.Visible = false
end)
Remotes.OpenPanel.OnClientEvent:Connect(function(name)
	if name == "Raid" then
		open()
	end
end)

-- controllers: the highlight jumps into the panel when it opens, B closes it
Ui.Gamepad.Panel(panel, { closeButton = closeButton })
-- on touch, Roblox's thumbstick and jump button hide while it is open
Ui.hideTouchControlsWhileOpen(panel)
