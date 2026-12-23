-- The game screen on each player's computer or phone: gold, waves, portal
-- health, defender buttons, placing/upgrading/selling, hero abilities, shop,
-- daily reward, banners, combos and screen shake.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ground = require(ReplicatedStorage.Shared.Ground)
local MapOutline = require(ReplicatedStorage.Shared.MapOutline)
local Memes = require(ReplicatedStorage.Shared.Memes)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local ShopLooks = require(script.Parent.ShopLooks)
local Store = require(ReplicatedStorage.Shared.Store)
local Items = require(ReplicatedStorage.Shared.Items)
local Mastery = require(ReplicatedStorage.Shared.Mastery)
local MarketplaceService = game:GetService("MarketplaceService")
local GameState = ReplicatedStorage:WaitForChild("GameState")

workspace:WaitForChild("Towers")

local player = Players.LocalPlayer
local make, corner, stroke, label, button = Ui.make, Ui.corner, Ui.stroke, Ui.label, Ui.button

-- Roblox's own player list (People, Gems, Best Wave, Wins) opens in the top-right corner on PC, tablets and TV, on
-- top of the mana and portal bars, Start wave and every panel's X (full check 2026-12-21: 330 pictures on 4 device
-- classes). It stays closed here; the same list is in Roblox's menu (People).
task.spawn(function()
	for _ = 1, 10 do
		if pcall(function()
			game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
		end) then
			break
		end
		task.wait(0.5)
	end
end)

-- phones and tablets get bigger buttons in different places
local isTouch = Ui.isTouch
-- touch sizes (scripts/device_pass.py "Tap": 44 px for buttons always on screen, 36 in a panel). The smallest
-- phone presets (Galaxy A06 / S25 Ultra, 338 px tall less Roblox's top bar) give this screen a scale of 0.58.
local HUD_TAP = 76 -- 76 x 0.58 = 44 px (the biggest size; fitTaps at the end sizes them to the phone)
local PANEL_TAP = isTouch and 64 or 44 -- 64 x 0.58 = 37 px
local ROW_H = isTouch and 76 or 64 -- a shop row round a PANEL_TAP button
local LIST_TOP = 56 + PANEL_TAP + 8 -- the shop list starts under the tab bar

-------------------------------------------------------------------------------
-- the screen, scaled to fit any size (phones get everything a bit smaller)
-------------------------------------------------------------------------------
local gui = make("ScreenGui", {
	Name = "RealmGuardiansHud",
	ResetOnSpawn = false,
	-- (above the side menu, 1: on phones the Menu button and the wallet covered the Shop's and the map table's
	-- titles, device pass 2026-12-12. The Shop shows its own gem count.)
	DisplayOrder = 2,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})
local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui })
Ui.fitRoot(gui, root, 930, 480)

-- red flash over the whole screen when the portal is hit
local flash = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 0, 0),
	BackgroundTransparency = 1, ZIndex = 50, Active = false, Parent = gui })

-------------------------------------------------------------------------------
-- top bar: wave, gold, portal health
-------------------------------------------------------------------------------
local top = make("Frame", {
	Name = "RunStatus",
	Size = UDim2.fromOffset(600, 64),
	Position = UDim2.new(0.5, 0, 0, 8),
	AnchorPoint = Vector2.new(0.5, 0),
	BackgroundColor3 = Ui.DARK,
	BackgroundTransparency = 0.15,
	Parent = root,
}, { corner(14), stroke() })
if isTouch then
	-- phones: the run bar at 80% size (the mobile test keeps 70% of the screen free for the game)
	make("UIScale", { Scale = 0.8, Parent = top })
	-- and up in the band of Roblox's top bar (its middle is free, Roblox's buttons sit at its left end): under it the
	-- bar covered 22-33% of the road ahead on phones (scripts/device_pass.py "Road", 2026-11-25). Its own screen keeps
	-- out of the notch and the home bar (DeviceSafeInsets), with the HUD's scale.
	local barGui = make("ScreenGui", { Name = "RunBar", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, Parent = player:WaitForChild("PlayerGui") })
	local barRoot = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = barGui })
	local barScale = make("UIScale", { Parent = barRoot })
	local hudScale = root:FindFirstChildOfClass("UIScale")
	local function follow()
		local scale = hudScale.Scale > 0 and hudScale.Scale or 1
		barScale.Scale = scale
		barRoot.Size = UDim2.fromScale(1 / scale, 1 / scale)
	end
	hudScale:GetPropertyChangedSignal("Scale"):Connect(follow)
	follow()
	top.Parent = barRoot
	top.Position = UDim2.new(0.5, 0, 0, 4)
else
	-- PC and controller: the run bar in the top-right corner, the Start wave and Speed buttons under it, so the
	-- road ahead in the middle stays clear (scripts/device_pass.py "Road": 21-38% was covered, 2026-11-25)
	top.Position = UDim2.new(1, -10, 0, 8)
	top.AnchorPoint = Vector2.new(1, 0)
end

local waveLabel = label({ Size = UDim2.fromOffset(160, 30), Position = UDim2.fromOffset(14, 6), Text = "Wave 0/10",
	TextXAlignment = Enum.TextXAlignment.Left, Parent = top })
-- (phones: the bar is drawn at 0.8 of the HUD's scale, so its small lines are 24-26 high there: 11-12 px on the
-- smallest phone, where 16-20 gave 7-9 px, full check 2026-12-21)
local stateLabel = label({ Size = UDim2.fromOffset(180, isTouch and 26 or 20), Position = UDim2.fromOffset(14, isTouch and 35 or 38), Text = "",
	TextColor3 = Ui.TEXT_DIM, Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left, Parent = top })
local goldLabel = label({ Size = UDim2.fromOffset(150, 30), Position = UDim2.fromOffset(200, 6), Text = "200 mana",
	TextColor3 = Ui.MANA, Parent = top })
local buildLabel = label({ Size = UDim2.fromOffset(isTouch and 164 or 150, isTouch and 26 or 18),
	Position = isTouch and UDim2.fromOffset(196, 35) or UDim2.fromOffset(200, 40), Text = "Build 0/30",
	Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, Parent = top })
local portalLabel = label({ Size = UDim2.fromOffset(220, isTouch and 24 or 16), Position = UDim2.fromOffset(366, isTouch and 3 or 6), Text = "Portal",
	Font = Enum.Font.Gotham, TextColor3 = Color3.fromRGB(200, 170, 255), Parent = top })
local portalBack = make("Frame", { Size = UDim2.fromOffset(220, isTouch and 30 or 24), Position = UDim2.fromOffset(366, isTouch and 29 or 26),
	BackgroundColor3 = Color3.fromRGB(50, 30, 40), Parent = top }, { corner(6) })
local portalFill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(150, 90, 255),
	Parent = portalBack }, { corner(6) })
local portalText = label({ Size = UDim2.fromScale(1, 0.85), Position = UDim2.fromScale(0, 0.08), Text = "100 / 100",
	ZIndex = 2, Parent = portalBack })

-- start wave + speed buttons under the bar
-- phones: a compact stack in the top-right corner, off the lane (it sat over the middle of the map before)
local controls = make("Frame", {
	Name = "WaveControls",
	Size = isTouch and UDim2.fromOffset(160, HUD_TAP * 2 + 12) or UDim2.fromOffset(330, 44),
	-- (phones: left of the ability column, which reaches up the right edge; PC and controller: under the run bar)
	Position = isTouch and UDim2.new(1, -118, 0, 8) or UDim2.new(1, -10, 0, 86),
	AnchorPoint = Vector2.new(1, 0),
	BackgroundTransparency = 1,
	Parent = root,
}, { make("UIListLayout", { FillDirection = isTouch and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal,
	Padding = UDim.new(0, 10), -- (touch: 6 read as one stuck-together block on the iPhone SE)
	HorizontalAlignment = Enum.HorizontalAlignment.Right }) })
local startButton = button({ Name = "StartWave", Size = UDim2.fromOffset(isTouch and 140 or 200, isTouch and HUD_TAP or 44), BackgroundColor3 = Color3.fromRGB(160, 60, 40),
	Text = isTouch and "Start wave" or "Start wave now", LayoutOrder = 1, Parent = controls })
local speedButton = button({ Name = "WaveSpeed", Size = UDim2.fromOffset(isTouch and 88 or 110, isTouch and HUD_TAP or 44), BackgroundColor3 = Color3.fromRGB(50, 90, 140),
	Text = "Speed 1x", LayoutOrder = 2, Parent = controls })

-- the difficulty's name, with the Mythic tier ("Mythic 3")
local function difficultyName()
	local id = GameState:GetAttribute("Difficulty") or "Normal"
	return Config.DifficultyFor(id, GameState:GetAttribute("Tier")).Name
end

-- difficulty picker, only before the first wave
-- (64 tall buttons: 37 px on the smallest phone, where 56 was 32 px; and with mouse or controller the line under each
-- name gets two rows: in one 18-high row "Just vibing. Weak loot · gems x0.5" was 8 px on a laptop and a 720p TV)
local diffPanel = make("Frame", {
	Size = UDim2.fromOffset(#Config.Difficulties * 156 + 12, 64 + 36),
	Position = UDim2.new(0.5, 0, 0, 132),
	AnchorPoint = Vector2.new(0.5, 0),
	BackgroundColor3 = Ui.DARK,
	BackgroundTransparency = 0.15,
	Parent = root,
}, { corner(12), stroke() })
label({ Name = "Header", Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 4), Text = "Pick a difficulty",
	Parent = diffPanel })
local diffButtons = {}
for i, diff in Config.Difficulties do
	local b = button({ Size = UDim2.fromOffset(148, 64), Position = UDim2.fromOffset(10 + (i - 1) * 156, 30),
		Text = "", BackgroundColor3 = Ui.PANEL, Parent = diffPanel })
	label({ Name = "Title", Size = UDim2.new(1, -10, 0, 26), Position = UDim2.fromOffset(5, 1), Text = diff.Name,
		TextColor3 = diff.Color, Parent = b })
	-- (touch: the line under each name was 6 px on a phone; the picked one's line shows in the header instead)
	label({ Name = "Sub", Size = UDim2.new(1, -8, 0, 34), Position = UDim2.fromOffset(4, 27), Visible = not isTouch,
		Text = diff.Subtitle .. " · gems x" .. diff.Gems, Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, TextWrapped = true,
		Parent = b })
	if isTouch then
		b.Title.Position = UDim2.fromOffset(5, 19)
	end
	b.Activated:Connect(function()
		Remotes.PickDifficulty:FireServer(diff.Id)
	end)
	diffButtons[diff.Id] = b
end

-------------------------------------------------------------------------------
-- left side: gems, shop, daily reward
-------------------------------------------------------------------------------
local Menu = require(script.Parent.Menu)
local shopButton = Menu.Add("Shop", "Shop", 1)
local dailyButton, dailyDot = Menu.Add("Daily", "Daily", 2)
local Icons = require(script.Parent.Icons)
local gemsLabel = label({ Size = UDim2.fromOffset(1, 1), Text = "", Visible = false, Parent = root }) -- gems show in the wallet now

-------------------------------------------------------------------------------
-- messages, banners and combo counter
-------------------------------------------------------------------------------
-- (6A: one short line at a time, never a stack over the middle of the fight)
local messages = make("Frame", {
	Size = UDim2.fromOffset(560, 56),
	-- (placed by refreshTop, clear of the road ahead: fixed at 160 down it lay on the road on tablets and TVs)
	Position = UDim2.new(0.5, 0, 0, 40),
	AnchorPoint = Vector2.new(0.5, 0),
	BackgroundTransparency = 1,
	Parent = root,
}, { make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 4) }) })

-- One line at a time, in the order they came (6A: one banner at a time). Two and three lines used to stack over the
-- fight, each 560 wide whatever its words: "A run takes 5 defenders..." covered 11-22% of the road (full check
-- 2026-12-21). A line is as wide as its words, wraps to a second row instead of shrinking, and makes room early
-- when the next one waits. (The queue lives in this block: the chunk is at Luau's 200-locals limit.)
local showMessage
do
	local queue, busy = {}, false
	local function run()
		while #queue > 0 do
			local item = table.remove(queue, 1)
			local size = isTouch and 21 or 19 -- (21 x 0.58 = 12 px on the smallest phone)
			-- (the wave button stands beside the line's rows on tablets: the line wraps before it. "This week: Goblin
			-- Gold Rush (+50% mana from every kill)" ran into "Start wave" on the old iPad, blind re-check 2026-12-22)
			local wide = 520
			if startButton.Visible and startButton.AbsoluteSize.X > 0 and messages.AbsoluteSize.X > 0
				and startButton.AbsolutePosition.Y < messages.AbsolutePosition.Y + messages.AbsoluteSize.Y
				and startButton.AbsolutePosition.Y + startButton.AbsoluteSize.Y > messages.AbsolutePosition.Y then
				local centre = messages.AbsolutePosition.X + messages.AbsoluteSize.X / 2
				local k = messages.AbsoluteSize.X / 560 -- (the HUD's scale: the frame is 560 units wide)
				if startButton.AbsolutePosition.X > centre then
					wide = math.clamp(2 * (startButton.AbsolutePosition.X - 10 - centre) / k - 20, 260, 520)
				end
			end
			local bounds = game:GetService("TextService"):GetTextSize(item[1], size, Enum.Font.GothamBold, Vector2.new(wide, 400))
			-- (two rows at most: a third would reach down to the hero)
			local l = label({ Size = UDim2.fromOffset(bounds.X + 20, math.min(bounds.Y, 2 * size + 4) + 6), Text = item[1],
				TextColor3 = item[2] or Color3.new(1, 1, 1), TextScaled = false, TextSize = size, TextWrapped = true,
				TextTruncate = Enum.TextTruncate.AtEnd, TextStrokeTransparency = 0.2, Parent = messages })
			Ui.pop(l, 1.15)
			local stay = 0
			while stay < 3.2 and not (stay >= 1 and #queue > 0) do
				stay += task.wait(0.1)
			end
			TweenService:Create(l, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.wait(0.3)
			l:Destroy()
		end
		busy = false
	end
	showMessage = function(text, color)
		if type(text) ~= "string" or text == "" then
			return
		end
		for _, item in queue do
			if item[1] == text then
				return -- (the same line twice in a row says nothing new)
			end
		end
		if #queue >= 3 then
			table.remove(queue, 1)
		end
		table.insert(queue, { text, typeof(color) == "Color3" and color or nil })
		if not busy then
			busy = true
			task.spawn(run)
		end
	end
end
Remotes.Notify.OnClientEvent:Connect(showMessage)

local banner = make("Frame", {
	Size = UDim2.fromOffset(800, 130),
	Position = UDim2.fromScale(0.5, 0.36),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = root,
})
local bannerTitle = label({ Size = UDim2.new(1, 0, 0, 80), Text = "", Font = Enum.Font.GothamBlack,
	TextStrokeTransparency = 0, TextStrokeColor3 = Color3.fromRGB(40, 10, 50), Parent = banner })
local bannerSub = label({ Size = UDim2.new(1, 0, 0, 36), Position = UDim2.fromOffset(0, 84), Text = "",
	TextColor3 = Color3.fromRGB(255, 230, 180), TextStrokeTransparency = 0.2, Parent = banner })
local bannerToken = 0

local function showBanner(title, subtitle, color)
	bannerToken += 1
	local my = bannerToken
	banner.Visible = true
	bannerTitle.Text = title
	bannerTitle.TextColor3 = color or Color3.new(1, 1, 1)
	bannerSub.Text = subtitle or ""
	bannerTitle.TextTransparency = 0
	bannerSub.TextTransparency = 0
	bannerTitle.TextStrokeTransparency = 0
	banner.Position = UDim2.fromScale(0.5, 0.3)
	TweenService:Create(banner, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.fromScale(0.5, 0.36) }):Play()
	Ui.pop(banner, 1.4)
	task.delay(2.4, function()
		if my ~= bannerToken then
			return
		end
		TweenService:Create(bannerTitle, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(bannerSub, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
		task.wait(0.5)
		if my == bannerToken then
			banner.Visible = false
		end
	end)
end

local comboLabel = label({
	Size = UDim2.fromOffset(200, 32),
	Position = isTouch and UDim2.new(1, -130, 0, 150) or UDim2.new(1, -16, 0, 160), -- phones: left of the ability column
	AnchorPoint = Vector2.new(1, 0),
	Text = "",
	Font = Enum.Font.GothamBlack,
	TextColor3 = Color3.fromRGB(255, 220, 90),
	TextStrokeTransparency = 0,
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = root,
})
local comboShout = label({
	Size = UDim2.fromOffset(300, 20),
	Position = UDim2.new(1, -16, 0, isTouch and 184 or 194),
	AnchorPoint = Vector2.new(1, 0),
	Text = "",
	TextColor3 = Color3.fromRGB(255, 140, 220),
	TextStrokeTransparency = 0.1,
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = root,
})

-------------------------------------------------------------------------------
-- screen shake
-------------------------------------------------------------------------------
local shakeAmount = 0
local lastShaken
local function shake(amount)
	shakeAmount = math.max(shakeAmount, amount)
end
RunService.RenderStepped:Connect(function(dt)
	if shakeAmount <= 0.01 then
		if lastShaken then
			lastShaken.CameraOffset = Vector3.zero
			lastShaken = nil
		end
		return
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		shakeAmount = 0
		return
	end
	if lastShaken and lastShaken ~= humanoid then
		lastShaken.CameraOffset = Vector3.zero
	end
	lastShaken = humanoid
	local strength = shakeAmount * (isTouch and 0.22 or 0.35)
	humanoid.CameraOffset = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * strength
	shakeAmount = math.max(0, shakeAmount - dt * 3)
end)

-------------------------------------------------------------------------------
-- defender buttons (bottom middle)
-------------------------------------------------------------------------------
-- (touch: six cards fit between the thumbstick and the jump button on the iPhone SE and the old iPad; fitTaps
-- below centres the bar in the room between them, device pass 2026-12-12)
-- (2026-12-18, the loadout: the bar has Config.Loadout.Size cards, so a phone's card is 106 wide instead of 90 in the
-- same room: 5 x 112 = 560 against 6 x 96 = 576)
local BUTTON_W = isTouch and 106 or 112
local BAR_GAP = isTouch and 6 or 8
local towerBar = make("Frame", {
	Name = "TowerBar",
	Size = UDim2.fromOffset(Config.Loadout.Size * (BUTTON_W + BAR_GAP), 100),
	Position = UDim2.new(0.5, 0, 1, isTouch and -14 or -10),
	AnchorPoint = Vector2.new(0.5, 1),
	BackgroundTransparency = 1,
	Parent = root,
}, { make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, BAR_GAP),
	-- (in Config.TowerOrder, as the 1-6 keys: without it the cards came out by name, Ballista first)
	SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom }) })

local owned = { Swords = {}, Titles = {}, Towers = {} }
local clearedMaps = {} -- [mapId][difficultyId] = true, from the "Cleared" attribute (refreshPlayer)
local towerButtons = {}
for i, towerType in Config.TowerOrder do
	local info = Config.Towers[towerType]
	local b = button({ Name = "Tower_" .. towerType, Size = UDim2.fromOffset(BUTTON_W, 100), Text = "", LayoutOrder = i,
		Parent = towerBar }) -- (named: the tutorial makes the Ranger card glow)
	-- (phones: a smaller picture, the name on up to two lines and the price, each at 11 px or more on the smallest
	-- phone, where an 18-high line came out at 6-10 px: full check 2026-12-21)
	-- (mouse and controller: the name on up to two rows as well, under a picture 12 smaller: "Bramble Barricade" in
	-- one 18-high row was 10 px on a 720p TV; up to 18, the least a 1080p TV asks)
	Icons.Draw(b, Config.TowerIcons[towerType], info.Color, { Name = "Icon", Size = UDim2.fromOffset(40, 40), Position = UDim2.new(0.5, -20, 0, 1) })
	local nameLabel = label({ Size = isTouch and UDim2.new(1, -4, 0, 38) or UDim2.new(1, -6, 0, 37),
		Position = isTouch and UDim2.fromOffset(2, 40) or UDim2.fromOffset(3, 41), Text = info.DisplayName,
		TextWrapped = true, Parent = b })
	make("UITextSizeConstraint", { MaxTextSize = isTouch and 20 or 18, Parent = nameLabel })
	local cost = label({ Size = isTouch and UDim2.new(1, -4, 0, 21) or UDim2.new(1, -10, 0, 18),
		Position = isTouch and UDim2.fromOffset(2, 78) or UDim2.fromOffset(5, 78),
		-- (touch: the mana price alone, at a readable size; "160 mana · 4 bp" shrank to 6 px on a phone)
		Text = isTouch and (info.Cost .. " mana") or (info.Cost .. " mana · " .. (Config.BuildPoints[towerType] or 0) .. " bp"),
		TextColor3 = Ui.MANA, Parent = b })
	if not isTouch then -- (keys 1-5 build the loadout's cards in their order: the number is set with the loadout, refreshTop)
		label({ Name = "KeyHint", Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -18, 0, -8), Text = tostring(i),
			BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(90, 70, 130), ZIndex = 3, Parent = b }, {})
	end
	local lock = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.6, Visible = false, ZIndex = 4, Parent = b }, { corner(10) })
	-- locked: the tower and its name stay visible under a light shade, a small lock in the corner, and below it the
	-- map that unlocks it (earned by play, never bought; tapping says "Win Cursed Forest to unlock the Ballista")
	Icons.Draw(lock, "Lock", Color3.fromRGB(230, 200, 140), { Size = UDim2.fromOffset(24, 24), Position = UDim2.new(1, -28, 0, 4), ZIndex = 5 })
	local unlockMap = info.UnlockMap and Config.Maps[info.UnlockMap]
	label({ Size = isTouch and UDim2.new(1, -4, 0, 21) or UDim2.new(1, -10, 0, 18),
		Position = isTouch and UDim2.fromOffset(2, 78) or UDim2.fromOffset(5, 78),
		Text = unlockMap and unlockMap.Name or "", TextColor3 = Ui.GOLD, ZIndex = 5, Parent = lock })
	towerButtons[towerType] = { button = b, cost = cost, lock = lock, name = nameLabel }
end

-- the unit on each build card (Summon screen, shared/Units): its name in its rarity's colour and a rim in that colour;
-- no unit = the plain defender as before
do
	local function refreshSquadCards()
		for towerType, card in towerButtons do
			local unit = require(ReplicatedStorage.Shared.Units).ById[player:GetAttribute("Squad_" .. towerType) or ""]
			card.name.Text = unit and unit.Name or Config.Towers[towerType].DisplayName
			card.name.TextColor3 = unit and Items.Rarities[unit.Rarity].Color or Color3.new(1, 1, 1)
			-- (its own icon too, shared/Units Icon; the picture is a square box named "Icon")
			local picture = card.button:FindFirstChild("Icon") and card.button.Icon:FindFirstChildOfClass("ImageLabel")
			local image = require(ReplicatedStorage.Shared.Art).Image(unit and require(ReplicatedStorage.Shared.Units).Icon(unit.Id)
				or Config.TowerIcons[towerType])
			if picture and image then
				picture.Image = image
			end
			local rim = card.button:FindFirstChildOfClass("UIStroke")
			if rim then
				if not card.rimColor then
					card.rimColor, card.rimThickness = rim.Color, rim.Thickness
				end
				rim.Color = unit and Items.Rarities[unit.Rarity].Color or card.rimColor
				rim.Thickness = unit and 3 or card.rimThickness
			end
		end
	end
	refreshSquadCards()
	-- (the pictures come in one by one after the start: once more for each unit's own icon)
	task.spawn(function()
		ReplicatedStorage:WaitForChild("ArtImages").AttributeChanged:Connect(function(name)
			if string.sub(name, 1, 5) == "unit_" then
				refreshSquadCards()
			end
		end)
	end)
	player.AttributeChanged:Connect(function(name)
		if string.sub(name, 1, 6) == "Squad_" then
			refreshSquadCards()
		end
	end)
end
-- a defender only some maps need (Config.TowerOnMap: the Hex Lantern) has its card on those maps only; with seven
-- cards a phone's bar shrinks to the width of six, so it still fits between the thumbstick and the jump button
-- (refreshTop sets both; no new local here: this chunk is at Luau's 200-locals limit)
make("UIScale", { Name = "CardFit", Parent = towerBar })

local function isUnlocked(towerType)
	local info = Config.Towers[towerType]
	return info ~= nil and Config.TowerUnlocked(towerType, clearedMaps, owned.Towers)
end

-------------------------------------------------------------------------------
-- hero panel and ability buttons
-------------------------------------------------------------------------------
local heroPanel = make("Frame", {
	Name = "HeroStatus",
	-- (phones: the portrait says who, the line says the level alone, at 11 px on the smallest phone; "Swordmaster  Lv 1"
	-- in one scaled line was 8 px there, full check 2026-12-21)
	Size = UDim2.fromOffset(isTouch and 150 or 230, 52),
	Position = isTouch and UDim2.fromOffset(10, 168) or UDim2.new(0, 10, 1, -132), -- (below the square Menu button)
	AnchorPoint = Vector2.new(0, 0),
	BackgroundColor3 = Ui.DARK,
	BackgroundTransparency = 0.15,
	Parent = root,
}, { corner(12), stroke() })
if isTouch then
	make("UIScale", { Scale = 0.8, Parent = heroPanel })
	-- the Menu button lives on its own screen with its own scale; on a narrow, tall screen (a 4:3 tablet, a Studio
	-- window of 750x635) it reached down past this panel's top (test/mobile: "menu covers hero status").
	-- Keep the panel just below it, wherever the two scales put them.
	local hudScale = root:FindFirstChildOfClass("UIScale")
	local function keepBelowMenu()
		local menuGui = player.PlayerGui:FindFirstChild("SideMenu")
		local open = menuGui and menuGui:FindFirstChild("OpenMenu", true)
		if not open or not hudScale or hudScale.Scale <= 0 then
			return
		end
		local bottom = open.AbsolutePosition.Y + open.AbsoluteSize.Y
		local y = (bottom - root.AbsolutePosition.Y) / hudScale.Scale + 6
		heroPanel.Position = UDim2.fromOffset(10, math.max(168, math.ceil(y)))
	end
	task.spawn(function()
		local menuGui = player.PlayerGui:WaitForChild("SideMenu", 30)
		local open = menuGui and menuGui:FindFirstChild("OpenMenu", true)
		if open then
			open:GetPropertyChangedSignal("AbsolutePosition"):Connect(keepBelowMenu)
			open:GetPropertyChangedSignal("AbsoluteSize"):Connect(keepBelowMenu)
		end
		root:GetPropertyChangedSignal("AbsoluteSize"):Connect(keepBelowMenu)
		root:GetPropertyChangedSignal("AbsolutePosition"):Connect(keepBelowMenu)
		keepBelowMenu()
		-- the open menu grid grows down over this panel (Lemp's phone, 2026-12-15: "Swordmaster Lv 1" sat on top of
		-- the Shop and Daily buttons). The grid is what the player looks at then, so the panel steps aside until the
		-- menu closes.
		local dock = menuGui and menuGui:FindFirstChild("Dock", true)
		if dock then
			local function followDock()
				heroPanel.Visible = not dock.Visible
			end
			dock:GetPropertyChangedSignal("Visible"):Connect(followDock)
			followDock()
		end
	end)
end
if not isTouch then
	-- with a controller the menu dock is taller (its "Up" badge) and the layout area 10% smaller (TV-safe), so the
	-- dock reached down over this panel's left end (scripts/device_pass.py Xbox sheet, 2026-11-25): then the panel
	-- moves right of the dock
	local hudScale = root:FindFirstChildOfClass("UIScale")
	local function clearDock()
		local menuGui = player.PlayerGui:FindFirstChild("SideMenu")
		local dock = menuGui and menuGui:FindFirstChild("Dock", true)
		local x = 10
		if dock and dock.Visible and hudScale and hudScale.Scale > 0 then
			local dockBottom = dock.AbsolutePosition.Y + dock.AbsoluteSize.Y
			if dockBottom > heroPanel.AbsolutePosition.Y - 4 then
				x = math.ceil((dock.AbsolutePosition.X + dock.AbsoluteSize.X - root.AbsolutePosition.X) / hudScale.Scale) + 8
			end
		end
		heroPanel.Position = UDim2.new(0, x, 1, -132)
	end
	task.spawn(function()
		local menuGui = player.PlayerGui:WaitForChild("SideMenu", 30)
		local dock = menuGui and menuGui:FindFirstChild("Dock", true)
		if dock then
			dock:GetPropertyChangedSignal("AbsoluteSize"):Connect(clearDock)
			dock:GetPropertyChangedSignal("AbsolutePosition"):Connect(clearDock)
		end
		root:GetPropertyChangedSignal("AbsoluteSize"):Connect(clearDock)
		clearDock()
	end)
end
local heroPortrait = Icons.Draw(heroPanel, Config.HeroIcons.Swordmaster, nil,
	{ Size = UDim2.fromOffset(46, 46), Position = UDim2.fromOffset(4, 3) })
local heroName = label({ Size = UDim2.new(1, -66, 0, isTouch and 27 or 24), Position = UDim2.fromOffset(56, isTouch and 2 or 4),
	Text = Config.Hero.Name .. "  Lv 1", TextXAlignment = Enum.TextXAlignment.Left, Parent = heroPanel })
local xpBack = make("Frame", { Size = UDim2.new(1, -66, 0, 10), Position = UDim2.fromOffset(56, 34),
	BackgroundColor3 = Color3.fromRGB(50, 45, 60), Parent = heroPanel }, { corner(4) })
local xpFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(110, 200, 255),
	Parent = xpBack }, { corner(4) })

local abilityHolder
if isTouch then
	-- a column on the right, above the jump button
	abilityHolder = make("Frame", {
		Size = UDim2.fromOffset(96, 286),
		Position = UDim2.new(1, -12, 1, -168),
		AnchorPoint = Vector2.new(1, 1),
		BackgroundTransparency = 1,
		Parent = root,
	}, { make("UIListLayout", { Padding = UDim.new(0, 12), VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Right }) })
	-- always above Roblox's jump button: it is 120 px and sits 210 px up on a tablet (70 px, 90 up on a phone), so
	-- on an iPad the column's lowest button lay on it (scripts/device_pass.py "Thumbs", 2026-11-25)
	local hudScale = root:FindFirstChildOfClass("UIScale")
	local function clearJump()
		local viewport = workspace.CurrentCamera.ViewportSize
		local jumpTop = math.min(viewport.X, viewport.Y) <= 500 and 90 or 210
		local scale = hudScale and hudScale.Scale > 0 and hudScale.Scale or 1
		abilityHolder.Position = UDim2.new(1, -12, 1, -math.max(168, math.ceil(jumpTop / scale) + 10))
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(clearJump)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(clearJump)
	if hudScale then
		hudScale:GetPropertyChangedSignal("Scale"):Connect(clearJump)
	end
	clearJump()
	task.delay(2, clearJump)
else
	abilityHolder = make("Frame", {
		Size = UDim2.fromOffset(230, 64),
		Position = UDim2.new(0, 10, 1, -64),
		BackgroundTransparency = 1,
		Parent = root,
	}, { make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }) })
end

local function abilityButton(text, key, order)
	local size = isTouch and UDim2.fromOffset(HUD_TAP, HUD_TAP) or UDim2.fromOffset(71, 58) -- 76 x 0.58 = 44 px on the smallest phone
	local b = button({ Size = size, Text = "", LayoutOrder = order, BackgroundColor3 = Color3.fromRGB(70, 50, 100),
		Parent = abilityHolder })
	if isTouch then
		b:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0.5, 0)
	end
	local nameLabel = label({ Size = UDim2.new(1, -8, 0.45, 0), Position = UDim2.fromScale(0, 0.12), AnchorPoint = Vector2.new(0, 0),
		Text = text, Parent = b })
	-- the painted ability icon (art/make_ability_icons.py); once it has loaded the word shrinks to a small caption
	local icon = make("ImageLabel", { Name = "AbilityIcon", BackgroundTransparency = 1, Size = UDim2.fromScale(0.62, 0.62),
		Position = UDim2.fromScale(0.5, 0.42), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 2, Visible = false, Parent = b })
	local images = ReplicatedStorage:WaitForChild("ArtImages")
	local function showIcon()
		local image = images:GetAttribute("ab_" .. string.lower(nameLabel.Text))
		icon.Image = image or ""
		icon.Visible = image ~= nil
		if image then
			-- (phones: 19 high and a little wider than the round button: 11 px on the smallest phone, 14 gave 8)
			nameLabel.Size = isTouch and UDim2.new(1, 8, 0, 19) or UDim2.new(1, -8, 0, 14)
			nameLabel.Position = isTouch and UDim2.new(0, -4, 1, -21) or UDim2.new(0, 4, 1, -34)
		else
			nameLabel.Size = UDim2.new(1, -8, 0.45, 0)
			nameLabel.Position = UDim2.fromScale(0, 0.12)
		end
	end
	nameLabel:GetPropertyChangedSignal("Text"):Connect(showIcon)
	images.AttributeChanged:Connect(showIcon)
	showIcon()
	if not isTouch then
		label({ Name = "KeyHint", Size = UDim2.new(1, -8, 0, 16), Position = UDim2.new(0, 4, 1, -20), Text = "[" .. key .. "]",
			Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, Parent = b })
	end
	local shade = make("Frame", { Size = UDim2.fromScale(1, 0), Position = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, ZIndex = 3, Parent = b },
		{ corner(isTouch and 46 or 8) })
	return b, shade, nameLabel
end
local attackButton, attackShade, attackName = abilityButton("Sword", "F", 3)
attackButton.Name = "PrimaryAttack"
local whirlButton, whirlShade, whirlName = abilityButton("Whirl", "E", 2)
local leapButton, leapShade, leapName = abilityButton("Leap", "R", 1)
if not isTouch then
	-- on PC the order left to right is Sword, Whirl, Leap
	attackButton.LayoutOrder, whirlButton.LayoutOrder, leapButton.LayoutOrder = 1, 2, 3
end

-------------------------------------------------------------------------------
-- defender info panel (shows when you click one of your defenders)
-------------------------------------------------------------------------------
-- (phones: 60-tall buttons, so upgrade and sell are at least 44 pixels on a small phone)
local INFO_BUTTON = isTouch and 66 or 38 -- 66 x the phone scale (0.69 on an iPhone 13) = 45 px
-- tower mastery: the next look's goal under the stats ("Veteran look  340 / 500 kills" and a bar), Config.TowerMastery
-- (a plain number, so the compiler folds it: this chunk is at Luau's 200-locals limit. Phones use 36, where its line
-- is 20 high: 11 px on the smallest phone)
local MASTERY_ROW = 30
local infoPanel = make("Frame", {
	Name = "TowerInfo",
	-- (touch: 320 wide, so two rows of 11 px hold a defender's numbers on the smallest phone; in 240 the nine newer
	-- defenders' lines came out at 6-9 px, loadout pass 2026-12-22)
	Size = UDim2.fromOffset(isTouch and 320 or 240, 100 + MASTERY_ROW + INFO_BUTTON * 2),
	-- (touch: under the wave buttons and 170 from the right edge, clear of Roblox's jump button on every phone)
	Position = isTouch and UDim2.new(1, -170, 0, 8 + HUD_TAP * 2 + 12 + 8) or UDim2.new(1, -44, 0.5, 0), -- (room for the B badge on its corner: "Circle" on a PlayStation is 72 wide)
	AnchorPoint = isTouch and Vector2.new(1, 0) or Vector2.new(1, 0.5),
	BackgroundColor3 = Ui.DARK,
	BackgroundTransparency = 0.1,
	Visible = false,
	Parent = root,
}, { corner(12), stroke() })
-- (touch: the title 2 lower and the two stat rows 46 high, 11 px on the smallest phone; 40 high gave 10)
local infoTitle = label({ Size = UDim2.new(1, -20, 0, isTouch and 24 or 26), Position = UDim2.fromOffset(10, 8), Text = "", Parent = infoPanel })
local infoStats = label({ Size = UDim2.new(1, -20, 0, isTouch and 46 or 40), Position = UDim2.fromOffset(10, isTouch and 32 or 36), Text = "",
	Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, TextWrapped = true, Parent = infoPanel })
local masteryRow = make("Frame", { Name = "Mastery", Size = UDim2.new(1, -20, 0, isTouch and 32 or MASTERY_ROW - 4), Position = UDim2.fromOffset(10, 78),
	BackgroundTransparency = 1, Parent = infoPanel })
local masteryText = label({ Name = "Text", Size = UDim2.new(1, 0, 0, isTouch and 20 or 16), Text = "", Font = Enum.Font.GothamBold,
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Ui.TEXT_DIM, Parent = masteryRow })
local masteryBar = make("Frame", { Name = "Bar", Size = UDim2.new(1, 0, 0, 6), Position = UDim2.fromOffset(0, isTouch and 24 or 19),
	BackgroundColor3 = Color3.fromRGB(20, 14, 10), BorderSizePixel = 0, Parent = masteryRow }, { corner(3) })
local masteryFill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Ui.GOLD,
	BorderSizePixel = 0, Parent = masteryBar }, { corner(3) })
local upgradeButton = button({ Name = "Upgrade", Size = UDim2.new(1, -20, 0, INFO_BUTTON), Position = UDim2.fromOffset(10, 82 + MASTERY_ROW),
	BackgroundColor3 = Color3.fromRGB(60, 130, 60), Text = "Upgrade", Parent = infoPanel })
local sellButton = button({ Name = "Sell", Size = UDim2.new(1, -20, 0, INFO_BUTTON), Position = UDim2.fromOffset(10, 90 + MASTERY_ROW + INFO_BUTTON),
	BackgroundColor3 = Color3.fromRGB(140, 50, 50), Text = "Sell", TextWrapped = true, Parent = infoPanel })
-- (2026-11-30, Lemp's roadmap) which goblin it shoots: each press steps First -> Strongest -> Flying (Config.TargetModes);
-- between Upgrade and Sell, so the d-pad goes Upgrade, Target, Sell and Sell stays the farthest from the thumb's first
-- press. Frost Crystal hits everything in range: no button, and the panel is one row shorter.
local targetButton = button({ Name = "Target", Size = UDim2.new(1, -20, 0, INFO_BUTTON), Position = UDim2.fromOffset(10, 90 + INFO_BUTTON),
	BackgroundColor3 = Color3.fromRGB(70, 90, 140), Text = "Target: First", TextWrapped = true, Visible = false, Parent = infoPanel })
local branchButtons = {} -- (filled below: the branch choice buttons)
local function layoutInfo(hasTarget, extra, tall)
	-- (extra: the tower mastery row's height above the buttons, 0 when it is hidden: no row, no gap)
	-- (tall: how much taller the two branch buttons are than Upgrade, so "Mountain Breaker" and its price stand on
	-- three rows at a readable size: on two it was 9 px on the smallest phone and 11 px on a 720p TV, loadout pass
	-- 2026-12-22. The rows under them move down by the same)
	extra = extra or 0
	tall = tall or 0
	targetButton.Visible = hasTarget
	-- (touch, with the mastery row: Target and Sell share one row, half as wide each. With three full rows Sell fell
	-- off a small Android's screen, 705 x 338: reviews/devices/android_old/Defender.png, 2026-12-03)
	local pair = isTouch and hasTarget and extra > 0
	local rows = (hasTarget and not pair) and 3 or 2
	-- (320 wide only where the HUD is drawn small, phones: on tablets and touch TVs 240 holds the same lines at 11 px
	-- or more, and at 320 the panel lay on 23-30% of the road ahead on a 720p touch screen, device pass 2026-12-22)
	local fit = root:FindFirstChildOfClass("UIScale")
	infoPanel.Size = UDim2.fromOffset(isTouch and fit and fit.Scale < 0.8 and 320 or 240,
		100 + extra + tall + INFO_BUTTON * rows + (rows - 2) * 8)
	upgradeButton.Position = UDim2.fromOffset(10, 82 + extra)
	local half, full = UDim2.new(0.5, -15, 0, INFO_BUTTON), UDim2.new(1, -20, 0, INFO_BUTTON)
	targetButton.Size = pair and half or full
	sellButton.Size = pair and half or full
	targetButton.Position = UDim2.fromOffset(10, 90 + extra + tall + INFO_BUTTON)
	sellButton.Position = pair and UDim2.new(0.5, 5, 0, 90 + extra + tall + INFO_BUTTON)
		or UDim2.fromOffset(10, 82 + extra + tall + (INFO_BUTTON + 8) * (rows - 1))
	for i, b in branchButtons do
		b.Position = i == 1 and UDim2.fromOffset(10, 82 + extra) or UDim2.new(0.5, 5, 0, 82 + extra)
		b.Size = UDim2.new(0.5, -15, 0, INFO_BUTTON + tall)
	end
end
-- the level 3 choice of a branching defender (the Oak Barricade): two buttons where Upgrade stands, picked by shape
-- and name (Thornwall left, Rootwall right); shown instead of Upgrade at the level before the last
for i = 1, 2 do
	branchButtons[i] = button({ Name = "Branch" .. i, Size = UDim2.new(0.5, -15, 0, INFO_BUTTON),
		Position = i == 1 and UDim2.fromOffset(10, 82) or UDim2.new(0.5, 5, 0, 82),
		BackgroundColor3 = Color3.fromRGB(60, 130, 60), Text = "", TextWrapped = true, Visible = false, Parent = infoPanel })
	-- (touch: what each choice does stands over its own button, two rows each; both in one block were 6-9 px)
	label({ Name = "BranchInfo" .. i, Size = UDim2.new(0.5, -15, 0, 46),
		Position = i == 1 and UDim2.fromOffset(10, 32) or UDim2.new(0.5, 5, 0, 32), Text = "", Font = Enum.Font.Gotham,
		TextColor3 = Ui.TEXT_DIM, TextWrapped = true, Visible = false, Parent = infoPanel },
		{ make("UITextSizeConstraint", { MaxTextSize = 20 }) })
end

-- phones: confirm where to build
-- (as tall as its buttons: at 54 the 74-tall touch buttons hung 20 below it, onto the defender cards and under the
-- tutorial's line, full check 2026-12-21)
local confirmBar = make("Frame", {
	Size = UDim2.fromOffset(330, isTouch and 74 or 54),
	Position = UDim2.new(0.5, 0, 1, -130),
	AnchorPoint = Vector2.new(0.5, 1),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = root,
}, { make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10),
	HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
local confirmButton = button({ Name = "ConfirmBuild", Size = UDim2.fromOffset(200, isTouch and 74 or 54), BackgroundColor3 = Color3.fromRGB(60, 140, 60),
	Text = "Build here", LayoutOrder = 1, Parent = confirmBar })
local cancelButton = button({ Name = "CancelBuild", Size = UDim2.fromOffset(120, isTouch and 74 or 54), BackgroundColor3 = Color3.fromRGB(140, 50, 50),
	Text = "Cancel", LayoutOrder = 2, Parent = confirmBar })
local tapHint = label({ Size = UDim2.fromOffset(400, 26), Position = UDim2.new(0.5, 0, 1, isTouch and -209 or -190), AnchorPoint = Vector2.new(0.5, 1),
	Text = "Tap the ground where it should go", TextStrokeTransparency = 0.3, Visible = false, Parent = root })
-- (touch: Build here and Cancel at least 44 px on every phone; 74 was 43 px on the Galaxy A06, tutorial pass
-- 2026-12-21. By name, not through the buttons' locals: this chunk is at Luau's limit of 200 registers.)
if isTouch then
	local hudScale = root:FindFirstChildOfClass("UIScale")
	local function fitConfirm()
		local scale = hudScale and hudScale.Scale > 0 and hudScale.Scale or 1
		local tall = math.max(74, math.ceil(44 / scale))
		confirmBar.ConfirmBuild.Size = UDim2.fromOffset(200, tall)
		confirmBar.CancelBuild.Size = UDim2.fromOffset(120, tall)
		confirmBar.Size = UDim2.fromOffset(330, tall)
	end
	if hudScale then
		hudScale:GetPropertyChangedSignal("Scale"):Connect(fitConfirm)
	end
	fitConfirm()
end

-------------------------------------------------------------------------------
-- in the hub: start a run and pick a map
-------------------------------------------------------------------------------
local lobbyBar = make("Frame", {
	Size = UDim2.fromOffset(520, isTouch and 76 or 60),
	Position = UDim2.new(0.5, isTouch and 24 or 0, 1, isTouch and -14 or -12), -- (touch: clear of the thumbstick)
	AnchorPoint = Vector2.new(0.5, 1),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = root,
}, { make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12),
	HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
local runButton = button({ Name = "StartRun", Size = UDim2.fromOffset(240, isTouch and 76 or 60), BackgroundColor3 = Color3.fromRGB(110, 60, 190),
	Text = "Start run", LayoutOrder = 1, Parent = lobbyBar })
local eventLabel = label({ Size = UDim2.fromOffset(760, 24), Position = UDim2.new(0.5, 0, 1, isTouch and -96 or -80), AnchorPoint = Vector2.new(0.5, 1),
	Text = "This week: " .. Config.WeeklyEvent().Name .. " · " .. Config.WeeklyEvent().Text, Visible = false,
	TextColor3 = Color3.fromRGB(255, 200, 120), TextStrokeTransparency = 0.2, Parent = root })
local mapButton = button({ Name = "PickMap", Size = UDim2.new(0.5, 0, 0, isTouch and 76 or 60), BackgroundColor3 = Color3.fromRGB(120, 80, 40),
	Text = "Map and difficulty", LayoutOrder = 2, Parent = lobbyBar })

-- The third menu row reaches the map selector on small phones. The two screens
-- scale separately, so measure the open dock in pixels before moving the bar.
if isTouch then
	local dock = player.PlayerGui.SideMenu.Root.Dock
	local hudScale = root:FindFirstChildOfClass("UIScale")
	local function fitLobbyBar()
		local scale = hudScale.Scale
		if scale <= 0 or root.AbsoluteSize.X <= 0 then return end
		local width, offset = 520, 24
		local barTop = root.AbsolutePosition.Y + root.AbsoluteSize.Y - (HUD_TAP + 14) * scale
		-- (the Plaza too, where the bar is "Back to Outpost" alone: it lay on the open menu's Guild tile on phones,
		-- full check 2026-12-21)
		if dock.Visible and dock.AbsolutePosition.Y + dock.AbsoluteSize.Y > barTop - 8 then
			local left = dock.AbsolutePosition.X + dock.AbsoluteSize.X - root.AbsolutePosition.X + 10
			local available = root.AbsoluteSize.X
			-- Share the remaining width on narrow screens. Both buttons keep their full tap height.
			width = math.clamp(math.floor((available - left - 10) / scale), 220, width)
			offset = math.max(offset, math.ceil((left - available / 2) / scale + width / 2))
		end
		lobbyBar.Size = UDim2.fromOffset(width, HUD_TAP)
		lobbyBar.Position = UDim2.new(0.5, offset, 1, -14)
		if not mapButton.Visible then
			lobbyBar.StartRun.Size = UDim2.fromOffset(math.min(300, width), HUD_TAP)
		end
	end
	dock:GetPropertyChangedSignal("Visible"):Connect(fitLobbyBar)
	dock:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitLobbyBar)
	dock:GetPropertyChangedSignal("AbsolutePosition"):Connect(fitLobbyBar)
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitLobbyBar)
	hudScale:GetPropertyChangedSignal("Scale"):Connect(fitLobbyBar)
	mapButton:GetPropertyChangedSignal("Visible"):Connect(fitLobbyBar)
	fitLobbyBar()
end

-- the modes: a grid of two columns beside the maps, each as tall as a map card (rows 36 high were 21 px on a phone)
local MODE_COLUMNS = 2
-- (phones, 2026-12-16 device pass on v90: with 5 maps the screen was 636 tall and ran off the bottom of a small phone,
-- whose HUD is 480 high (Ui.fitRoot 930x480). On touch it is 470 tall and the maps scroll, 3 and a bit in view.)
-- (one table, not more top-level locals: this chunk is at Luau's 200-locals limit)
local mapLayout = { panel = isTouch and 470 or 56 + math.max(#Config.MapOrder * 92, 32 + math.ceil(#Config.Modes / MODE_COLUMNS) * 92) + 120,
	modeStep = isTouch and 90 or 92, card = isTouch and 100 or 86 }
-- (touch: cards 14 taller, room for two lines of the map's rule at 11 px or more)
mapLayout.list = #Config.MapOrder * (mapLayout.card + 6) - 6
-- (touch: the difficulty stands under the maps only, 124 high with its two-line header, and the modes get the whole
-- right column: across the full width it lay on the fourth row of modes, the Raid of the Week, full check 2026-12-21)
mapLayout.view = mapLayout.panel - 56 - (isTouch and 130 or 120)
local mapPanel = make("Frame", {
	Size = UDim2.fromOffset(900, mapLayout.panel),
	Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Ui.DARK,
	Visible = false,
	ZIndex = 20,
	Parent = root,
}, { corner(18), stroke(Color3.fromRGB(255, 160, 80), 3) })
label({ Size = UDim2.new(1, -80, 0, 36), Position = UDim2.fromOffset(16, 10), Text = "Choose a map",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21, Parent = mapPanel })
local mapClose = button({ Size = UDim2.fromOffset(PANEL_TAP, PANEL_TAP), Position = UDim2.new(1, -12, 0, 8), AnchorPoint = Vector2.new(1, 0),
	Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 21, Parent = mapPanel })
do
local mapList = make("ScrollingFrame", { Name = "MapList", Size = UDim2.fromOffset(436, mapLayout.view), Position = UDim2.fromOffset(16, 56),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = isTouch and 8 or 0,
	ScrollBarImageColor3 = Color3.fromRGB(255, 160, 80), CanvasSize = UDim2.fromOffset(0, mapLayout.list),
	ScrollingDirection = Enum.ScrollingDirection.Y, ScrollingEnabled = mapLayout.view < mapLayout.list, ZIndex = 21,
	Parent = mapPanel })
local mapCards = {}
for i, mapId in Config.MapOrder do
	local info = Config.Maps[mapId]
	local b = button({ Size = UDim2.fromOffset(420, mapLayout.card), Position = UDim2.fromOffset(0, (i - 1) * (mapLayout.card + 6)), Text = "",
		BackgroundColor3 = Ui.PANEL, ZIndex = 21, Parent = mapList })
	mapCards[mapId] = b
	make("Frame", { Size = UDim2.new(0, 8, 1, -20), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = info.Color,
		ZIndex = 22, Parent = b }, { corner(4) })
	label({ Size = UDim2.new(1, -40, 0, 24), Position = UDim2.fromOffset(28, 4), Text = info.Name, TextColor3 = info.Color,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22, Parent = b })
	-- (two lines at a fixed size: scaled to one line, Map 4 and 5's rules shrank to 6 px on a phone)
	-- (phones: 19, and the boss line 20 high: 11 px on the smallest phone, where 17 and 18 gave 10)
	label({ Name = "Rule", Size = UDim2.new(1, -36, 0, isTouch and 40 or 36), Position = UDim2.fromOffset(28, isTouch and 28 or 29), Text = info.Description,
		TextScaled = false, TextWrapped = true, TextSize = isTouch and 19 or 16, TextYAlignment = Enum.TextYAlignment.Top,
		Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22, Parent = b })
	local statsLine = label({ Size = UDim2.new(1, -40, 0, isTouch and 21 or 18), Position = UDim2.new(0, 28, 1, isTouch and -23 or -20),
		Text = string.format("Goblin health x%.2f · gems x%.1f · better loot +%d", info.Health, info.Gems, info.ItemLevel),
		Font = Enum.Font.Gotham, TextColor3 = Ui.GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22, Parent = b })
	-- the boss's own reward instead, when it has one (Config.BossRewards): what it is, what it does, your meter
	local bossName = nil
	for _, wave in info.Waves do
		for _, group in ipairs(wave) do
			if Config.BossRewards[group.Enemy] then
				bossName = group.Enemy
			end
		end
	end
	if bossName then
		local reward = Config.BossRewards[bossName]
		local weapon = Items.WeaponTypes[reward.Item]
		local function showReward()
			local first = not player:GetAttribute("BossFirst_" .. bossName)
			local meter = string.format("meter %d/%d", player:GetAttribute("BossMeter_" .. bossName) or 0, reward.Meter)
			-- (touch: short, so it stays readable; the long line shrank to 6 px on a phone)
			statsLine.Text = isTouch and string.format("Boss: %s · %s", weapon.Name, first and "first win" or meter)
				-- (mouse and controller: "first win", not "first win takes it": the longest line was 11 px on a laptop)
				or string.format("Boss reward: %s (%s) · %s", weapon.Name, weapon.Short or "unique", first and "first win" or meter)
			statsLine.TextColor3 = Items.Rarities[reward.Rarity].Color
		end
		showReward()
		player:GetAttributeChangedSignal("BossMeter_" .. bossName):Connect(showReward)
		player:GetAttributeChangedSignal("BossFirst_" .. bossName):Connect(showReward)
	end
	b.Activated:Connect(function()
		Remotes.PickMap:FireServer(mapId)
		mapPanel.Visible = false
	end)
end
-- (touch: the rules at least 11 px on every phone; the Galaxy A06's HUD scale 0.58 made 17 into 10 px)
if isTouch then
	local hudScale = root:FindFirstChildOfClass("UIScale")
	local function fitRules()
		local size = math.max(17, math.ceil(11 / math.max(hudScale.Scale, 0.1)))
		for _, card in mapCards do
			card.Rule.TextSize = size
			card.Rule.Size = UDim2.new(1, -36, 0, 48)
		end
	end
	hudScale:GetPropertyChangedSignal("Scale"):Connect(fitRules)
	fitRules()
end
-- opening on a phone: the picked map in view (Map 4 and 5 sit below the fold)
mapPanel:GetPropertyChangedSignal("Visible"):Connect(function()
	local card = mapPanel.Visible and mapList.ScrollingEnabled and mapCards[GameState:GetAttribute("Map") or ""]
	if card then
		mapList.CanvasPosition = Vector2.new(0, math.clamp(card.Position.Y.Offset - mapLayout.card, 0, math.max(0, mapLayout.list - mapLayout.view)))
	end
end)
end
-- modes under the maps
do -- (a block: its locals don't count against the chunk's 200-locals limit)
local MODES_TOP = 52
label({ Size = UDim2.fromOffset(424, 28), Position = UDim2.fromOffset(460, MODES_TOP), Text = "Mode",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21, Parent = mapPanel })
local modeButtons = {}
for i, mode in Config.Modes do
	local column, row = (i - 1) % MODE_COLUMNS, (i - 1) // MODE_COLUMNS
	local b = button({ Size = UDim2.fromOffset(213, 86), Position = UDim2.fromOffset(460 + column * 217, MODES_TOP + 32 + row * mapLayout.modeStep),
		Text = "", BackgroundColor3 = Ui.PANEL, ZIndex = 21, Parent = mapPanel })
	label({ Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 6), Text = (mode.Name:gsub("^Challenge: ", "")),
		TextColor3 = mode.Challenge and Color3.fromRGB(255, 160, 90) or Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22, Parent = b })
	-- (fixed size, two lines: scaled text shrank the long ones to 6-8 px on a phone)
	label({ Size = UDim2.new(1, -16, 0, 46), Position = UDim2.fromOffset(8, 34), Text = mode.Raid and (require(ReplicatedStorage.Shared.Raid).ThisWeek().Name .. " · 1-4 heroes")
			or mode.Short or mode.Text, TextWrapped = true,
		TextScaled = false, TextSize = 20, Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 22, Parent = b })
	if mode.Raid then
		-- this week's painted raid banner behind the card's words (once uploaded: raid_banner_<raid id>), darkened so
		-- the text reads
		local bannerName = "raid_banner_" .. require(ReplicatedStorage.Shared.Raid).ThisWeek().Id
		local banner = make("ImageLabel", { Name = "RaidBanner", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Crop, ImageColor3 = Color3.fromRGB(120, 110, 100), ImageTransparency = 0.15,
			ZIndex = 21, Parent = b }, { corner(10) })
		local function showBanner()
			banner.Image = require(ReplicatedStorage.Shared.Art).Image(bannerName) or ""
		end
		showBanner()
		local images = ReplicatedStorage:FindFirstChild("ArtImages")
		if images then
			images:GetAttributeChangedSignal(string.lower(bannerName)):Connect(showBanner)
		end
	end
	b.Activated:Connect(function()
		Remotes.PickMode:FireServer(mode.Id)
	end)
	modeButtons[mode.Id] = b
end
-- difficulty lives here too, so it never covers the game
diffPanel.Parent = mapPanel
diffPanel.AnchorPoint = Vector2.zero
diffPanel.Position = UDim2.new(0, 16, 1, -114)
diffPanel.BackgroundTransparency = 1
diffPanel.Visible = true
if isTouch then
	-- the left column's width: five buttons of 82 (48 px on the smallest phone) and the picked one's line above them
	-- on two lines at a fixed size
	diffPanel.Size = UDim2.fromOffset(436, 118)
	diffPanel.Position = UDim2.new(0, 16, 1, -124)
	local header = diffPanel.Header
	header.Size = UDim2.new(1, 0, 0, 44)
	header.Position = UDim2.fromOffset(0, 0)
	header.TextScaled = false
	header.TextWrapped = true
	header.TextTruncate = Enum.TextTruncate.AtEnd
	header.TextYAlignment = Enum.TextYAlignment.Bottom
	for i, diff in Config.Difficulties do
		diffButtons[diff.Id].Size = UDim2.fromOffset(82, 64)
		diffButtons[diff.Id].Position = UDim2.fromOffset((i - 1) * 88.5, 50)
		diffButtons[diff.Id].Title.Size = UDim2.new(1, -6, 0, 26)
		diffButtons[diff.Id].Title.Position = UDim2.fromOffset(3, 19)
	end
	local hudScale = root:FindFirstChildOfClass("UIScale")
	local function fitHeader()
		header.TextSize = math.max(17, math.ceil(11 / math.max(hudScale.Scale, 0.1)))
	end
	hudScale:GetPropertyChangedSignal("Scale"):Connect(fitHeader)
	fitHeader()
end
-- (device pass 2026-12-16: at ZIndex 1 the screen's painted wood, a sibling at 20+, covered the difficulty buttons on
-- every device: Easy/Normal/Hard couldn't be seen or tapped in the map screen)
diffPanel.ZIndex = 22

local function refreshModes()
	local current = GameState:GetAttribute("Mode") or "Campaign"
	for id, b in modeButtons do
		local st = b:FindFirstChildOfClass("UIStroke")
		st.Color = id == current and Ui.GOLD or Color3.fromRGB(200, 160, 80)
		st.Thickness = id == current and 4 or 2
	end
end
GameState:GetAttributeChangedSignal("Mode"):Connect(refreshModes)
refreshModes()
end

mapButton.Activated:Connect(function()
	mapPanel.Visible = not mapPanel.Visible
end)

mapClose.Activated:Connect(function()
	mapPanel.Visible = false
end)
-- the Trading Plaza (its own place): no runs here, so the hub bar's one button takes you home through the gate
local function inPlaza()
	return ReplicatedStorage:GetAttribute("IsPlaza") == true
end
runButton.Activated:Connect(function()
	if inPlaza() then
		local ok, why = Remotes.TradeAction:InvokeServer("GoGame")
		if not ok and why then
			runButton.Text = tostring(why)
		end
		return
	end
	Remotes.StartRun:FireServer()
end)

-------------------------------------------------------------------------------
-- the next goal: always one clear thing to do next
-------------------------------------------------------------------------------
-- one short line at the top edge (in a run just under the wave bar), never a sentence over the hero
local goalLabel = label({ Name = "NextGoal", Size = UDim2.fromOffset(440, 18), Position = UDim2.new(0.5, 0, 0, 8), AnchorPoint = Vector2.new(0.5, 0),
	Text = "", TextColor3 = Color3.fromRGB(255, 235, 190), TextStrokeTransparency = 0.25, Parent = root })
-- a small dark-wood chip behind it, so the line reads over bright signs and sky
goalLabel.TextScaled = false
goalLabel.TextSize = 15 -- (touch: fitTaps below)
-- (one line, never wrapped: a wrapped line reports only its first row's width, so a short first measure never grew
-- back and the phone showed "Next: win a run to unlock the" with the last word hidden, film 2026-12-16)
goalLabel.TextWrapped = false
-- (its width from the words, measured: with AutomaticSize the iPhone SE and the old iPad reported the line as cut
-- off, device pass 2026-12-12)
goalLabel.Size = UDim2.fromOffset(0, 22)
local function fitGoal()
	local words = game:GetService("TextService"):GetTextSize(goalLabel.Text, goalLabel.TextSize, goalLabel.Font,
		Vector2.new(4000, 4000))
	-- (the measure can run before the font has loaded and come out short: the Plaza's line, which never changes,
	-- stayed cut at "...or tap" in every tour view, 2026-12-13; so the drawn text's own width counts too)
	local wide = math.max(words.X, goalLabel.TextBounds.X)
	-- (4% more: drawn at the phone's scale the letters come out a little wider than measured, and a 35-letter line
	-- was reported as cut off on the smallest phone, map 4 pass 2026-12-22)
	goalLabel.Size = UDim2.fromOffset(math.ceil(wide * 1.04) + 26, goalLabel.TextSize + 7)
	-- the Outpost and the Plaza: the chip is centred at the top edge. Where it would lie on the wallet (gems and
	-- gold, top-left, side menu) it starts just right of it: it covered the gold count on tablets, TV and PC (full
	-- check 2026-12-21). refreshTop marks the chip "AtTop" and puts it back in the middle first.
	if goalLabel:GetAttribute("AtTop") then
		local side = player.PlayerGui:FindFirstChild("SideMenu")
		local wallet = side and side:FindFirstChild("Wallet", true)
		local fit = root:FindFirstChildOfClass("UIScale")
		local own = goalLabel:FindFirstChildOfClass("UIScale")
		local k = fit and fit.Scale or 1
		local grow = own and own.Scale or 1
		local width = goalLabel.Size.X.Offset * k * grow
		local rootLeft, rootWide = root.AbsolutePosition.X, root.AbsoluteSize.X
		local beside = false
		if wallet and wallet.AbsoluteSize.X > 0 and rootWide > 0 then
			local edge = wallet.AbsolutePosition.X + wallet.AbsoluteSize.X + 10
			local chipTop = root.AbsolutePosition.Y + 8 * k
			local crosses = chipTop < wallet.AbsolutePosition.Y + wallet.AbsoluteSize.Y
				and chipTop + goalLabel.Size.Y.Offset * k * grow > wallet.AbsolutePosition.Y
			if crosses and rootLeft + rootWide / 2 - width / 2 < edge then
				-- (no room right of the wallet either: against the right edge, as far from the coins as it gets)
				local x = math.min(edge, rootLeft + rootWide - 8 - width)
				goalLabel.AnchorPoint = Vector2.new(0, 0)
				goalLabel.Position = UDim2.new(0, (x - rootLeft) / k, 0, 8)
				beside = true
			end
		end
		if not beside then
			goalLabel.AnchorPoint = Vector2.new(0.5, 0)
			goalLabel.Position = UDim2.new(0.5, 0, 0, 8)
		end
	end
end
goalLabel:GetPropertyChangedSignal("Text"):Connect(fitGoal)
goalLabel:GetPropertyChangedSignal("TextBounds"):Connect(fitGoal)
goalLabel:GetPropertyChangedSignal("TextFits"):Connect(function()
	if not goalLabel.TextFits then
		fitGoal()
	end
end)
goalLabel:GetPropertyChangedSignal("TextSize"):Connect(fitGoal)
goalLabel.BackgroundColor3 = Color3.fromRGB(58, 38, 24)
goalLabel.BackgroundTransparency = 0.12
make("UICorner", { CornerRadius = UDim.new(0, 8), Parent = goalLabel })
make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = goalLabel })
-- a new player's tutorial line is this same chip, a third bigger, so it reads at a glance next to the play
-- (the phone pictures in reviews/tutorial: at the normal size it was the smallest text on screen)
local goalScale = make("UIScale", { Scale = 1, Parent = goalLabel })
make("UIStroke", { Color = Color3.fromRGB(214, 170, 80), Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Parent = goalLabel })

local function nextGoal()
	-- a new player's tutorial step comes first: one short line here instead of a box over the game (Tutorial)
	if inPlaza() then
		-- (phones keep Trade inside Menu: "tap Trade" named a button that was not on screen, full check 2026-12-21)
		return isTouch and "Next: claim a stall, or tap Menu, then Trade"
			or (Ui.Gamepad.active and "Next: claim a stall, or open Trade in the menu" or "Next: claim a stall or click Trade")
	end
	local hint = player:GetAttribute("TutorialHint")
	if hint then
		return "Next: " .. hint
	end
	local s = GameState:GetAttribute("State")
	local mapId = GameState:GetAttribute("Map") or "CursedForest"
	local mapInfo = Config.Maps[mapId] or Config.Maps.CursedForest
	if s == "Lobby" then
		local free = player:GetAttribute("StatPointsFree") or 0
		if free > 0 then
			return "Next: spend your " .. free .. " stat point" .. (free == 1 and "" or "s") .. " (Heroes)"
		end
		if (player:GetAttribute("Wins") or 0) == 0 then
			return "Next: win a run to unlock the Engineer"
		end
		for _, towerType in Config.TowerOrder do
			if Config.TowerShown(towerType) and not isUnlocked(towerType) then
				return "Next: " .. string.lower(string.sub(Config.TowerUnlockText(towerType), 1, 1)) .. string.sub(Config.TowerUnlockText(towerType), 2)
					.. " to unlock the " .. Config.Towers[towerType].DisplayName
			end
		end
		if player:GetAttribute("FirstWinReady") then
			local rift = Config.Maps[Config.RiftMap()]
			return "Next: first win today gives double gold and a bonus chest" .. (rift and (" · Rift map: " .. rift.Name) or "")
		end
		local cleared = {}
		pcall(function()
			cleared = HttpService:JSONDecode(player:GetAttribute("Cleared") or "{}")[mapId] or {}
		end)
		for _, d in Config.Difficulties do
			if d.Id ~= "Easy" and not cleared[d.Id] then
				local unlocks = nil
				for _, other in Config.Difficulties do
					if other.Unlock == d.Id then
						unlocks = other.Name
					end
				end
				return "Next: beat " .. mapInfo.Name .. " on " .. d.Name .. (unlocks and (" to unlock " .. unlocks) or "")
			end
		end
		return "Next: try another map, or see how far you get in Endless"
	elseif s == "Break" or s == "Wave" then
		local wave = GameState:GetAttribute("Wave") or 0
		local maxWave = GameState:GetAttribute("MaxWave") or 10
		if maxWave == 0 then
			return "Goal: beat your best Endless wave (" .. (player:GetAttribute("BestEndless") or 0) .. ")"
		end
		if wave >= maxWave then
			return "Goal: defeat the boss!"
		end
		return "Survive " .. maxWave .. " waves, then beat the boss"
	end
	return ""
end

-------------------------------------------------------------------------------
-- end screen
-------------------------------------------------------------------------------
local endPanel = make("Frame", {
	Size = UDim2.fromOffset(460, 344),
	Position = UDim2.fromScale(0.5, 0.48),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Ui.DARK,
	Visible = false,
	ZIndex = 10,
	Parent = root,
}, { corner(18), stroke(Ui.GOLD, 3) })
local endTitle = label({ Size = UDim2.new(1, -20, 0, 70), Position = UDim2.fromOffset(10, 12), Text = "",
	Font = Enum.Font.GothamBlack, ZIndex = 11, Parent = endPanel })
local endMeme = label({ Size = UDim2.new(1, -20, 0, 28), Position = UDim2.fromOffset(10, 84), Text = "",
	TextColor3 = Color3.fromRGB(255, 160, 230), ZIndex = 11, Parent = endPanel })
local endText = label({ Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 118), Text = "",
	Font = Enum.Font.Gotham, ZIndex = 11, Parent = endPanel })
local endGems = label({ Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 148), Text = "",
	TextColor3 = Ui.GEM, ZIndex = 11, Parent = endPanel })
-- the next goal (6A: always a visible next goal; core loop blind test 2026-12-10): ItemService.NextGoal sets
-- "NextGoal" = { Text, Progress } a moment after the run ends
do -- (in a block: the Hud chunk is at Luau's 200-locals limit)
	-- (phones: 8 taller, its two texts 20 a row: 11 px on the smallest phone, they were 10)
	local goalCard = make("Frame", { Name = "NextGoal", Size = UDim2.new(1, -28, 0, isTouch and 78 or 70), Position = UDim2.fromOffset(14, isTouch and 178 or 182),
		BackgroundColor3 = Ui.PANEL, Visible = false, ZIndex = 11, Parent = endPanel }, { corner(10), stroke(Ui.GOLD, 2) })
	label({ Size = UDim2.new(1, -20, 0, isTouch and 20 or 18), Position = UDim2.fromOffset(10, isTouch and 4 or 5), Text = "NEXT GOAL", TextColor3 = Ui.GOLD,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = goalCard })
	local goalText = label({ Size = UDim2.new(1, -20, 0, isTouch and 40 or 36), Position = UDim2.fromOffset(10, 24), Text = "", TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = goalCard })
	local goalBar = make("Frame", { Size = UDim2.new(1, -20, 0, 8), Position = UDim2.new(0, 10, 1, -13), BackgroundColor3 = Ui.DARK,
		ZIndex = 12, Parent = goalCard }, { corner(4) })
	local goalFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Ui.GOLD, ZIndex = 13, Parent = goalBar }, { corner(4) })
	local function showGoal()
		local ok, goal = pcall(function()
			return HttpService:JSONDecode(player:GetAttribute("NextGoal") or "")
		end)
		local has = ok and type(goal) == "table" and type(goal.Text) == "string"
		if has and not goalCard.Visible then
			Ui.pop(goalCard, 0.85)
		end
		goalCard.Visible = has
		if has then
			goalText.Text = goal.Text
			goalFill.Size = UDim2.fromScale(math.clamp(tonumber(goal.Progress) or 0, 0, 1), 1)
		end
	end
	player:GetAttributeChangedSignal("NextGoal"):Connect(showGoal)
	showGoal()
end
local playAgainButton = button({ Size = UDim2.fromOffset(240, isTouch and 76 or 54), Position = UDim2.new(0.5, 0, 1, isTouch and -10 or -18),
	AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = Color3.fromRGB(100, 60, 170), Text = "Back to the Outpost", ZIndex = 11,
	Parent = endPanel })

-------------------------------------------------------------------------------
-- shop
-------------------------------------------------------------------------------
local shopPanel = make("Frame", {
	Name = "Shop",
	Size = UDim2.new(1, -28, 1, -32),
	Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Ui.DARK,
	Visible = false,
	ZIndex = 20,
	Parent = root,
}, { corner(18), stroke(Ui.GEM, 3), make("UISizeConstraint", { MaxSize = Vector2.new(780, 480) }) })
label({ Size = UDim2.new(1, -120, 0, 36), Position = UDim2.fromOffset(16, 10), Text = "Shop",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21, Parent = shopPanel })
local shopGems = label({ Size = UDim2.fromOffset(200, 30), Position = UDim2.new(1, -20 - PANEL_TAP - 8, 0, 14), AnchorPoint = Vector2.new(1, 0),
	Text = "0 gems", TextColor3 = Ui.GEM, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 21, Parent = shopPanel })
local shopClose = button({ Size = UDim2.fromOffset(PANEL_TAP, PANEL_TAP), Position = UDim2.new(1, -12, 0, 8), AnchorPoint = Vector2.new(1, 0),
	Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 21, Parent = shopPanel })
local tabBar = make("Frame", { Size = UDim2.new(1, isTouch and -32 - PANEL_TAP - 8 or -32, 0, isTouch and PANEL_TAP or 40),
	Position = UDim2.fromOffset(16, 56),
	BackgroundTransparency = 1, ZIndex = 21, Parent = shopPanel },
	-- (in LayoutOrder: by name the tabs came out Codes, Gear Looks, ... with Defenders last)
	{ make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder }) })
local list = make("ScrollingFrame", {
	Size = UDim2.new(1, -32, 1, -LIST_TOP - 12),
	Position = UDim2.fromOffset(16, LIST_TOP),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	ZIndex = 21,
	Parent = shopPanel,
}, { make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })

local shopTab = "Towers"
-- (gear looks moved to the Wardrobe on the Looks button, Looks.client.luau: wearing what you own is not shopping)
local TABS = { { Id = "Towers", Name = "Defenders" }, { Id = "Titles", Name = "Titles" },
	{ Id = "Skins", Name = "Skins" }, { Id = "Robux", Name = "Robux" }, { Id = "Codes", Name = "Codes" } }
local tabButtons = {}
local shopLooks = ShopLooks.new(shopPanel, list, showMessage, LIST_TOP, PANEL_TAP)

local function shopItems(kind)
	local items = {}
	if kind == "Towers" then
		-- every defender and how it is earned (none is sold: they unlock by winning maps)
		for _, towerType in Config.TowerOrder do
			local info = Config.Towers[towerType]
			if Config.TowerShown(towerType) then
				table.insert(items, { Id = towerType, Name = info.DisplayName, Text = info.Description, Color = info.Color,
					Unlocked = isUnlocked(towerType), UnlockText = Config.TowerUnlockText(towerType) })
			end
		end
	else
		for _, t in Config.Titles do
			table.insert(items, { Id = t.Id, Name = t.Name, Price = t.Price, RebirthOnly = t.SeasonOnly,
				Text = t.Source or (t.SeasonOnly and "Season reward") or "Shows over your head",
				Color = Color3.fromRGB(255, 200, 90) })
		end
	end
	return items
end

local refreshShop -- defined below

local function rowFor(kind, item, order, equippedId)
	local row = make("Frame", { Size = UDim2.new(1, -10, 0, ROW_H), BackgroundColor3 = Ui.PANEL, LayoutOrder = order,
		ZIndex = 22, Parent = list }, { corner(10) })
	make("Frame", { Size = UDim2.fromOffset(10, ROW_H - 20), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = item.Color,
		ZIndex = 23, Parent = row }, { corner(4) })
	label({ Size = UDim2.new(1, -200, 0, 26), Position = UDim2.fromOffset(30, 8), Text = item.Name,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23, Parent = row })
	-- (phones: up to two rows at 19-20, 11 px on the smallest phone; one scaled row 18 high gave 7-10 px, full check
	-- 2026-12-21)
	make("UITextSizeConstraint", { MaxTextSize = 20, Parent = label({
		Size = isTouch and UDim2.new(1, -200, 0, 40) or UDim2.new(1, -200, 0, 18), Position = UDim2.fromOffset(30, isTouch and 33 or 38),
		Text = item.Text, TextWrapped = isTouch, TextYAlignment = isTouch and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
		Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23, Parent = row }) })

	local isOwned = owned[kind] and owned[kind][item.Id] == true
	if kind == "Towers" then
		isOwned = item.Unlocked == true
	end
	local text, color
	if kind == "Towers" and not isOwned then
		text, color = item.UnlockText, Color3.fromRGB(70, 70, 80)
	elseif not isOwned and item.RebirthOnly then
		text, color = "Reward only", Color3.fromRGB(70, 70, 80)
	elseif not isOwned then
		text, color = item.Price == 0 and "Claim free" or ("Buy " .. item.Price .. " gems"), Color3.fromRGB(40, 120, 170)
	elseif kind == "Towers" then
		text, color = "Unlocked", Color3.fromRGB(60, 60, 70)
	elseif equippedId == item.Id then
		text, color = "Equipped", Color3.fromRGB(60, 60, 70)
	else
		text, color = "Equip", Color3.fromRGB(60, 130, 60)
	end
	local b = button({ Size = UDim2.fromOffset(150, PANEL_TAP), Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
		Text = text, BackgroundColor3 = color, ZIndex = 23, Parent = row })
	b.Activated:Connect(function()
		if kind == "Towers" then
			if not isOwned then
				showMessage(item.UnlockText .. " to unlock the " .. item.Name, Ui.GOLD)
			end
			return
		end
		if (not isOwned and item.RebirthOnly) or (isOwned and equippedId == item.Id) then
			return
		end
		local ok, reason
		if not isOwned then
			ok, reason = Remotes.BuyItem:InvokeServer(kind, item.Id)
			if ok then
				showMessage("You got " .. item.Name .. "!", Ui.GEM)
				Ui.playSound("Coin")
			end
		elseif kind ~= "Towers" then
			ok, reason = Remotes.EquipItem:InvokeServer(kind, item.Id)
		end
		if ok == false then
			showMessage(reason or "Can't do that", Ui.BAD)
		end
		task.wait(0.15)
		refreshShop()
	end)
end

function refreshShop()
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for id, b in tabButtons do
		b.BackgroundColor3 = id == shopTab and Color3.fromRGB(90, 70, 150) or Ui.PANEL
	end
	if shopTab == "Skins" then
		shopLooks.Show(shopTab)
		return
	end
	shopLooks.Hide()
	list.Position = UDim2.fromOffset(16, LIST_TOP)
	list.Size = UDim2.new(1, -32, 1, -LIST_TOP - 12)
	if shopTab == "Robux" then
		local order = 0
		local function robuxRow(name, text, price, id, isPass, ownedAlready)
			order += 1
			local row = make("Frame", { Size = UDim2.new(1, -10, 0, ROW_H), BackgroundColor3 = Ui.PANEL, LayoutOrder = order, ZIndex = 22,
				Parent = list }, { corner(10) })
			label({ Size = UDim2.new(1, -220, 0, 26), Position = UDim2.fromOffset(14, 8), Text = name,
				TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23, Parent = row })
			make("UITextSizeConstraint", { MaxTextSize = 20, Parent = label({
				Size = isTouch and UDim2.new(1, -220, 0, 40) or UDim2.new(1, -220, 0, 18), Position = UDim2.fromOffset(14, isTouch and 33 or 38),
				Text = text or "", TextWrapped = isTouch, TextYAlignment = isTouch and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
				Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23, Parent = row }) })
			local buttonText = ownedAlready and "Owned" or (id == 0 and "Coming soon" or ("R$ " .. price))
			local b = button({ Size = UDim2.fromOffset(160, PANEL_TAP), Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
				Text = buttonText, ZIndex = 23, Parent = row,
				BackgroundColor3 = (ownedAlready or id == 0) and Color3.fromRGB(70, 70, 80) or Color3.fromRGB(40, 150, 80) })
			b.Activated:Connect(function()
				if ownedAlready or id == 0 then
					return
				end
				if isPass then
					MarketplaceService:PromptGamePassPurchase(player, id)
				else
					MarketplaceService:PromptProductPurchase(player, id)
				end
			end)
		end
		for _, key in Store.GamePassOrder do
			local pass = Store.GamePasses[key]
			robuxRow(pass.Name .. " (pass)", pass.Text, pass.Price, pass.Id, true, player:GetAttribute("Pass" .. key) == true)
		end
		for _, key in Store.ProductOrder do
			local product = Store.Products[key]
			if not (product.Once and player:GetAttribute("StarterBought")) then
				-- (the Season Pass shows as owned while this month's pass is active: it could be bought twice)
				robuxRow(product.Name, product.Text, product.Price, product.Id, false,
					product.SeasonPass == true and player:GetAttribute("SeasonPaid") == true)
			end
		end
	elseif shopTab == "Codes" then
		local row = make("Frame", { Size = UDim2.new(1, -10, 0, ROW_H), BackgroundColor3 = Ui.PANEL, ZIndex = 22, Parent = list }, { corner(10) })
		local box = make("TextBox", { Size = UDim2.new(1, -190, 0, PANEL_TAP), Position = UDim2.fromOffset(10, 10), PlaceholderText = "Type a code",
			Text = "", ClearTextOnFocus = false, Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = Color3.new(1, 1, 1),
			BackgroundColor3 = Color3.fromRGB(30, 25, 40), ZIndex = 23, Parent = row }, { corner(8) })
		local go = button({ Size = UDim2.fromOffset(160, PANEL_TAP), Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
			Text = "Redeem", BackgroundColor3 = Color3.fromRGB(60, 130, 60), ZIndex = 23, Parent = row })
		local hint = make("Frame", { Size = UDim2.new(1, -10, 0, 40), BackgroundTransparency = 1, LayoutOrder = 2, ZIndex = 22, Parent = list })
		local hintText = label({ Size = UDim2.fromScale(1, 1), Text = "New codes come with every update!", Font = Enum.Font.Gotham,
			TextColor3 = Ui.TEXT_DIM, ZIndex = 23, Parent = hint })
		go.Activated:Connect(function()
			local ok, result = Remotes.RedeemCode:InvokeServer(box.Text)
			hintText.Text = ok and ("Code worked: " .. tostring(result)) or (result or "Didn't work")
			hintText.TextColor3 = ok and Ui.GEM or Ui.BAD
			if ok then
				Ui.playSound("Coin")
			end
		end)
	else
		local equipped = shopTab == "Titles" and player:GetAttribute("EquippedTitle")
		for i, item in shopItems(shopTab) do
			rowFor(shopTab, item, i, equipped)
		end
	end
end

for i, tab in TABS do
	local b = button({ Size = UDim2.new(1 / #TABS, -7, 1, 0), Name = tab.Id, Text = tab.Name, LayoutOrder = i, ZIndex = 22, Parent = tabBar })
	Ui.evenText(b, 22) -- (scaled text drew "Defenders" at half the size of the short tab words)
	local function selectTab()
		shopTab = tab.Id
		list.CanvasPosition = Vector2.zero
		refreshShop()
	end
	b.Activated:Connect(selectTab)
	make("BindableEvent", { Name = "Press", Parent = b }).Event:Connect(selectTab)
	tabButtons[tab.Id] = b
end

local function openShop(tab)
	shopTab = tab or shopTab
	shopPanel.Visible = true
	refreshShop()
	Ui.pop(shopPanel, 0.85)
end
shopButton.Activated:Connect(function()
	if shopPanel.Visible then
		shopPanel.Visible = false
	else
		openShop()
	end
end)
shopClose.Activated:Connect(function()
	shopPanel.Visible = false
end)
shopPanel:GetPropertyChangedSignal("Visible"):Connect(function()
	if not shopPanel.Visible then
		shopLooks.Hide()
	end
end)

-------------------------------------------------------------------------------
-- Rewards: the 30-day login calendar on the left, today's quests and their bonus chest on the right
-- (Lemp 2026-12-15: low daily gems, a bigger chest every 7 days in a row, a big one on day 30, and the daily
-- login and the daily quests visible together with what you have to do)
-------------------------------------------------------------------------------
-- (text: 11 px on the smallest phone, whose screen scale is 0.58, so 19 on touch; device pass rule "Text". PC and
-- TV 15: at 13 the days read 11 px on the 720p TV and 17 on the 1080p one, under the controller rule of 18 px at
-- 1080p, full check 2026-12-21; the days 4 taller so their pictures keep their size)
local T_SMALL, T_MED = isTouch and 19 or 15, isTouch and 21 or 17
local CAL_COLS, CAL_ROWS = 10, 3
local CELL_W, CELL_H, CELL_GAP = 50, isTouch and 72 or 68, 5
local CAL_W = CAL_COLS * CELL_W + (CAL_COLS - 1) * CELL_GAP -- 545
local SIDE_W = 280
local QROW = isTouch and 80 or 66
local TOP = isTouch and 8 + PANEL_TAP + 6 or 52
local dailyPanel = make("Frame", {
	Size = UDim2.fromOffset(16 + CAL_W + 14 + SIDE_W + 16, TOP + 32 + Config.QuestsPerDay * QROW + (isTouch and 74 or 64) + 20),
	Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Ui.DARK,
	Visible = false,
	Active = true, -- (taps on the board stay on the board)
	ZIndex = 20,
	Parent = root,
}, { corner(18), stroke(Ui.GOLD, 3) })
local dailyTitle = label({ Size = UDim2.fromOffset(200, 36), Position = UDim2.fromOffset(16, 10), Text = "Rewards",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21, Parent = dailyPanel })
local streakLabel = label({ Size = UDim2.fromOffset(380, T_SMALL + 2), Position = UDim2.fromOffset(150, 18), Text = "",
	TextSize = T_SMALL, TextScaled = false,
	Font = Enum.Font.GothamBold, TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21, Parent = dailyPanel })
-- (the day count starts just after the drawn title: at a fixed x it ran into "Rewards" on the phone, film 2026-12-16)
-- (TextBounds is in screen pixels, after the screen's UIScale: turned back into the panel's own units)
local function placeStreak()
	local toPanel = dailyTitle.AbsoluteSize.X > 0 and dailyTitle.Size.X.Offset / dailyTitle.AbsoluteSize.X or 1
	streakLabel.Position = UDim2.fromOffset(16 + math.max(dailyTitle.TextBounds.X * toPanel, 100) + 14, 18)
end
dailyTitle:GetPropertyChangedSignal("TextBounds"):Connect(placeStreak)
dailyTitle:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeStreak)
placeStreak()
local dailyClose = button({ Size = UDim2.fromOffset(PANEL_TAP, PANEL_TAP), Position = UDim2.new(1, -12, 0, 8), AnchorPoint = Vector2.new(1, 0),
	Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 21, Parent = dailyPanel })

-- the calendar: 30 small days, the 7th/14th/21st/28th and the 30th drawn as chests
local calendar = make("Frame", { Size = UDim2.fromOffset(CAL_W, CAL_ROWS * CELL_H + (CAL_ROWS - 1) * CELL_GAP),
	Position = UDim2.fromOffset(16, TOP), BackgroundTransparency = 1, ZIndex = 21, Parent = dailyPanel },
	{ make("UIGridLayout", { CellSize = UDim2.fromOffset(CELL_W, CELL_H), CellPadding = UDim2.fromOffset(CELL_GAP, CELL_GAP),
		FillDirectionMaxCells = CAL_COLS, SortOrder = Enum.SortOrder.LayoutOrder }) })
local dayBoxes = {}
for day, gift in Config.DailyCalendar do
	local box = make("Frame", { Name = "Day" .. day, BackgroundColor3 = Ui.PANEL, LayoutOrder = day, ZIndex = 22, Parent = calendar },
		{ corner(8), stroke() })
	-- (the day's number on top, the gems at the bottom: "Day" is in the title line, so the numbers stay big)
	label({ Size = UDim2.new(1, -4, 0, T_SMALL), Position = UDim2.fromOffset(2, 2), Text = tostring(day), TextSize = T_SMALL,
		TextScaled = false, Font = Enum.Font.GothamBold, ZIndex = 23, Parent = box })
	local pic = CELL_H - 2 * T_SMALL - 8
	local pictureSlot = make("Frame", { Size = UDim2.fromOffset(pic, pic), Position = UDim2.new(0.5, 0, 0, T_SMALL + 3),
		AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, ZIndex = 23, Parent = box })
	if gift.Skin then
		Ui.rewardPicture(pictureSlot, { Kind = "Skin", Id = gift.Skin }, Store.Skins[gift.Skin], 23)
	else
		-- (a chest on the big days, a few gems on the small ones)
		Ui.rewardPicture(pictureSlot, { Kind = "Gems", Amount = gift.Big and 999 or gift.Gems }, nil, 23)
	end
	label({ Size = UDim2.new(1, -4, 0, T_SMALL), Position = UDim2.new(0, 2, 1, -T_SMALL - 2), Text = tostring(gift.Gems),
		TextSize = T_SMALL, TextScaled = false, TextColor3 = Ui.GEM, ZIndex = 24, Parent = box })
	local check = make("Frame", { Name = "Done", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(20, 40, 25),
		BackgroundTransparency = 0.35, Visible = false, ZIndex = 25, Parent = box }, { corner(8) })
	Icons.Draw(check, "Check", Color3.fromRGB(130, 230, 130), { Size = UDim2.fromOffset(26, 26), Position = UDim2.new(0.5, -13, 0.5, -13) })
	dayBoxes[day] = { box = box, done = check }
end

-- under the calendar: what today brings, the next chest, and the claim button
local calBottom = TOP + calendar.Size.Y.Offset
local todayLabel = label({ Size = UDim2.fromOffset(CAL_W - 250, 2 * T_MED + 4), Position = UDim2.fromOffset(16, calBottom + 8), Text = "",
	TextSize = T_MED, TextScaled = false, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Ui.GOLD, ZIndex = 21, Parent = dailyPanel })
local nextLabel = label({ Size = UDim2.fromOffset(CAL_W - 250, 2 * T_SMALL + 4), Position = UDim2.fromOffset(16, calBottom + 12 + 2 * T_MED),
	Text = "", Font = Enum.Font.GothamBold, TextSize = T_SMALL, TextScaled = false, TextWrapped = true, TextColor3 = Ui.TEXT_DIM,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 21, Parent = dailyPanel })
local claimButton = button({ Size = UDim2.fromOffset(234, isTouch and PANEL_TAP or 54), Position = UDim2.fromOffset(16 + CAL_W, calBottom + 10),
	AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(60, 140, 60), Text = "Claim", ZIndex = 21, Parent = dailyPanel })

-- the right side: today's quests (the tasks) and the bonus chest for finishing all of them
local side = make("Frame", { Size = UDim2.new(0, SIDE_W, 1, -TOP - 14), Position = UDim2.new(1, -16, 0, TOP), AnchorPoint = Vector2.new(1, 0),
	BackgroundColor3 = Ui.PANEL, ZIndex = 21, Parent = dailyPanel }, { corner(12) })
label({ Size = UDim2.new(1, -16, 0, T_MED + 2), Position = UDim2.fromOffset(8, 5), Text = "Today's quests", TextSize = T_MED,
	TextScaled = false, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22, Parent = side })
local questRows = {}
for i = 1, Config.QuestsPerDay do
	local row = make("Frame", { Size = UDim2.new(1, -12, 0, QROW - 6), Position = UDim2.fromOffset(6, 32 + (i - 1) * QROW),
		BackgroundColor3 = Ui.DARK, ZIndex = 22, Parent = side }, { corner(8) })
	local text = label({ Size = UDim2.new(1, -96, 0, 2 * T_SMALL + 2), Position = UDim2.fromOffset(8, 3), Text = "", TextSize = T_SMALL,
		TextScaled = false, TextWrapped = true, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 23, Parent = row })
	local reward = label({ Size = UDim2.new(1, -96, 0, T_SMALL), Position = UDim2.fromOffset(8, 5 + 2 * T_SMALL), Text = "", TextSize = T_SMALL,
		TextScaled = false, Font = Enum.Font.Gotham, TextColor3 = Ui.GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23, Parent = row })
	local barBack = make("Frame", { Size = UDim2.new(1, -96, 0, 6), Position = UDim2.new(0, 8, 1, -9),
		BackgroundColor3 = Color3.fromRGB(50, 45, 60), ZIndex = 23, Parent = row }, { corner(3) })
	local bar = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(120, 220, 120), ZIndex = 24,
		Parent = barBack }, { corner(3) })
	-- (phones: PANEL_TAP high, 37 px on the smallest phone; at 48 the four claim buttons measured 46x28, full check 2026-12-21)
	local claim = button({ Size = UDim2.fromOffset(80, isTouch and PANEL_TAP or 40), Position = UDim2.new(1, -6, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
		Text = "", TextSize = T_MED, ZIndex = 23, Parent = row })
	questRows[i] = { text = text, reward = reward, bar = bar, claim = claim }
end
local bonusRow = make("Frame", { Size = UDim2.new(1, -12, 0, isTouch and 72 or 58), Position = UDim2.fromOffset(6, 32 + Config.QuestsPerDay * QROW),
	BackgroundColor3 = Color3.fromRGB(70, 52, 26), ZIndex = 22, Parent = side }, { corner(8), stroke(Ui.GOLD, 1.5) })
label({ Size = UDim2.new(1, -96, 0, 2 * T_SMALL + 2), Position = UDim2.fromOffset(8, 3), Text = "Bonus chest: finish all 3",
	TextSize = T_SMALL, TextScaled = false, TextWrapped = true, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 23, Parent = bonusRow })
label({ Size = UDim2.new(1, -96, 0, T_SMALL), Position = UDim2.fromOffset(8, 5 + 2 * T_SMALL),
	Text = Config.QuestBonus.Gems .. " gems, " .. Config.QuestBonus.Gold .. " gold", TextSize = T_SMALL, TextScaled = false,
	Font = Enum.Font.Gotham, TextColor3 = Ui.GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23, Parent = bonusRow })
local bonusClaim = button({ Size = UDim2.fromOffset(80, isTouch and PANEL_TAP or 40), Position = UDim2.new(1, -6, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
	Text = "", TextSize = T_MED, ZIndex = 23, Parent = bonusRow })

local questList, questBonus = {}, "Locked"
local GREEN, GREY = Color3.fromRGB(60, 140, 60), Color3.fromRGB(70, 70, 80)
local function showQuests()
	for i, r in questRows do
		local quest = questList[i]
		local info = quest and Config.FindById(Config.Quests, quest.Id)
		r.text.Parent.Visible = info ~= nil
		if info then
			r.text.Text = string.format(info.Text, info.Goal)
			r.reward.Text = info.Gems .. " gems, " .. info.Gold .. " gold"
			r.bar.Size = UDim2.fromScale(math.clamp(quest.Progress / info.Goal, 0, 1), 1)
			if quest.Claimed then
				r.claim.Text, r.claim.BackgroundColor3 = "Done", GREY
			elseif quest.Progress >= info.Goal then
				r.claim.Text, r.claim.BackgroundColor3 = "Claim!", GREEN
			else
				r.claim.Text, r.claim.BackgroundColor3 = quest.Progress .. "/" .. info.Goal, GREY
			end
		end
	end
	if questBonus == "Claimed" then
		bonusClaim.Text, bonusClaim.BackgroundColor3 = "Done", GREY
	elseif questBonus == "Ready" then
		bonusClaim.Text, bonusClaim.BackgroundColor3 = "Claim!", GREEN
	else
		local claimed = 0
		for _, quest in questList do
			claimed += quest.Claimed and 1 or 0
		end
		bonusClaim.Text, bonusClaim.BackgroundColor3 = claimed .. "/" .. #questList, GREY
	end
end
Remotes.Quests.OnClientEvent:Connect(function(list, bonus)
	questList, questBonus = list or {}, bonus or "Locked"
	showQuests()
end)
for i, r in questRows do
	r.claim.Activated:Connect(function()
		local ok, gold, gems = Remotes.ClaimQuest:InvokeServer(i)
		if ok then
			Ui.playSound("Coin")
			showMessage("+" .. gems .. " gems, +" .. gold .. " gold", Ui.GOLD)
		end
	end)
end
bonusClaim.Activated:Connect(function()
	local ok, gold, gems = Remotes.ClaimQuestBonus:InvokeServer()
	if ok then
		Ui.playSound("Coin")
		showBanner("QUEST BONUS", "+" .. gems .. " gems and " .. gold .. " gold", Ui.GOLD)
	elseif gold then
		showMessage(gold, Ui.BAD)
	end
end)

local function dailyReady()
	return os.time() >= (player:GetAttribute("DailyNextAt") or 0)
end

-- the day the calendar is on: the one you can claim now, or the last one you claimed
local function calendarState()
	local streak = player:GetAttribute("DailyStreak") or 0
	local nextAt = player:GetAttribute("DailyNextAt") or 0
	local ready = dailyReady()
	-- (missed more than DailyStreakHours: the calendar starts over at day 1)
	local broken = ready and streak > 0 and os.time() > nextAt + (Config.DailyStreakHours - Config.DailyCooldownHours) * 3600
	if broken then
		streak = 0
	end
	local doneInRound = streak > 0 and Config.CalendarDay(streak) or 0
	if ready and doneInRound == #Config.DailyCalendar then
		doneInRound = 0 -- (day 30 done: a new round starts)
	end
	return ready, doneInRound, broken
end

local function refreshDaily()
	local ready, done, broken = calendarState()
	local today = ready and done + 1 or done
	for day, d in dayBoxes do
		local s = d.box:FindFirstChildOfClass("UIStroke")
		local gift = Config.DailyCalendar[day]
		d.done.Visible = day <= done
		if day == today and ready then
			d.box.BackgroundColor3 = Color3.fromRGB(110, 80, 30)
			s.Color, s.Thickness = Ui.GOLD, 3
		elseif gift.Big then
			d.box.BackgroundColor3 = Color3.fromRGB(70, 52, 26)
			s.Color, s.Thickness = Color3.fromRGB(230, 180, 80), 2
		else
			d.box.BackgroundColor3 = Ui.PANEL
			s.Color, s.Thickness = Color3.fromRGB(150, 120, 70), 1
		end
	end
	-- today's gift in words, and the next chest as the goal to come back for
	local shownDay = math.max(today, 1)
	local gift = Config.DailyCalendar[shownDay]
	local words = gift.Gems .. " gems" .. (gift.Gold and (", " .. gift.Gold .. " gold") or "")
	if gift.Skin and not (Store.Skins[gift.Skin] and (player:GetAttribute("OwnedSkins") or ""):find('"' .. gift.Skin .. '"')) then
		words ..= " and a cape"
	end
	todayLabel.Text = (ready and "Today, day " or "Claimed day ") .. shownDay .. ": " .. words
	local nextBig
	for day = shownDay + 1, #Config.DailyCalendar do
		if Config.DailyCalendar[day].Big then
			nextBig = day
			break
		end
	end
	if nextBig then
		local big = Config.DailyCalendar[nextBig]
		nextLabel.Text = string.format("Next chest: day %d%s, %d more day%s in a row", nextBig, big.Skin and " with a cape" or "",
			nextBig - shownDay, nextBig - shownDay == 1 and "" or "s")
	else
		nextLabel.Text = "Day 30 done! The calendar starts again tomorrow."
	end
	streakLabel.Text = broken and "Missed a day: the calendar starts again" or ("Day " .. done .. " of 30")
	if ready then
		claimButton.Text = "Claim!"
		claimButton.BackgroundColor3 = GREEN
	else
		local left = math.max(0, (player:GetAttribute("DailyNextAt") or 0) - os.time())
		claimButton.Text = string.format("Next in %dh %dm", left // 3600, (left % 3600) // 60)
		claimButton.BackgroundColor3 = GREY
	end
	dailyDot.Visible = ready or (player:GetAttribute("QuestsReady") or 0) > 0
end
player:GetAttributeChangedSignal("QuestsReady"):Connect(refreshDaily)
player:GetAttributeChangedSignal("DailyNextAt"):Connect(refreshDaily)

local function openDaily()
	dailyPanel.Visible = true
	Ui.pop(dailyPanel, 0.9)
	refreshDaily()
	task.spawn(function()
		local list, bonus = Remotes.GetQuests:InvokeServer()
		questList, questBonus = list or {}, bonus or "Locked"
		showQuests()
	end)
end
-- (the side menu says "Rewards": calendar and quest bonus in one screen)
local dailyCaption = dailyButton:FindFirstChild("Caption")
if dailyCaption then
	dailyCaption.Text = "Rewards"
end

dailyButton.Press.Event:Connect(openDaily)
shopButton.Press.Event:Connect(function()
	openShop()
end)
dailyButton.Activated:Connect(function()
	if dailyPanel.Visible then
		dailyPanel.Visible = false
	else
		openDaily()
	end
end)
dailyClose.Activated:Connect(function()
	dailyPanel.Visible = false
end)
claimButton.Activated:Connect(function()
	local ok, result, gold, skin = Remotes.ClaimDaily:InvokeServer()
	if ok then
		local subtitle = skin and ("The " .. Store.Skins[skin].Name .. " is yours! Wear it in Looks.")
			or "Come back tomorrow for the next day!"
		showBanner("+" .. result .. " GEMS" .. ((gold or 0) > 0 and (" and " .. gold .. " GOLD") or ""), subtitle, Ui.GEM)
		Ui.playSound("Coin")
	else
		showMessage(result or "Not yet", Ui.BAD)
	end
	refreshDaily()
end)
task.spawn(function()
	refreshDaily()
	while true do
		task.wait(30)
		refreshDaily()
	end
end)
-- the Rewards screen opens by itself once per visit when today's gift waits, so the calendar and today's quests
-- are seen right away (Lemp 2026-12-15). Never during the tutorial, a run, or over another screen.
task.spawn(function()
	task.wait(4)
	for _ = 1, 30 do
		local inLobby = GameState:GetAttribute("State") == "Lobby"
		-- (never in the Plaza: players come to trade, and on a phone the screen covers the whole plaza; the place id
		-- too, as the server's IsPlaza flag can reach this client after the first look)
		if ReplicatedStorage:GetAttribute("IsPlaza") == true or (Config.PlazaPlaceId ~= 0 and game.PlaceId == Config.PlazaPlaceId) then
			return
		end
		if player:GetAttribute("TutorialDone") == true and inLobby then
			if dailyReady() and not Ui.anyPanelOpen() then
				openDaily()
			end
			return
		end
		task.wait(2)
	end
end)

-------------------------------------------------------------------------------
-- keep the screen up to date
-------------------------------------------------------------------------------
local lastGold = (player:GetAttribute("Mana") or GameState:GetAttribute("Gold") or 0)
local lastPortal = GameState:GetAttribute("PortalHealth") or 100
local lastWave = GameState:GetAttribute("Wave") or 0
local lastBoss = GameState:GetAttribute("BossAlert") or 0
local lastKills = GameState:GetAttribute("Kills") or 0
local combo, lastKillTime, comboStep = 0, 0, 0

local clearedJson, clearedMaps
local GOAL_SECONDS = 5
local goalShownText, goalHideAt = nil, 0
local function refreshTop()
	local gold = (player:GetAttribute("Mana") or GameState:GetAttribute("Gold") or 0)
	goldLabel.Text = math.floor(gold) .. " mana"
	-- (co-op: your own mana and Build Points, State on the server; the team's totals before the run sets them)
	local used = player:GetAttribute("BuildUsed") or GameState:GetAttribute("BuildUsed") or 0
	local maxBuild = player:GetAttribute("BuildMax") or GameState:GetAttribute("BuildMax") or Config.BuildLimit
	buildLabel.Text = (isTouch and "Build " or "Build Points ") .. used .. "/" .. maxBuild -- (phones: short, so it stays 11 px)
	buildLabel.TextColor3 = used >= maxBuild and Ui.BAD or Ui.TEXT_DIM
	if gold > lastGold then
		Ui.pop(goldLabel, 1.15)
	end
	lastGold = gold

	local wave = GameState:GetAttribute("Wave") or 0
	local maxWave = GameState:GetAttribute("MaxWave") or 10
	waveLabel.Text = maxWave == 0 and ("Wave " .. wave .. " (Endless)") or ("Wave " .. wave .. "/" .. maxWave)
	if wave > lastWave and wave > 0 then
		local maxWave = GameState:GetAttribute("MaxWave") or 10
		showBanner(wave == maxWave and "FINAL WAVE" or "WAVE " .. wave, GameState:GetAttribute("WaveTitle") or "",
			wave == maxWave and Color3.fromRGB(255, 90, 90) or Color3.fromRGB(255, 200, 90))
	end
	lastWave = wave

	local boss = GameState:GetAttribute("BossAlert") or 0
	if boss > lastBoss then
		task.delay(1.5, function()
			showBanner("BOSS INCOMING", "The boss has entered the chat", Color3.fromRGB(220, 120, 255))
			shake(0.6)
		end)
	end
	lastBoss = boss

	local hp = GameState:GetAttribute("PortalHealth") or 0
	local maxHp = GameState:GetAttribute("MaxPortalHealth") or 100
	portalFill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
	portalFill.BackgroundColor3 = hp / maxHp > 0.3 and Color3.fromRGB(150, 90, 255) or Color3.fromRGB(255, 70, 90)
	portalText.Text = hp .. " / " .. maxHp
	if hp < lastPortal then
		flash.BackgroundTransparency = 0.65
		TweenService:Create(flash, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		shake(0.35)
		Ui.pop(portalBack, 1.1)
		if math.random() < 0.25 then
			showMessage(Memes.Pick(Memes.Portal), Ui.BAD)
		end
	end
	lastPortal = hp

	-- combo: kills that happen close together
	local kills = GameState:GetAttribute("Kills") or 0
	if kills > lastKills then
		local now = os.clock()
		if now - lastKillTime < 1.6 then
			combo += kills - lastKills
		else
			combo = kills - lastKills
			comboStep = 0
		end
		lastKillTime = now
		if combo >= 3 then
			comboLabel.Text = "x" .. combo .. " COMBO"
			comboLabel.TextTransparency = 0
			comboLabel.TextStrokeTransparency = 0
			Ui.pop(comboLabel, 1.2)
		end
		local shout = Memes.Combo[comboStep + 1]
		if shout and combo >= shout.Count then
			comboStep += 1
			comboShout.Text = shout.Text
			comboShout.TextTransparency = 0
			comboShout.TextStrokeTransparency = 0.1
			Ui.pop(comboShout, 1.4)
		end
	end
	lastKills = kills

	local s = GameState:GetAttribute("State")
	local mapId = GameState:GetAttribute("Map") or "CursedForest"
	if mapId ~= Config.CurrentMap then
		Config.SetMap(mapId) -- so the build ghost knows the new path
	end
	local inLobby = s == "Lobby"
	local loading = GameState:GetAttribute("LoadingRun") == true
	lobbyBar.Visible = inLobby
	local plaza = inPlaza()
	mapButton.Visible = not plaza
	runButton.Text = plaza and "Back to Outpost" or loading and "Preparing battlefield…" or "Start run"
	runButton.Size = plaza and UDim2.fromOffset(math.min(300, lobbyBar.Size.X.Offset), isTouch and HUD_TAP or 60)
		or UDim2.new(0.5, -20, 0, isTouch and HUD_TAP or 60)
	runButton.Interactable = not loading
	mapButton.Interactable = not loading
	if isTouch then
		top.Size = UDim2.fromOffset(inLobby and 322 or 600, 64)
		stateLabel.Size = UDim2.fromOffset(inLobby and 290 or 180, 26)
		goldLabel.Visible = not inLobby
		buildLabel.Visible = not inLobby
		portalLabel.Visible = not inLobby
		abilityHolder.Visible = not inLobby
	end
	-- the weekly twist is announced when a run starts; on a phone its line only covered the hub
	eventLabel.Visible = inLobby and not isTouch and not plaza
	goalLabel.Text = nextGoal()
	local showGoal = goalLabel.Text ~= ""
	-- phones in a run: the chip sits over the road ahead (a wall 30 studs down the road was hidden), so it shows
	-- for GOAL_SECONDS when the goal changes, then leaves the road to the game (the wave bar still says the goal)
	if isTouch and not inLobby and showGoal and not player:GetAttribute("TutorialHint") then
		if goalLabel.Text ~= goalShownText then
			goalShownText = goalLabel.Text
			goalHideAt = os.clock() + GOAL_SECONDS
			task.delay(GOAL_SECONDS + 0.1, refreshTop)
		end
		showGoal = os.clock() < goalHideAt
	end
	-- (phones: one thing at a time at the bottom: the line hides while a defender's panel is open, it lay on its
	-- Target button)
	goalLabel.Visible = showGoal and not (isTouch and not inLobby and infoPanel.Visible)
	goalScale.Scale = player:GetAttribute("TutorialHint") and 1.35 or 1
	-- (in a run on PC and controller: at the top, just left of the run bar in the corner; under it the chip lay on the
	-- road ahead)
	goalLabel.AnchorPoint = (inLobby or isTouch) and Vector2.new(0.5, 0) or Vector2.new(1, 0)
	goalLabel.Position = inLobby and UDim2.new(0.5, 0, 0, 8)
		or (isTouch and UDim2.new(0.5, 0, 0, 60) or UDim2.new(1, -10 - 600 - 10, 0, 8))
	goalLabel:SetAttribute("AtTop", inLobby)
	if not inLobby and not isTouch then
		-- (a run on PC and controller: the chip grows to the left of the run bar; the tutorial's bigger chip reached
		-- past the TV-safe edge (the middle 90%) on the 720p TV, full check 2026-12-21. It grows only as far as fits)
		fitGoal() -- (its width for the words just set)
		local k = root:FindFirstChildOfClass("UIScale") and root:FindFirstChildOfClass("UIScale").Scale or 1
		local safeLeft = Ui.Gamepad.active and workspace.CurrentCamera.ViewportSize.X * 0.05 or 8
		local room = root.AbsolutePosition.X + root.AbsoluteSize.X - 620 * k - safeLeft
		local wide = goalLabel.Size.X.Offset * k
		if wide > 0 and wide * goalScale.Scale > room then
			goalScale.Scale = math.max(1, room / wide)
		end
	end
	-- messages. The Outpost: under the next-goal line. A run: clear of the road ahead (the middle of the screen, 18-45%
	-- down, the device pass's "Road" check): above it, under the run bar, where two rows fit (PC), else just under it
	-- (phones, tablets, TV), which is still above the hero's head
	if inLobby then
		messages.Position = UDim2.new(0.5, 0, 0, 40)
	else
		local fit = root:FindFirstChildOfClass("UIScale")
		local k = fit and fit.Scale > 0 and fit.Scale or 1
		local inset = game:GetService("GuiService"):GetGuiInset().Y
		local high = workspace.CurrentCamera.ViewportSize.Y
		local rootTop = root.AbsolutePosition.Y + inset
		local y = isTouch and rootTop + 4 or (top.AbsolutePosition.Y + top.AbsoluteSize.Y + inset + 6)
		if y + 56 * k > high * 0.18 then
			y = high * 0.45 + 4
		end
		messages.Position = UDim2.new(0.5, 0, 0, math.floor((y - rootTop) / k))
	end
	if inLobby then
		fitGoal() -- (steps aside from the wallet)
	end
	-- phones in a run: the tutorial line sits just above the defender cards, where its next tap is, and leaves the
	-- road ahead clear (up top it covered 14-18% of it, device pass 2026-12-12)
	if isTouch and not inLobby then
		goalLabel.AnchorPoint = Vector2.new(0.5, 1)
		goalLabel.Position = UDim2.new(towerBar.Position.X.Scale, towerBar.Position.X.Offset, 1, -14 - 100 - 10)
		-- (while a spot is picked, Build here and Cancel stand there: the line goes just above them, in the place of
		-- the placing hint, which steps aside. "Next: tap Build here" lay on both buttons on every device, full check
		-- 2026-12-21)
		local overConfirm = confirmBar.Visible and goalLabel.Visible
		if overConfirm then
			goalLabel.Position = UDim2.new(0.5, 0, 1, confirmBar.Position.Y.Offset - confirmBar.Size.Y.Offset - 8)
		end
		tapHint.TextTransparency = overConfirm and 1 or 0
		tapHint.TextStrokeTransparency = overConfirm and 1 or 0.3
	end
	-- (small phones: a picked defender's panel reaches down to the cards and lay on Storm Obelisk and Ballista; the
	-- cards step aside while it is open, one thing at a time)
	local smallPhone = isTouch and math.min(workspace.CurrentCamera.ViewportSize.X, workspace.CurrentCamera.ViewportSize.Y) <= 500
	towerBar.Visible = not inLobby and not (smallPhone and infoPanel.Visible)
	top.Visible = not inLobby
	portalBack.Visible = not inLobby
	-- Start wave: in a break, or on top of a wave once all its monsters are out (Config.EarlyCall); it says the mana
	-- that calling early pays, so the choice is visible
	startButton.Visible = s == "Break" or (s == "Wave" and GameState:GetAttribute("CanCallEarly") == true)
	if startButton.Visible then
		local bonus = Config.EarlyCallBonus((GameState:GetAttribute("Wave") or 0) + 1, GameState:GetAttribute("NextWaveIn"), s == "Wave")
		if s == "Wave" then
			startButton.Text = isTouch and ("Next wave +" .. bonus) or ("Call next wave · +" .. bonus .. " mana")
		elseif bonus > 0 then
			startButton.Text = isTouch and ("Start +" .. bonus) or ("Start wave now · +" .. bonus .. " mana")
		else
			startButton.Text = isTouch and "Start wave" or "Start wave now"
		end
	end
	speedButton.Visible = s == "Break" or s == "Wave"
	local speed = GameState:GetAttribute("Speed") or 1
	speedButton.Text = isTouch and (speed .. "x speed") or ("Speed " .. speed .. "x")
	if inLobby then
		local mapInfo = Config.Maps[mapId] or Config.Maps.CursedForest
		waveLabel.Text = inPlaza() and "Trading Plaza" or "The Outpost"
		local modeInfo = Config.FindById(Config.Modes, GameState:GetAttribute("Mode") or "Campaign")
		stateLabel.Text = mapInfo.Name .. " · " .. difficultyName()
			.. (modeInfo and modeInfo.Id ~= "Campaign" and (" · " .. modeInfo.Name) or "")
			.. (mapId == Config.RiftMap() and " · Rift map: double drops" or "")
		if inPlaza() then
			stateLabel.Text = "Trade, show your stall, meet players"
		end

		mapButton.Text = mapInfo.Name .. " · " .. difficultyName()
	elseif s == "Break" then
		stateLabel.Text = (isTouch and "Next wave " or "Next wave in ") .. (GameState:GetAttribute("NextWaveIn") or 0) .. "s"
	elseif s == "Wave" then
		stateLabel.Text = isTouch and "Under attack!" or "Goblins attacking!"
	else
		stateLabel.Text = ""
	end

	-- the difficulty can only be changed in the Outpost (Map button / Map Board)
	local currentDiff = GameState:GetAttribute("Difficulty")
	local rawClears = player:GetAttribute("Cleared") or "{}"
	if rawClears ~= clearedJson then
		clearedJson = rawClears
		local ok, data = pcall(HttpService.JSONDecode, HttpService, rawClears)
		clearedMaps = ok and data or {}
	end
	local cleared = clearedMaps[mapId] or {}
	for id, b in diffButtons do
		local d = Config.FindById(Config.Difficulties, id)
		local locked = d.Unlock and not cleared[d.Unlock]
		local sub = b:FindFirstChild("Sub")
		if sub then
			if locked then
				sub.Text = "Locked: beat " .. d.Unlock .. " here first"
			elseif d.Tiers then
				local top = (player:GetAttribute("MythicBest") or 0) + 1
				-- the picked tier's two affixes (shared/Twists): every tier is its own puzzle, named before the run
				local tierNow = GameState:GetAttribute("Tier") or 1
				local affixLine = require(ReplicatedStorage.Shared.Twists).AffixLine(id, id == currentDiff and tierNow or top)
				sub.Text = id == currentDiff and string.format("Tier %d of %d · %s", tierNow, top, affixLine or "tap for the next")
					or string.format("Endless tiers · %d open", top)
			else
				sub.Text = d.Subtitle .. " · gems x" .. d.Gems
			end
		end
		if isTouch and id == currentDiff and sub then
			diffPanel.Header.Text = d.Name .. ": " .. sub.Text
		end
		b.BackgroundColor3 = locked and Color3.fromRGB(45, 38, 34) or Ui.PANEL
		local st = b:FindFirstChildOfClass("UIStroke")
		st.Color = id == currentDiff and Ui.GOLD or Color3.fromRGB(200, 160, 80)
		st.Thickness = id == currentDiff and 4 or 2
	end

	local over = s == "Won" or s == "Lost"
	if over and not endPanel.Visible then
		Ui.pop(endPanel, 0.7)
	end
	endPanel.Visible = over
	endMeme.Text = GameState:GetAttribute("EndMeme") or ""
	if s == "Won" then
		endTitle.Text = "VICTORY!"
		endTitle.TextColor3 = Ui.GOLD
		endText.Text = "All waves beaten · " .. kills .. " goblins bonked"
	elseif s == "Lost" then
		endTitle.Text = "DEFEAT"
		endTitle.TextColor3 = Color3.fromRGB(255, 100, 100)
		endText.Text = "You made it to wave " .. wave .. " · " .. kills .. " goblins bonked"
	end

	do
		-- the loadout (Config.Loadout): only the cards this player brought, in their order, numbered 1-5 for the keys
		-- (Rangers Only lends everyone the Ranger)
		local mapId, shown = GameState:GetAttribute("Map") or "CursedForest", 0
		local loadout = Config.LoadoutOf(player)
		if GameState:GetAttribute("Mode") == "RangersOnly" then
			loadout = { "Ranger" }
		end
		for towerType, t in towerButtons do
			local slot = table.find(loadout, towerType)
			t.button.Visible = slot ~= nil and Config.TowerOnMap(towerType, mapId)
			t.button.LayoutOrder = slot or 99
			local hint = t.button:FindFirstChild("KeyHint")
			if hint then
				hint.Text = tostring(slot or "")
			end
			shown += t.button.Visible and 1 or 0
		end
		towerBar.CardFit.Scale = (isTouch and shown > Config.Loadout.Size) and Config.Loadout.Size / shown or 1
	end
	for towerType, t in towerButtons do
		local unlocked = isUnlocked(towerType)
		t.lock.Visible = not unlocked
		t.cost.Visible = unlocked -- (the lock shows the gem price in the same place; both at once were unreadable)
		local affordable = gold >= Config.Towers[towerType].Cost
		t.button.BackgroundColor3 = (affordable and unlocked) and Ui.PANEL or Color3.fromRGB(45, 40, 45)
		t.cost.TextColor3 = affordable and Ui.MANA or Ui.BAD
	end
end
local refreshQueued = false
local function queueTop()
	if refreshQueued then
		return
	end
	refreshQueued = true
	task.defer(function()
		refreshQueued = false
		refreshTop()
	end)
end
GameState.AttributeChanged:Connect(queueTop)
player:GetAttributeChangedSignal("TutorialHint"):Connect(queueTop)
player:GetAttributeChangedSignal("Loadout"):Connect(queueTop) -- (the build bar's cards: Config.LoadoutOf)
player.AttributeChanged:Connect(function(name)
	if name == "Mana" or name == "BuildUsed" or name == "BuildMax" then
		queueTop()
	end
end)
ReplicatedStorage:GetAttributeChangedSignal("IsPlaza"):Connect(queueTop)
infoPanel:GetPropertyChangedSignal("Visible"):Connect(refreshTop) -- (the goal line hides under it on phones)
confirmBar:GetPropertyChangedSignal("Visible"):Connect(queueTop) -- (and moves above Build here and Cancel)
refreshTop()

-- combo fades after a moment without kills
RunService.Heartbeat:Connect(function()
	if combo > 0 and os.clock() - lastKillTime > 1.6 then
		combo = 0
		comboStep = 0
		TweenService:Create(comboLabel, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(comboShout, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end
end)

local lastGems = nil
local function refreshPlayer()
	local level = player:GetAttribute("HeroLevel") or 1
	local hero = Config.Heroes[player:GetAttribute("HeroId") or "Swordmaster"] or Config.Heroes.Swordmaster
	heroName.Text = isTouch and ("Lv " .. level) or (hero.Name .. "  Lv " .. level)
	local heroId = player:GetAttribute("HeroId") or "Swordmaster"
	if heroPortrait:GetAttribute("Hero") ~= heroId then
		heroPortrait:Destroy()
		heroPortrait = Icons.Draw(heroPanel, Config.HeroIcons[heroId], nil,
			{ Size = UDim2.fromOffset(46, 46), Position = UDim2.fromOffset(4, 3) })
		heroPortrait:SetAttribute("Hero", heroId)
	end
	attackName.Text, whirlName.Text, leapName.Text = hero.Abilities.F, hero.Abilities.E, hero.Abilities.R
	local needed = player:GetAttribute("HeroXpNeeded") or 1
	local xp = player:GetAttribute("HeroXp") or 0
	xpFill.Size = UDim2.fromScale(level >= Config.HeroMaxLevel and 1 or math.clamp(xp / needed, 0, 1), 1)

	local gems = player:GetAttribute("Gems") or 0
	gemsLabel.Text = gems .. " gems"
	shopGems.Text = gems .. " gems"
	if lastGems and gems > lastGems then
		Ui.pop(gemsLabel, 1.3)
	end
	lastGems = gems
	-- (a map win also pays theme tokens for the themed tower skins: shown on the same line, once)
	local tokens = player:GetAttribute("LastTokens") or 0
	endGems.Text = "+" .. (player:GetAttribute("LastReward") or 0) .. " gems"
		.. (tokens > 0 and ("  ·  +" .. tokens .. (tokens == 1 and " theme token" or " theme tokens")) or "")
	-- (and free summons for the Summon screen, shared/Units ScrollsPerWin)
	local scrolls = tokens > 0 and (player:GetAttribute("LastScrolls") or 0) or 0
	endGems.Text ..= scrolls > 0 and ("  ·  +" .. scrolls .. (scrolls == 1 and " scroll" or " scrolls")) or ""

	local json = player:GetAttribute("Owned")
	if json then
		local ok, data = pcall(function()
			return HttpService:JSONDecode(json)
		end)
		if ok and type(data) == "table" then
			owned = data
			owned.Towers = owned.Towers or {}
		end
	end
	local clearedOk, clearedData = pcall(function()
		return HttpService:JSONDecode(player:GetAttribute("Cleared") or "{}")
	end)
	clearedMaps = (clearedOk and type(clearedData) == "table") and clearedData or {}
	refreshDaily()
	queueTop()
end
player.AttributeChanged:Connect(refreshPlayer)
refreshPlayer()

task.spawn(function()
	local cooldowns = {
		{ attackShade, "AttackReadyAt", "AttackCooldown", Config.Hero.Attack.Cooldown },
		{ whirlShade, "WhirlwindReadyAt", "CooldownE", Config.Hero.Whirlwind.Cooldown },
		{ leapShade, "LeapReadyAt", "CooldownR", Config.Hero.Leap.Cooldown },
	}
	while true do
		local now = workspace:GetServerTimeNow()
		for _, cooldown in cooldowns do
			local shade, ready, duration, fallback = table.unpack(cooldown)
			local left = (player:GetAttribute(ready) or 0) - now
			-- (the real length of this cooldown: shorter on 2x speed and with Quick Hands, HeroService ready())
			local span = player:GetAttribute(ready .. "Span") or player:GetAttribute(duration) or fallback
			local fill = left > 0 and math.clamp(left / span, 0, 1) or 0
			if shade.Size.Y.Scale ~= fill then
				shade.Size = UDim2.fromScale(1, fill)
			end
		end
		task.wait(isTouch and 0.05 or 0.025)
	end
end)

-------------------------------------------------------------------------------
-- placing defenders
-------------------------------------------------------------------------------
local placing = nil -- the defender type we're placing, or nil
local placingWithPad = false -- true: a controller is placing, the ghost stands in front of the hero
local ghost = nil
local ghostPos = nil -- phones: the spot that was tapped
local displayedPos, displayedReason
local placementPending = false
local placementRay = RaycastParams.new()
placementRay.FilterType = Enum.RaycastFilterType.Include
local selected = nil -- the defender model whose info panel is open
local rangeCircle = nil

local function makeDisc(radius, color)
	-- a faint fill and a thin bright edge: the edge says where the reach ends. (2026-12-18: at 0.75 the Boulder
	-- Catapult's disc turned the whole phone screen pale. 2026-12-19, the Astra picture check: at 0.75 every disc
	-- turned pale paving white and washed out the defender standing on it, so every disc is built this way now.)
	local far = radius > 30
	local disc = make("Part", {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.15, radius * 2, radius * 2),
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.Neon,
		Color = color,
		Transparency = far and 0.94 or 0.9,
	})
	-- (the part's round axis is X, the adornment's is Z)
	make("CylinderHandleAdornment", { Name = "Edge", Adornee = disc, Height = 0.22, Radius = radius,
		InnerRadius = radius - (far and 0.45 or 0.3), Color3 = color, Transparency = 0.3, CFrame = CFrame.Angles(0, math.pi / 2, 0),
		Parent = disc })
	return disc
end

local function screenRay(screenPos, include)
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	-- GetMouseLocation and TouchTapInWorld both report viewport coordinates.
	local ray = camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	placementRay.FilterDescendantsInstances = include
	return workspace:Raycast(ray.Origin, ray.Direction * 1000, placementRay)
end

local function mouseRay(include)
	return screenRay(UserInputService:GetMouseLocation(), include)
end

-- same rules as the server, so the ghost shows green or red
local function buildPointsFull()
	return (player:GetAttribute("BuildUsed") or GameState:GetAttribute("BuildUsed") or 0) + (Config.BuildPoints[placing] or 0)
		> (player:GetAttribute("BuildMax") or GameState:GetAttribute("BuildMax") or Config.BuildLimit)
end

-- a path defender (the Oak Barricade): on the path, snapped to its middle (same rule as TowerService.CanPlaceOnPath)
local function canPlaceOnPath(position)
	local others = {}
	for _, tower in workspace.Towers:GetChildren() do
		local d = tower:GetAttribute("PathDistance")
		if d then
			-- (on a map with two roads: every road through that barricade's spot)
			local spot = Config.PathSpot((Config.RoutePoint(tower:GetAttribute("PathRoute") or 1, d)))
			table.insert(others, spot and spot.At or d)
		end
	end
	local ok, reason, spot = Config.CanPlaceOnPath(position, others)
	if not ok then
		return false, reason
	end
	for _, tower in workspace.Towers:GetChildren() do
		if tower.PrimaryPart and not tower:GetAttribute("PathDistance") then
			local p = tower.PrimaryPart.Position
			local foot = Ground.Foot[tower:GetAttribute("TowerType")] or 2.5
			if (Vector3.new(p.X, 0, p.Z) - spot.Point).Magnitude < Config.PathWidth / 2 + foot then
				return false, "Too close to another defender"
			end
		end
	end
	if buildPointsFull() then
		return false, "Build Points full"
	end
	return true, nil
end

local function onPath(towerType)
	local info = towerType and Config.Towers[towerType]
	return info ~= nil and info.OnPath == true
end

local function canPlaceHere(position)
	if onPath(placing) then
		return canPlaceOnPath(position)
	end
	local half = Config.MapSize / 2
	if math.abs(position.X) > half.X - 4 or math.abs(position.Z) > half.Y - 4 then
		return false, "Too close to the edge"
	end
	-- the map's real outline (same rule as the server)
	local map = Config.Maps[Config.CurrentMap]
	if map and MapOutline.OutsideOf(map.Theme, position.X, position.Z) > -MapOutline.BuildStop then
		return false, "Too close to the edge"
	end
	if Config.DistanceToPath(position) < Config.PathWidth / 2 + 3 then
		return false, "Not on the path"
	end
	if (Vector3.new(position.X, 0, position.Z) - Config.Path[#Config.Path]).Magnitude < 14 then
		return false, "Too close to the portal"
	end
	for _, tower in workspace.Towers:GetChildren() do
		if tower.PrimaryPart then
			local p = tower.PrimaryPart.Position
			if (Vector3.new(p.X, 0, p.Z) - position).Magnitude < Config.TowerSpacing then
				return false, "Too close to another defender"
			end
		end
	end
	if buildPointsFull() then
		return false, "Build Points full"
	end
	-- rocks, bushes, the ruin (same rule as the server)
	local decor = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Decor")
	if decor then
		for _, d in decor:GetChildren() do
			local r = d:GetAttribute("BlockRadius")
			local p = r and d:GetPivot().Position
			if r and (Vector3.new(p.X, 0, p.Z) - Vector3.new(position.X, 0, position.Z)).Magnitude < r + 2.5 then
				return false, d:GetAttribute("BlockWhy") or "Something is in the way"
			end
		end
	end
	-- the ground itself (same rule as the server): no water, no boulders
	local height, why = Ground.Pad(position, Ground.Foot[placing] or 2.5)
	if not height then
		return false, why
	end
	return true, nil
end

local function stopPlacing()
	placing = nil
	placingWithPad = false
	ghostPos, displayedPos, displayedReason = nil, nil, nil
	confirmBar.Visible = false
	tapHint.Visible = false
	tapHint.Text = "Tap the ground where it should go"
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
end

local function closeInfo()
	selected = nil
	infoPanel.Visible = false
	if rangeCircle then
		rangeCircle:Destroy()
		rangeCircle = nil
	end
end

local function groundUnder(screenPos)
	local map = workspace:FindFirstChild("Map")
	local ground = map and map:FindFirstChild("Ground")
	if not ground then
		return nil
	end
	local path = map:FindFirstChild("Path")
	-- the real ground first (raised floors: the flat click plane lies behind them from the camera), then the plane
	local hit = screenRay(screenPos, { workspace.Terrain }) or screenRay(screenPos, { ground, path })
	if hit then
		return Vector3.new(hit.Position.X, 0, hit.Position.Z)
	end
end

local function snapPlacement(pos)
	if onPath(placing) then
		-- onto the middle of the path, where the server will put it
		local spot = Config.PathSpot(pos)
		if spot and spot.Offset <= Config.PathWidth / 2 + 2 then
			return spot.Point
		end
	end
	return Vector3.new(math.floor(pos.X + 0.5), 0, math.floor(pos.Z + 0.5))
end

-- A tap (or a controller's ghost) that lands a little off a free spot takes the nearest free one within 4.5 studs
-- (research briefs, 2026-11-24: a fresh phone player should get a defender down within 90 seconds, and a thumb is
-- not a mouse). Rings of 8 spots at 1.5, 3 and 4.5 studs; nil when none is free. The mouse stays exact.
local function nearestFree(pos)
	pos = snapPlacement(pos)
	if canPlaceHere(pos) then
		return pos
	end
	for _, r in { 1.5, 3, 4.5 } do
		for i = 0, 7 do
			local a = i * math.pi / 4
			local spot = snapPlacement(pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			if canPlaceHere(spot) then
				return spot
			end
		end
	end
	return nil
end

local function startPlacing(towerType)
	closeInfo()
	stopPlacing()
	local info = Config.Towers[towerType]
	if not isUnlocked(towerType) then
		showMessage(Config.TowerUnlockText(towerType) .. " to unlock the " .. info.DisplayName, Ui.GOLD)
		return
	end
	if (player:GetAttribute("Mana") or (player:GetAttribute("Mana") or GameState:GetAttribute("Gold") or 0)) < info.Cost then
		showMessage("Not enough mana for a " .. info.DisplayName, Ui.BAD)
		return
	end
	placing = towerType
	ghost = make("Model", { Name = "PlacementGhost" })
	local function ghostPart(props)
		local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			Material = Enum.Material.Neon })
		for k, v in props do
			p[k] = v
		end
		p.Parent = ghost
		return p
	end
	-- the tower's shape (a simple stand-in) with a bright outline you see through anything
	local body = ghostPart({ Name = "Body", Size = info.OnPath and Vector3.new(Config.PathWidth + 1, 3.2, 1.6) or Vector3.new(3, 7, 3),
		Color = info.Color, Transparency = 0.35, Material = Enum.Material.SmoothPlastic })
	ghostPart({ Name = "Top", Shape = Enum.PartType.Ball, Size = Vector3.one * 3.4, Color = info.Color,
		Transparency = info.OnPath and 1 or 0.35 })
	-- the exact spot it takes: a solid circle on the ground
	ghostPart({ Name = "Foot", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, Config.TowerSpacing, Config.TowerSpacing),
		Color = Color3.fromRGB(120, 255, 120), Transparency = 0.25 })
	ghost.PrimaryPart = body
	-- The translucent floor disc shows the full range without an outline pass or 40 edge parts.
	local range = math.max(info.Levels[1].Range or info.Levels[1].Reveal or 0, 1)
	local disc = makeDisc(range, Color3.fromRGB(120, 255, 120))
	disc.Name = "Range"
	disc.Transparency = info.OnPath and 1 or math.max(disc.Transparency, 0.85)
	disc.Edge.Visible = not info.OnPath -- (a path defender shows no reach while it is placed)
	disc.Parent = ghost
	local tagHolder = ghostPart({ Name = "TagHolder", Size = Vector3.one * 0.2, Transparency = 1 })
	local tag = make("BillboardGui", { Name = "Tag", Size = UDim2.fromOffset(260, 34), StudsOffset = Vector3.new(0, 7, 0),
		AlwaysOnTop = true, Parent = tagHolder })
	label({ Name = "Text", Size = UDim2.fromScale(1, 1), Text = "", TextColor3 = Color3.fromRGB(255, 120, 120),
		TextStrokeTransparency = 0, Parent = tag })
	if isTouch then
		-- Show a legal preview as soon as a card is chosen. Players can move it before confirming.
		local camera = workspace.CurrentCamera
		-- the map's designed first spot (MapOutline.Start, the one the tutorial points at) when it is near and free
		local map = Config.Maps[Config.CurrentMap]
		local start = map and MapOutline.Start[map.Theme]
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if start and start.FirstSpot and root and (root.Position * Vector3.new(1, 0, 1) - start.FirstSpot).Magnitude < 24
			and canPlaceHere(start.FirstSpot) then
			ghostPos = start.FirstSpot
			confirmBar.Visible = true
		elseif camera then
			for _, x in { 0.5, 0.38, 0.62 } do
				local viewport = camera.ViewportSize
				local spot = groundUnder(Vector2.new(viewport.X * x, viewport.Y * 0.6))
				spot = spot and nearestFree(spot)
				if spot then
					ghostPos = spot
					confirmBar.Visible = true
					break
				end
			end
		end
		tapHint.Visible = ghostPos == nil
	end
end

local function visualGround(pos)
	-- exactly where the defender will stand: the highest ground under its footprint (Ground.Pad on the server)
	local top = Ground.Footprint(pos, Ground.Foot[placing] or 2.5)
	return Vector3.new(pos.X, top, pos.Z)
end

local function refreshPlacement(pos)
	if not pos then
		ghost.Parent = nil
		displayedPos = nil
		return
	end
	pos = snapPlacement(pos)
	local ok, reason = canPlaceHere(pos)
	if pos == displayedPos and reason == displayedReason then
		return
	end
	displayedPos, displayedReason = pos, reason
	pos = visualGround(pos)
	local color = ok and Color3.fromRGB(120, 255, 120) or Color3.fromRGB(255, 80, 80)
	ghost.Body.CFrame = CFrame.new(pos + Vector3.new(0, 3.5, 0))
	local spot = onPath(placing) and Config.PathSpot(pos)
	if spot then
		-- across the path, as it will stand
		local middle = pos + Vector3.new(0, 1.6, 0)
		ghost.Body.CFrame = CFrame.lookAt(middle, middle + spot.Dir)
	end
	ghost.Top.CFrame = CFrame.new(pos + Vector3.new(0, 7.5, 0))
	ghost.Top.Color = ok and Config.Towers[placing].Color or color
	ghost.Body.Color = ghost.Top.Color
	ghost.Foot.CFrame = CFrame.new(pos + Vector3.new(0, 0.18, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ghost.Foot.Color = color
	ghost.Foot.Transparency = spot and 1 or 0.25
	ghost.Range.CFrame = CFrame.new(pos + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ghost.Range.Color = color
	ghost.Range.Edge.Color3 = color
	ghost.TagHolder.CFrame = CFrame.new(pos)
	ghost.TagHolder.Tag.Text.Text = reason or ""
	confirmButton.BackgroundColor3 = ok and Color3.fromRGB(60, 140, 60) or Color3.fromRGB(84, 72, 69)
	-- (the tutorial reads this: over a blocked spot it says where to go, not "build it here")
	confirmButton:SetAttribute("Blocked", not ok)
	ghost.Parent = workspace
end

-- controllers: the spot a few studs in front of the hero (walk to move the ghost)
local PAD_REACH = 7
local function padSpot()
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if not rootPart then
		return nil
	end
	local look = rootPart.CFrame.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	forward = forward.Magnitude > 0.01 and forward.Unit or Vector3.new(0, 0, -1)
	local spot = rootPart.Position + forward * PAD_REACH
	return Vector3.new(spot.X, 0, spot.Z)
end

do -- (a block: these three locals stay out of the chunk, which is at the 200-locals limit)
local placementElapsed = 0
local padAsked, padFound = nil, nil -- the controller's last spot and the free one found for it
RunService.Heartbeat:Connect(function(dt)
	if not placing or not ghost then
		return
	end
	placementElapsed += dt
	if placementElapsed >= (isTouch and 0.12 or 0.03) then
		placementElapsed = 0
		if placingWithPad then
			local spot = padSpot()
			if spot and (not padAsked or (spot - padAsked).Magnitude > 0.75) then
				padAsked, padFound = spot, nearestFree(spot)
			end
			ghostPos = padFound or spot
			refreshPlacement(ghostPos)
		elseif isTouch then
			refreshPlacement(ghostPos)
		else
			refreshPlacement(groundUnder(UserInputService:GetMouseLocation()))
		end
	end
end)
end

local function tryPlace(pos)
	if not pos or not placing or placementPending then
		return
	end
	pos = snapPlacement(pos)
	local valid, problem = canPlaceHere(pos)
	if not valid then
		showMessage(problem, Ui.BAD)
		return
	end
	local requestGhost = ghost
	placementPending = true
	local replied, ok, reason = pcall(Remotes.PlaceTower.InvokeServer, Remotes.PlaceTower, placing, pos)
	placementPending = false
	if requestGhost ~= ghost then
		return
	end
	if not replied then
		showMessage("Build request failed. Try again.", Ui.BAD)
	elseif ok then
		-- keep placing the same defender while holding Shift (PC)
		if isTouch or not UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
			stopPlacing()
		end
	else
		showMessage(reason or "Can't place here", Ui.BAD)
	end
end

confirmButton.Activated:Connect(function()
	tryPlace(ghostPos)
end)
cancelButton.Activated:Connect(stopPlacing)

-------------------------------------------------------------------------------
-- clicking your defenders: upgrade and sell
-------------------------------------------------------------------------------
local targetHelpUntil = 0
local function refreshInfo()
	if not selected or not selected.Parent then
		closeInfo()
		return
	end
	local towerType = selected:GetAttribute("TowerType")
	local info = Config.Towers[towerType]
	local level = selected:GetAttribute("Level")
	local branchId = selected:GetAttribute("Branch")
	-- (a summoned unit: its own numbers and stars, and its name in its rarity's colour, shared/Units)
	local unit = require(ReplicatedStorage.Shared.Units).ById[selected:GetAttribute("Unit") or ""]
	local stats = require(ReplicatedStorage.Shared.Units).Stats(Config.TowerStats(towerType, level, branchId), unit and unit.Id, selected:GetAttribute("Stars"))
	local branch = Config.TowerBranch(towerType, branchId)
	infoTitle.Text = (branch and branch.Name or (unit and unit.Name) or info.DisplayName) .. "  Lv " .. level
	infoTitle.TextColor3 = unit and Items.Rarities[unit.Rarity].Color or Color3.new(1, 1, 1)
	local broken = info.OnPath and selected:GetAttribute("Broken") == true
	if broken then
		local rebuilding = selected:GetAttribute("Rebuilding") == true
		infoStats.Text = rebuilding and ("Rebuilding " .. math.floor((selected:GetAttribute("RebuildProgress") or 0) * 100) .. "%")
			or "Broken · enemies walk over it"
	elseif info.OnPath then
		local health = selected:GetAttribute("Health") or stats.Health
		infoStats.Text = "Health " .. health .. "/" .. (selected:GetAttribute("MaxHealth") or stats.Health)
			-- (touch: shorter, so two rows hold it at 11 px on the smallest phone)
			.. (branch and (" · " .. branch.Text) or isTouch and " · rebuild it if it breaks" or " · Rebuild it for mana when it breaks")
	elseif info.Branches and level + 1 == #info.Levels then
		-- the level before the choice: what each branch does, one short line each (the buttons below carry the names)
		-- (touch: empty here, each line stands over its button: the BranchInfo labels below)
		infoStats.Text = isTouch and "" or (info.Branches[1].Name .. ": " .. info.Branches[1].Short .. "\n" .. info.Branches[2].Name .. ": " .. info.Branches[2].Short)
	-- (just after a Target press the line says what the new choice does, for a moment; then the numbers again)
	elseif stats.Reveal then
		-- the Hex Lantern shoots nothing: what its light does
		-- (touch: every line here in a short form, two rows of 11 px in the panel)
		infoStats.Text = "Light " .. stats.Reveal .. (isTouch and " · shows veiled · they take +" or " · shows veiled monsters · they take +")
			.. math.floor((stats.Hex - 1) * 100 + 0.5) .. "% damage"
	elseif stats.Income then
		infoStats.Text = "Pays " .. stats.Income .. " mana after every wave" .. (stats.KillMana and (" · +" .. stats.KillMana .. " per kill near it") or "")
	elseif stats.Aura then
		infoStats.Text = (isTouch and "Defenders near shoot " or ("Defenders within " .. stats.Aura .. " shoot ")) .. math.floor(stats.Speed * 100 + 0.5) .. "% faster"
			.. (branch and (" · " .. branch.Short) or "")
	elseif stats.MaxPiles then
		infoStats.Text = "Up to " .. stats.MaxPiles .. " thorn piles · each hurts " .. stats.Hits .. " monsters for " .. stats.Damage
	elseif stats.Push then
		infoStats.Text = "Every " .. stats.Cooldown .. (isTouch and "s: monsters back " or "s a gust: monsters back ") .. stats.Push
			.. (isTouch and " studs · flyers down " or " studs · flyers down for ") .. stats.GroundTime .. "s"
	elseif stats.Hornets then
		infoStats.Text = stats.Hornets .. " hornets · sting " .. stats.Damage .. " (x" .. stats.FlyerBonus .. " on flyers) · Range " .. stats.Range
	elseif stats.Guards then
		infoStats.Text = stats.Guards .. (isTouch and " guards · each holds a monster " or " guards on the road · each holds a monster ")
			.. stats.Hold .. "s for " .. stats.Damage .. " a second"
	elseif os.clock() < targetHelpUntil then
		infoStats.Text = Config.TargetModes.Text[selected:GetAttribute("Target") or "First"] or ""
	elseif stats.Ramp then
		infoStats.Text = "Beam " .. math.floor(stats.Damage / stats.Cooldown + 0.5)
			.. (isTouch and " a second, up to x" or " a second, growing to x") .. stats.RampMax
			.. (isTouch and " · Range " or " on one monster · Range ") .. stats.Range .. (stats.Beams and (" · " .. stats.Beams .. " beams") or "")
	elseif stats.Poison then
		infoStats.Text = "Poison " .. stats.Poison .. " a second, up to " .. stats.MaxStacks .. " stacks · Range " .. stats.Range
	else
		infoStats.Text = "Damage " .. stats.Damage .. " · Range " .. stats.Range .. " · every " .. stats.Cooldown .. "s"
			.. (selected:GetAttribute("AuraSpeed") and " · War Drum near" or "")
			.. (selected:GetAttribute("SeesVeil") and " · sees veiled" or "")
	end
	-- tower mastery: your own towers show the next look's goal; at the top, the tier's name in its colour. The row
	-- stays empty while no tier of this tower has its art in the game (shared/Mastery: nothing unseen is promised)
	local mine = selected:GetAttribute("Owner") == player.UserId
	local kills = player:GetAttribute("TowerKills" .. towerType) or 0
	local tier, nextTier = Mastery.Tier(towerType, kills)
	local tiers = Config.TowerMastery.Tiers
	if not mine or (tier == 0 and not nextTier) then
		masteryRow.Visible = false
	elseif nextTier then
		local goal = tiers[nextTier]
		local from = tier > 0 and tiers[tier].Kills or 0
		masteryRow.Visible = true
		-- (phones: short, so the line keeps its 11 px in the 220-wide panel)
		masteryText.Text = isTouch and (goal.Name .. " look " .. kills .. "/" .. goal.Kills)
			or (goal.Name .. " look   " .. kills .. " / " .. goal.Kills .. " kills")
		masteryText.TextColor3 = Ui.TEXT_DIM
		masteryFill.BackgroundColor3 = goal.Color
		masteryFill.Size = UDim2.fromScale(math.clamp((kills - from) / (goal.Kills - from), 0, 1), 1)
	else
		masteryRow.Visible = true
		masteryText.Text = isTouch and (tiers[tier].Name .. " · " .. kills .. " kills")
			or (tiers[tier].Name .. " " .. info.DisplayName .. "   " .. kills .. " kills")
		masteryText.TextColor3 = tiers[tier].Color
		masteryFill.BackgroundColor3 = tiers[tier].Color
		masteryFill.Size = UDim2.fromScale(1, 1)
	end
	-- (a wall on the path shoots nothing: no Target button)
	-- (co-op: someone else's defender: no Target, no Sell; you can chip in on its upgrade with your own mana)
	local ownerId = selected:GetAttribute("Owner")
	local builder = not mine and ownerId and Players:GetPlayerByUserId(ownerId) or nil
	local mode = not info.OnPath and not builder and selected:GetAttribute("Target") or nil
	local nextLevel = info.Levels[level + 1]
	-- the level before the last of a branching defender: two choices instead of one Upgrade
	local branching = not broken and nextLevel and info.Branches and level + 1 == #info.Levels
	layoutInfo(mode ~= nil, masteryRow.Visible and (isTouch and 36 or MASTERY_ROW) or 0, branching and (isTouch and 12 or 28) or 0)
	if mode then
		targetButton.Text = "Target: " .. mode
	end
	upgradeButton.Visible = not branching
	for i, b in branchButtons do
		local choice = branching and info.Branches[i]
		b.Visible = choice ~= nil and choice ~= false
		local note = infoPanel:FindFirstChild("BranchInfo" .. i)
		note.Visible = isTouch and b.Visible and infoStats.Text == ""
		if choice then
			note.Text = choice.Short
			local gold = (player:GetAttribute("Mana") or GameState:GetAttribute("Gold") or 0)
			b.Text = choice.Name .. "\n" .. nextLevel.Cost .. " mana"
			b.BackgroundColor3 = gold >= nextLevel.Cost and choice.Color:Lerp(Color3.new(0, 0, 0), 0.35) or Color3.fromRGB(70, 70, 80)
		end
	end
	if Ui.Gamepad.active then
		-- keep the highlight on a button that is showing
		local picked = GuiService.SelectedObject
		if picked == upgradeButton and branching then
			GuiService.SelectedObject = branchButtons[1]
		elseif picked and not branching and table.find(branchButtons, picked) then
			GuiService.SelectedObject = upgradeButton
		end
	end
	-- the next level's painted picture beside the panel (docs/tower-pipeline.md), when that tower has one
	local preview = infoPanel:FindFirstChild("NextLook")
	if not preview then
		preview = make("ImageLabel", { Name = "NextLook", BackgroundColor3 = Ui.DARK, BackgroundTransparency = 0.1,
			Size = UDim2.fromOffset(96, 96), Position = UDim2.new(0, -104, 0, 0), Parent = infoPanel }, { corner(12), stroke() })
		label({ Name = "Caption", Size = UDim2.new(1, 0, 0, isTouch and 20 or 16), Position = UDim2.new(0, 0, 1, isTouch and -22 or -18), Text = "Next",
			TextColor3 = Ui.GOLD, Parent = preview })
	end
	local nextImage = nextLevel and ReplicatedStorage.ArtImages:GetAttribute(Config.TowerIcons[towerType] .. "_l" .. (level + 1))
	preview.Image = nextImage or ""
	preview.Visible = nextImage ~= nil and not broken
	if broken then
		-- a broken barricade: the main button rebuilds it (Config.Barricade.RebuildCost, RebuildTime of game time)
		local gold = (player:GetAttribute("Mana") or GameState:GetAttribute("Gold") or 0)
		local cost = Config.Barricade.RebuildCost
		if selected:GetAttribute("Rebuilding") == true then
			upgradeButton.Text = "Rebuilding..."
			upgradeButton.BackgroundColor3 = Color3.fromRGB(70, 70, 80)
		else
			upgradeButton.Text = "Repair (" .. cost .. " mana)"
			upgradeButton.BackgroundColor3 = gold >= cost and Color3.fromRGB(60, 130, 60) or Color3.fromRGB(70, 70, 80)
		end
	elseif nextLevel then
		local gold = (player:GetAttribute("Mana") or GameState:GetAttribute("Gold") or 0)
		upgradeButton.Text = (builder and "Chip in (" or "Upgrade (") .. nextLevel.Cost .. " mana)"
		upgradeButton.BackgroundColor3 = gold >= nextLevel.Cost and Color3.fromRGB(60, 130, 60) or Color3.fromRGB(70, 70, 80)
	else
		upgradeButton.Text = "Max level"
		upgradeButton.BackgroundColor3 = Color3.fromRGB(70, 70, 80)
	end
	local full = (GameState:GetAttribute("Wave") or 0) == 0
		or workspace:GetServerTimeNow() < (selected:GetAttribute("FullRefundUntil") or 0)
	-- (your own part only: what teammates chipped in goes back to them, HelpSpent)
	local ownPart = (selected:GetAttribute("Spent") or 0) - (selected:GetAttribute("HelpSpent") or 0)
	sellButton.Text = builder and (builder.DisplayName .. "'s defender")
		or ("Sell (+" .. math.floor(ownPart * (full and 1 or Config.SellRefund)) .. " mana)")
	sellButton.BackgroundColor3 = builder and Color3.fromRGB(70, 70, 80) or Color3.fromRGB(140, 50, 50)
	local base = selected.PrimaryPart and selected.PrimaryPart.Position or Vector3.zero
	-- the ring shows what the defender reaches: its shots, a War Drum's beat, a Hex Lantern's light
	-- (2026-12-18: a Mana Well has no reach at all and a War Drum only its Aura; "stats.Range * 2" stopped this
	-- function with an error on both, found by the phone pass's Well1 and Drum1 steps)
	local reach = stats.Range or stats.Aura or stats.Reveal
	if info.OnPath or not reach then
		-- a wall has no range ring (Rootwall's slowed lane shows on the road itself), and neither has a Mana Well
		if rangeCircle then
			rangeCircle:Destroy()
			rangeCircle = nil
		end
		return
	end
	if rangeCircle and rangeCircle:GetAttribute("Reach") ~= reach then
		rangeCircle:Destroy() -- (another defender, or this one grew: the disc and its edge are made for one reach)
		rangeCircle = nil
	end
	if not rangeCircle then
		rangeCircle = makeDisc(reach, Color3.fromRGB(150, 200, 255))
		rangeCircle:SetAttribute("Reach", reach)
	end
	rangeCircle.CFrame = CFrame.new(base.X, base.Y + 0.2, base.Z) * CFrame.Angles(0, 0, math.pi / 2)
	rangeCircle.Parent = workspace
end

local watchSelected = nil -- (keeps the panel live: health, Broken, Rebuilding, RebuildProgress)
local function selectTower(model)
	stopPlacing()
	selected = model
	infoPanel.Visible = true
	Ui.pop(infoPanel, 0.9)
	refreshInfo()
	if watchSelected then
		watchSelected:Disconnect()
	end
	watchSelected = model.AttributeChanged:Connect(function(name)
		if selected == model and (name == "Health" or name == "Broken" or name == "Rebuilding" or name == "RebuildProgress") then
			refreshInfo()
		end
	end)
end

local function upgradeSelected(branchId)
	if not selected then
		return
	end
	local ok, reason = Remotes.UpgradeTower:InvokeServer(selected, branchId)
	if ok then
		Ui.playSound("Coin")
	else
		showMessage(reason or "Can't upgrade", Ui.BAD)
	end
	refreshInfo()
end
upgradeButton.Activated:Connect(function()
	upgradeSelected()
end)
for i, b in branchButtons do
	b.Activated:Connect(function()
		local info = selected and Config.Towers[selected:GetAttribute("TowerType")]
		local choice = info and info.Branches and info.Branches[i]
		if choice then
			upgradeSelected(choice.Id)
		end
	end)
	make("BindableEvent", { Name = "Press", Parent = b }).Event:Connect(function()
		local info = selected and Config.Towers[selected:GetAttribute("TowerType")]
		local choice = info and info.Branches and info.Branches[i]
		if choice then
			upgradeSelected(choice.Id)
		end
	end)
end
-- the test build presses this button through here (scripts can't press A on a real controller)
make("BindableEvent", { Name = "Press", Parent = upgradeButton }).Event:Connect(function()
	upgradeSelected()
end)

sellButton.Activated:Connect(function()
	if not selected then
		return
	end
	local ok, why = Remotes.SellTower:InvokeServer(selected)
	if not ok and why then
		-- (a teammate's defender: say whose, keep the panel)
		showMessage(why, Ui.BAD)
		return
	end
	closeInfo()
end)

-- the Target button: the next choice in Config.TargetModes.Order; shown at once, the server confirms
local function cycleTarget()
	local tower = selected
	if not tower or not tower:GetAttribute("Target") then
		return
	end
	local order = Config.TargetModes.Order
	local at = table.find(order, tower:GetAttribute("Target")) or 0
	local mode = order[at % #order + 1]
	Ui.playSound("Click")
	targetButton.Text = "Target: " .. mode
	targetHelpUntil = os.clock() + 2.5
	local ok, reason = Remotes.SetTowerTarget:InvokeServer(tower, mode)
	if not ok then
		targetHelpUntil = 0
		showMessage(reason or "Can't change the target", Ui.BAD)
	end
	if selected == tower then
		refreshInfo()
		-- (the numbers come back once the help has been read)
		task.delay(2.6, function()
			if selected == tower and os.clock() >= targetHelpUntil then
				refreshInfo()
			end
		end)
	end
end
targetButton.Activated:Connect(cycleTarget)
-- (the test build presses it through here, like Upgrade)
make("BindableEvent", { Name = "Press", Parent = targetButton }).Event:Connect(cycleTarget)

-- a click or tap in the world: place, or pick a defender
local function worldClick(screenPos)
	if shopPanel.Visible or dailyPanel.Visible or mapPanel.Visible or endPanel.Visible
		or GameState:GetAttribute("State") == "Lobby" then
		return
	end
	if placing then
		if isTouch then
			local pos = groundUnder(screenPos)
			if pos then
				-- (a little off a free spot: the nearest free one; nowhere free near: where the thumb was, red, with why)
				ghostPos = nearestFree(pos) or pos
				refreshPlacement(ghostPos)
				confirmBar.Visible = true
				tapHint.Visible = false
			end
		else
			tryPlace(groundUnder(screenPos))
		end
		return
	end
	local hit = screenRay(screenPos, { workspace.Towers })
	local model = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	while model and model.Parent ~= workspace.Towers do
		model = model.Parent:FindFirstAncestorOfClass("Model")
	end
	if model then
		selectTower(model)
	else
		closeInfo()
	end
end

-------------------------------------------------------------------------------
-- hero abilities
-------------------------------------------------------------------------------
local function doLeap()
	if workspace:GetServerTimeNow() < (player:GetAttribute("LeapReadyAt") or 0) then
		return
	end
	-- only the Swordmaster jumps, other heroes' R happens on the server
	if (player:GetAttribute("HeroId") or "Swordmaster") ~= "Swordmaster" then
		Remotes.HeroLeap:FireServer()
		return
	end
	local character = player.Character
	local r = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not r or not humanoid or humanoid.Health <= 0 then
		return
	end
	-- our computer moves our own character, the server does the damage on landing
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	local forward = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z).Unit
	r.AssemblyLinearVelocity = forward * (Config.Hero.Leap.Distance * 1.8) + Vector3.new(0, 55, 0)
	Remotes.HeroLeap:FireServer()
	task.delay(0.6, function()
		shake(0.5)
	end)
end

local function doWhirl()
	Remotes.HeroWhirlwind:FireServer()

end

-------------------------------------------------------------------------------
-- buttons and keys
-------------------------------------------------------------------------------
for towerType, t in towerButtons do
	t.button.Activated:Connect(function()
		if placing == towerType then
			stopPlacing()
		else
			startPlacing(towerType)
		end
	end)
end
startButton.Activated:Connect(function()
	Remotes.StartWave:FireServer()
end)
local function nextSpeed()
	local current = GameState:GetAttribute("Speed") or 1
	local speeds = table.clone(Config.Speeds)
	if player:GetAttribute("PassSpeed3x") then
		table.insert(speeds, 3)
	end
	local idx = table.find(speeds, current) or 1
	Remotes.SetSpeed:FireServer(speeds[idx % #speeds + 1])
end
speedButton.Activated:Connect(nextSpeed)
playAgainButton.Activated:Connect(function()
	Remotes.PlayAgain:FireServer()
end)
-- Hold to keep attacking (blind check 2026-12-18: 120-170 taps a minute on the attack button). The press itself
-- attacks on the press frame (6A input), then while the button, F or RT stays down the next attack goes out the
-- moment the cooldown ends. Any input that ends the hold (finger up, slid off, key up) stops it.
-- (one table, not five locals: the HUD's main chunk sits at Luau's 200-local limit)
local AttackHold = { holds = {}, loop = false } -- holds: [input object or key name] = true while held
function AttackHold.held()
	return next(AttackHold.holds) ~= nil
end
function AttackHold.start(key)
	AttackHold.holds[key] = true
	Remotes.HeroAttack:FireServer()
	if AttackHold.loop then
		return
	end
	AttackHold.loop = true
	task.spawn(function()
		local since = os.clock()
		while AttackHold.held() do
			task.wait(0.03)
			-- (a short tap stays one attack: repeating starts after 0.22 s of holding)
			if AttackHold.held() and os.clock() - since >= 0.22
				and workspace:GetServerTimeNow() >= (player:GetAttribute("AttackReadyAt") or 0) then
				Remotes.HeroAttack:FireServer()
				task.wait(0.08) -- (the server's answer moves AttackReadyAt on; don't send twice meanwhile)
			end
		end
		AttackHold.loop = false
	end)
end
function AttackHold.stop(key)
	AttackHold.holds[key] = nil
end
attackButton.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		AttackHold.start(input)
	end
end)
attackButton.InputEnded:Connect(function(input)
	AttackHold.stop(input)
end)
attackButton.MouseLeave:Connect(function()
	table.clear(AttackHold.holds)
end)
-- a controller's A on the highlighted attack button (rare: it has its own RT)
attackButton.Activated:Connect(function(input)
	if input and input.UserInputType and input.UserInputType.Name:sub(1, 7) == "Gamepad" then
		Remotes.HeroAttack:FireServer()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonR2 then
		AttackHold.stop(input.KeyCode.Name)
	end
end)
-- (a finger that slid off the button and lifted somewhere else: the button never hears it end)
UserInputService.TouchEnded:Connect(function(touch)
	AttackHold.stop(touch)
end)
whirlButton.Activated:Connect(doWhirl)
leapButton.Activated:Connect(doLeap)

local NUMBER_KEYS = {
	[Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4, [Enum.KeyCode.Five] = 5,
}

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		worldClick(UserInputService:GetMouseLocation())
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		stopPlacing()
	elseif input.KeyCode == Enum.KeyCode.Q then
		stopPlacing()
		closeInfo()
		shopPanel.Visible = false
		dailyPanel.Visible = false
	elseif input.KeyCode == Enum.KeyCode.F then
		AttackHold.start("F")
	elseif input.KeyCode == Enum.KeyCode.E then
		doWhirl()
	elseif input.KeyCode == Enum.KeyCode.R then
		doLeap()
	elseif input.KeyCode == Enum.KeyCode.B then
		if shopPanel.Visible then
			shopPanel.Visible = false
		else
			openShop()
		end
	elseif NUMBER_KEYS[input.KeyCode] then
		local towerType = Config.LoadoutOf(player)[NUMBER_KEYS[input.KeyCode]]
		if towerType and towerButtons[towerType].button.Visible then
			if placing == towerType then
				stopPlacing()
			else
				startPlacing(towerType)
			end
		end
	end
end)

-- taps on phones (not on buttons)
UserInputService.TouchTapInWorld:Connect(function(position, processedByUI)
	if processedByUI then
		return
	end
	worldClick(position)
end)

GameState:GetAttributeChangedSignal("State"):Connect(function()
	local state = GameState:GetAttribute("State")
	if state ~= "Break" and state ~= "Wave" then
		stopPlacing()
		closeInfo()
	end
end)

-- keep the info panel right when your mana changes
player:GetAttributeChangedSignal("Mana"):Connect(function()
	if selected then
		refreshInfo()
	end
end)
-- and when your towers' kills go up (tower mastery), for the selected tower's type only
for _, towerType in Config.TowerOrder do
	player:GetAttributeChangedSignal("TowerKills" .. towerType):Connect(function()
		if selected and selected:GetAttribute("TowerType") == towerType then
			refreshInfo()
		end
	end)
end

local shortcuts
if not isTouch then
	shortcuts = label({ BackgroundColor3 = Color3.fromRGB(37, 29, 25), BackgroundTransparency = 0.12, Size = UDim2.fromOffset(300, 40), Position = UDim2.new(1, -10, 1, -10), AnchorPoint = Vector2.new(1, 1),
		Text = "1-5 build · click a defender to upgrade · Shift builds more · B shop · Q cancel",
		Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, TextStrokeTransparency = 0.5, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center, Parent = root })
	local function showShortcuts()
		shortcuts.Visible = GameState:GetAttribute("State") ~= "Lobby"
	end
	GameState:GetAttributeChangedSignal("State"):Connect(showShortcuts)
	showShortcuts()
end

-------------------------------------------------------------------------------
-- controllers (the full button table is at the top of Gamepad.luau)
-------------------------------------------------------------------------------
local Gamepad = Ui.Gamepad

-- panels: the highlight jumps in when they open, B closes them
Gamepad.Panel(shopPanel, { closeButton = shopClose, default = function()
	return tabButtons[shopTab] -- the tab that is showing
end })
Gamepad.Panel(dailyPanel, { default = claimButton, closeButton = dailyClose })
Gamepad.Panel(mapPanel, { closeButton = mapClose })
-- on touch, Roblox's thumbstick and jump button hide while a big screen is open: its rows reach the bottom corners
-- (the old iPad's Shop rows lay under the jump button, device pass 2026-12-12)
for _, p in { shopPanel, dailyPanel, mapPanel } do
	Ui.hideTouchControlsWhileOpen(p)
end
Gamepad.Panel(endPanel, { default = playAgainButton, closable = false })
Gamepad.Panel(infoPanel, { default = function()
	return branchButtons[1].Visible and branchButtons[1] or upgradeButton
end, close = closeInfo })
Gamepad.Hint(infoPanel, Enum.KeyCode.ButtonB, UDim2.new(1, -6, 0, 6))

local function panelOpen()
	return shopPanel.Visible or dailyPanel.Visible or mapPanel.Visible or endPanel.Visible
end

-- the defender cards: d-pad left/right moves a gold frame, X builds the framed one
local padIndex = 1
local padCards = {}
for i, towerType in Config.TowerOrder do
	local b = towerButtons[towerType].button
	local focus = make("Frame", { Name = "PadFocus", Size = UDim2.new(1, 8, 1, 8), Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Visible = false, ZIndex = 6, Parent = b },
		{ corner(12), make("UIStroke", { Color = Ui.GOLD, Thickness = 3 }) })
	padCards[i] = { focus = focus, badge = Gamepad.Hint(b, Enum.KeyCode.ButtonX), keyHint = b:FindFirstChild("KeyHint") }
end
local function showPadCards()
	for i, card in padCards do
		card.focus.Visible = Gamepad.active and i == padIndex
		Gamepad.ShowHint(card.badge, i == padIndex)
		if card.keyHint then
			card.keyHint.Visible = not Gamepad.active
		end
	end
end

-- placing with a controller: the ghost stands in front of the hero, A builds, B cancels
local function padStartPlacing(towerType)
	startPlacing(towerType)
	if placing then
		placingWithPad = true
		GuiService.SelectedObject = nil
		ghostPos = padSpot()
		confirmBar.Visible = true
		tapHint.Text = "Walk to move it"
		tapHint.Visible = true
	end
end

-- the nearest of your own defenders, at most 14 studs away
local PICK_RANGE = 14
local function nearestDefender()
	local rootPart = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not rootPart then
		return nil
	end
	local best, bestDistance = nil, PICK_RANGE
	for _, tower in workspace.Towers:GetChildren() do
		if tower:GetAttribute("Owner") == player.UserId and tower.PrimaryPart then
			local offset = tower.PrimaryPart.Position - rootPart.Position
			local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
			if distance <= bestDistance then
				best, bestDistance = tower, distance
			end
		end
	end
	return best
end

Gamepad.Bind("TowerStep", { Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight }, function(keyCode)
	if not towerBar.Visible or panelOpen() then
		return false
	end
	local step = keyCode == Enum.KeyCode.DPadRight and 1 or -1
	-- (over the loadout's cards, in the order they stand on the bar: LayoutOrder is the loadout slot)
	do
		local cards = {}
		for i, kind in Config.TowerOrder do
			if towerButtons[kind].button.Visible then
				table.insert(cards, i)
			end
		end
		table.sort(cards, function(a, b)
			return towerButtons[Config.TowerOrder[a]].button.LayoutOrder < towerButtons[Config.TowerOrder[b]].button.LayoutOrder
		end)
		if #cards == 0 then
			return false
		end
		local at = table.find(cards, padIndex) or (step > 0 and 0 or 1)
		padIndex = cards[(at - 1 + step) % #cards + 1]
	end
	showPadCards()
	local towerType = Config.TowerOrder[padIndex]
	Ui.pop(towerButtons[towerType].button, 1.06)
	if placingWithPad then
		padStartPlacing(towerType) -- swap the ghost for the new card
	end
	return true
end)
Gamepad.Bind("Build", { Enum.KeyCode.ButtonX }, function()
	if not towerBar.Visible or panelOpen() then
		return false -- (in the Outpost X belongs to the station prompts)
	end
	-- (the framed card must be one of the loadout's: the first of them when it is not)
	if not towerButtons[Config.TowerOrder[padIndex]].button.Visible then
		padIndex = table.find(Config.TowerOrder, Config.LoadoutOf(player)[1]) or padIndex
		showPadCards()
	end
	local towerType = Config.TowerOrder[padIndex]
	if placing == towerType then
		stopPlacing()
	else
		padStartPlacing(towerType)
	end
	return true
end)
Gamepad.Bind("Confirm", { Enum.KeyCode.ButtonA }, function()
	if not placingWithPad or not placing then
		return false -- A jumps
	end
	task.spawn(tryPlace, ghostPos)
	return true
end)
Gamepad.Bind("PickDefender", { Enum.KeyCode.ButtonY }, function()
	if not towerBar.Visible or panelOpen() then
		return false
	end
	local tower = nearestDefender()
	if tower then
		selectTower(tower) -- the info panel opens with Upgrade highlighted
	else
		showMessage("Walk up to one of your defenders first", Ui.TEXT_DIM)
	end
	return true
end)
Gamepad.Bind("Attack", { Enum.KeyCode.ButtonR2 }, function()
	AttackHold.start("ButtonR2")
	return true
end)
Gamepad.Bind("Whirl", { Enum.KeyCode.ButtonR1 }, function()
	doWhirl()
	return true
end)
Gamepad.Bind("Leap", { Enum.KeyCode.ButtonL1 }, function()
	doLeap()
	return true
end)
Gamepad.Bind("StartWave", { Enum.KeyCode.ButtonL2 }, function()
	if not startButton.Visible or panelOpen() then
		return false
	end
	Remotes.StartWave:FireServer()
	return true
end)
Gamepad.Bind("Down", { Enum.KeyCode.DPadDown }, function()
	if lobbyBar.Visible and not panelOpen() then
		GuiService.SelectedObject = runButton -- the Outpost: highlight Start run (A starts, B leaves)
		return true
	elseif speedButton.Visible and not panelOpen() then
		nextSpeed()
		return true
	end
	return false
end)
Gamepad.Area(lobbyBar, Enum.KeyCode.DPadDown)
Gamepad.OnBack(function()
	if placing then
		stopPlacing()
		return true
	end
	return false
end)

-- the badges next to the action buttons (they show only while a controller is in use)
Gamepad.Hint(confirmButton, Enum.KeyCode.ButtonA)
Gamepad.Hint(cancelButton, Enum.KeyCode.ButtonB)
Gamepad.Hint(startButton, Enum.KeyCode.ButtonL2)
-- (Down under the speed button, not on its corner: there it lay on the end of Start wave's reward and on "Speed",
-- full check 2026-12-21, Xbox 720p)
Gamepad.Hint(speedButton, Enum.KeyCode.DPadDown, UDim2.new(0.5, 0, 1, 4))
Gamepad.Hint(runButton, Enum.KeyCode.DPadDown)
Gamepad.Hint(attackButton, Enum.KeyCode.ButtonR2)
Gamepad.Hint(whirlButton, Enum.KeyCode.ButtonR1)
Gamepad.Hint(leapButton, Enum.KeyCode.ButtonL1)

Gamepad.OnChanged(function(active)
	showPadCards()
	for _, b in { attackButton, whirlButton, leapButton } do
		local keyHint = b:FindFirstChild("KeyHint")
		if keyHint then
			keyHint.Visible = not active
		end
	end
	if shortcuts then
		shortcuts.Text = active
			and ("Left/Right pick · " .. Gamepad.Name(Enum.KeyCode.ButtonX) .. " build · " .. Gamepad.Name(Enum.KeyCode.ButtonY)
				.. " your defender · " .. Gamepad.Name(Enum.KeyCode.ButtonL2) .. " start wave · Up menu")
			or "1-5 build · click a defender to upgrade · Shift builds more · B shop · Q cancel"
	end
	-- picked up the controller in the middle of placing: the ghost follows the hero from now on
	if active and placing and not placingWithPad then
		padStartPlacing(placing)
	end
end)


-- stalls in the Outpost open these screens
Remotes.OpenPanel.OnClientEvent:Connect(function(name)
	if Ui.anyPanelOpen() then
		return -- (a station never opens over another screen: Lemp 2026-12-15, the chest opened over the Shop)
	end
	if name == "Shop" then
		openShop()
	elseif name == "Daily" then
		openDaily()
	elseif name == "Maps" then
		mapPanel.Visible = true
	end
end)

-- touch: buttons always on screen at least 44 px and the goal line at least 11 px on every phone, but no bigger
-- than before where the phone is big enough (the mobile test keeps the run UI under 30% of an 800x360 phone)
if isTouch then
	local hudScale = root:FindFirstChildOfClass("UIScale")
	local function fitTaps()
		local scale = hudScale and hudScale.Scale > 0 and hudScale.Scale or 1
		local function tap(base)
			return math.max(base, math.ceil(44 / scale))
		end
		startButton.Size = UDim2.fromOffset(140, tap(66))
		speedButton.Size = UDim2.fromOffset(88, tap(64))
		controls.Size = UDim2.fromOffset(160, startButton.Size.Y.Offset + speedButton.Size.Y.Offset + 10)
		for _, b in { attackButton, whirlButton, leapButton } do
			local size = tap(72)
			b.Size = UDim2.fromOffset(size, size)
		end
		-- (a phone: 170 from the right edge, clear of its jump button. A tablet: under the road ahead, the middle 18-45%
		-- of the screen's height, where it covered 18-22% of the road on the iPads, and still left of the jump button)
		local viewport = workspace.CurrentCamera.ViewportSize
		local small = math.min(viewport.X, viewport.Y) <= 500
		if small then
			infoPanel.AnchorPoint = Vector2.new(1, 0)
			infoPanel.Position = UDim2.new(1, -170, 0, 8 + controls.Size.Y.Offset + 8)
		else
			-- (just above the defender cards, which reach 114 up)
			infoPanel.AnchorPoint = Vector2.new(1, 1)
			infoPanel.Position = UDim2.new(1, -160, 1, -130)
		end
		goalLabel.TextSize = math.max(15, math.ceil(11 / scale))
		fitGoal()
		-- the defender cards in the middle of the room between the thumbstick's resting place (bottom-left, a quarter
		-- of the width up to 220 px) and Roblox's jump button (bottom-right; 70 px on a small screen, else 120)
		local x0 = math.min(viewport.X * 0.25, 220)
		local jump = small and 70 or 120
		local x1 = viewport.X - (jump * 1.5 - 10)
		local rootMiddle = root.AbsolutePosition.X + root.AbsoluteSize.X / 2
		towerBar.Position = UDim2.new(0.5, math.floor(((x0 + x1) / 2 - rootMiddle) / scale), 1, -14)
	end
	if hudScale then
		hudScale:GetPropertyChangedSignal("Scale"):Connect(fitTaps)
	end
	-- (a turn or resize can leave the scale at its 1.3 cap and still change phone/tablet)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitTaps)
	fitTaps()
end

print("Welcome to Heroes Tower Defense!")
