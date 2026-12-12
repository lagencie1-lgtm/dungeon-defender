-- The Season screen (battle pass): your season level, and a free and a paid
-- reward on every level to claim.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Store = require(ReplicatedStorage.Shared.Store)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local make, corner, stroke, label, button = Ui.make, Ui.corner, Ui.stroke, Ui.label, Ui.button

local player = Players.LocalPlayer
local S = Store.Season

local gui = make("ScreenGui", { Name = "SeasonHud", ResetOnSpawn = false, DisplayOrder = 3,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui })
Ui.fitRoot(gui, root, 924, 474)

local seasonButton, dot = require(script.Parent.Menu).Add("Season", "Season", 7)

local panel = make("Frame", { Size = UDim2.fromOffset(900, 450), Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.DARK, Visible = false, ZIndex = 30, Parent = root },
	{ corner(18), stroke(Color3.fromRGB(255, 120, 200), 3) })
label({ Size = UDim2.fromOffset(500, 34), Position = UDim2.fromOffset(16, 10), Text = S.Name,
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = panel })
local levelLabel = label({ Size = UDim2.fromOffset(400, 22), Position = UDim2.fromOffset(16, 48), Text = "",
	Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = panel })
local barBack = make("Frame", { Size = UDim2.fromOffset(400, 10), Position = UDim2.fromOffset(16, 76),
	BackgroundColor3 = Color3.fromRGB(50, 45, 60), ZIndex = 31, Parent = panel }, { corner(4) })
local bar = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(255, 120, 200), ZIndex = 32, Parent = barBack },
	{ corner(4) })
local passLabel = label({ Size = UDim2.fromOffset(360, 22), Position = UDim2.new(1, Ui.isTouch and -90 or -70, 0, 50), AnchorPoint = Vector2.new(1, 0),
	Text = "", TextColor3 = Ui.GOLD, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 31, Parent = panel })
local closeButton = button({ Size = UDim2.fromOffset(Ui.isTouch and 64 or 44, Ui.isTouch and 64 or 44), Position = UDim2.new(1, -12, 0, 8), AnchorPoint = Vector2.new(1, 0),
	Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 31, Parent = panel })
label({ Size = UDim2.fromOffset(60, 20), Position = UDim2.fromOffset(16, 178), Text = "FREE", Font = Enum.Font.GothamBlack,
	TextColor3 = Color3.fromRGB(120, 255, 160), ZIndex = 31, Parent = panel })
label({ Size = UDim2.fromOffset(60, 20), Position = UDim2.fromOffset(16, 318), Text = "PASS", Font = Enum.Font.GothamBlack,
	TextColor3 = Ui.GOLD, ZIndex = 31, Parent = panel })

local strip = make("ScrollingFrame", { Size = UDim2.new(1, -100, 0, 340), Position = UDim2.fromOffset(84, 98),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 8, ScrollingDirection = Enum.ScrollingDirection.X,
	AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(), ZIndex = 31, Parent = panel },
	{ make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }) })

local function rewardText(r)
	if r.Kind == "Gems" then
		return "x" .. r.Amount
	elseif r.Kind == "Gold" then
		return "x" .. r.Amount
	elseif r.Kind == "Skin" then
		return (Store.Skins[r.Id] and Store.Skins[r.Id].Name or r.Id) .. " skin"
	elseif r.Kind == "Title" then
		local t = Config.FindById(Config.Titles, r.Id)
		return "Title: " .. (t and t.Name or r.Id)
	end
	return "?"
end

local state = nil
-- touch: the Claim button takes the lower half of each reward card (32 high was 18 px on a small phone, device pass
-- 2026-12-12); the picture gets smaller to make room
local TAP = Ui.isTouch and 62 or 32
local PICTURE = Ui.isTouch and 40 or 60

local function rewardBox(column, reward, level, track, y)
	local claimed = state and (track == "Paid" and state.PaidClaimed[tostring(level)] or track == "Free" and state.Free[tostring(level)])
	local reached = state and state.Level >= level
	local locked = track == "Paid" and not (state and state.Paid)
	local box = make("Frame", { Size = UDim2.fromOffset(110, 134), Position = UDim2.fromOffset(0, y), ZIndex = 32,
		BackgroundColor3 = reward.Kind == "Skin" and Color3.fromRGB(80, 50, 110) or Ui.PANEL, Parent = column },
		{ corner(10), stroke(track == "Paid" and Ui.GOLD or Color3.fromRGB(120, 255, 160), claimed and 1 or 2) })
	-- the reward itself as a picture (gem pile, gold, a preview of the skin), its amount or name under it
	local pictureSlot = make("Frame", { Size = UDim2.fromOffset(PICTURE, PICTURE), Position = UDim2.new(0.5, 0, 0, 4),
		AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, ZIndex = 33, Parent = box })
	local _, hasPicture = Ui.rewardPicture(pictureSlot, reward, reward.Kind == "Skin" and Store.Skins[reward.Id] or nil, 33)
	local caption = label({ Size = UDim2.new(1, -8, 0, 22), Position = UDim2.fromOffset(4, PICTURE + 6), Text = rewardText(reward),
		TextWrapped = true, TextColor3 = reward.Kind == "Gems" and Ui.GEM or reward.Kind == "Gold" and Ui.GOLD or Color3.new(1, 1, 1),
		ZIndex = 33, Parent = box })
	if not hasPicture then
		caption.Size, caption.Position = UDim2.new(1, -8, 0, 134 - TAP - 16), UDim2.fromOffset(4, 6)
	end
	if claimed then
		box.BackgroundTransparency = 0.5 -- already yours: faded
	end
	local b = button({ Size = UDim2.new(1, -12, 0, TAP), Position = UDim2.new(0, 6, 1, -TAP - 6), ZIndex = 33, Parent = box,
		Text = claimed and "Got it" or (not reached and "Lv " .. level) or (locked and "Pass") or "Claim",
		BackgroundColor3 = (reached and not claimed and not locked) and Color3.fromRGB(60, 140, 60) or Color3.fromRGB(70, 70, 80) })
	Ui.evenText(b, 22) -- (scaled text filled the taller touch button with huge letters)
	b.Activated:Connect(function()
		local ok = Remotes.ClaimSeason:InvokeServer(level, track)
		if ok then
			Ui.playSound("Coin")
		end
	end)
end

local function refresh()
	if not state then
		return
	end
	levelLabel.Text = "Season level " .. state.Level .. " / " .. S.Levels .. " · " .. state.Xp .. "/" .. S.XpPerLevel
		.. " pass xp (waves, wins and quests)"
	bar.Size = UDim2.fromScale(state.Level >= S.Levels and 1 or math.clamp(state.Xp / S.XpPerLevel, 0, 1), 1)
	passLabel.Text = state.Paid and "Season Pass: active" or "Get the Season Pass in Shop > Robux"
	for _, child in strip:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for level = 1, S.Levels do
		local free, paid = Store.SeasonReward(level)
		local column = make("Frame", { Size = UDim2.fromOffset(110, 320), BackgroundTransparency = 1, LayoutOrder = level,
			ZIndex = 31, Parent = strip })
		label({ Size = UDim2.new(1, 0, 0, 20), Text = "Level " .. level, Font = Enum.Font.GothamBold,
			TextColor3 = state.Level >= level and Color3.new(1, 1, 1) or Ui.TEXT_DIM, ZIndex = 32, Parent = column })
		rewardBox(column, free, level, "Free", 26)
		rewardBox(column, paid, level, "Paid", 166)
	end
end

Remotes.Season.OnClientEvent:Connect(function(s)
	state = s
	if panel.Visible then
		refresh()
	end
end)
player:GetAttributeChangedSignal("SeasonReady"):Connect(function()
	dot.Visible = (player:GetAttribute("SeasonReady") or 0) > 0
end)

local function toggle()
	panel.Visible = not panel.Visible
	if panel.Visible then
		state = Remotes.GetSeason:InvokeServer() or state
		Ui.pop(panel, 0.85)
		refresh()
	end
end
seasonButton.Activated:Connect(toggle)
seasonButton.Press.Event:Connect(toggle)
closeButton.Activated:Connect(function()
	panel.Visible = false
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.K then
		toggle()
	elseif input.KeyCode == Enum.KeyCode.Q then
		panel.Visible = false
	end
end)

-- controllers: the highlight jumps into the panel when it opens, B closes it
Ui.Gamepad.Panel(panel, { closeButton = closeButton })
-- on touch, Roblox's thumbstick and jump button hide while it is open (its rows reach both bottom corners)
Ui.hideTouchControlsWhileOpen(panel)
