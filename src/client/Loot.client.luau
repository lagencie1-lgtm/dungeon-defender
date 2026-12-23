-- Loot on your screen: your own drops (with beams for rare ones), picking
-- them up by walking over them, the backpack (equip, compare, upgrade,
-- salvage) and the Victory Chest reveal.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local HttpService = game:GetService("HttpService")
local Items = require(ReplicatedStorage.Shared.Items)
local Loot = require(ReplicatedStorage.Shared.Loot)
local Config = require(ReplicatedStorage.Shared.Config)
local Ground = require(ReplicatedStorage.Shared.Ground)
local Art = require(ReplicatedStorage.Shared.Art)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local make, corner, stroke, label, button = Ui.make, Ui.corner, Ui.stroke, Ui.label, Ui.button

local player = Players.LocalPlayer
local isTouch = Ui.isTouch
-- touch: panel buttons at least 36 px on the smallest phone preset (this screen's scale there: 0.53)
local TAP = isTouch and 68 or 44
local PICKUP_RANGE = 6 -- walk right up to it
local inventory, gear = {}, {} -- the backpack and what is worn (kept up to date by the server, below)

-------------------------------------------------------------------------------
-- screen (same scaling as the main game screen)
-------------------------------------------------------------------------------
local gui = make("ScreenGui", {
	Name = "LootHud",
	ResetOnSpawn = false,
	DisplayOrder = 3, -- (over the HUD, 2: the boss chest stays on top of the win screen)
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})
local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui })
Ui.fitRoot(gui, root, 848, 524)

local function rarityOf(item)
	return Items.Rarities[item.rarity] or Items.Rarities[1]
end

-- the painted picture of an item kind (art/icons/item_*.png), or nil while it has not loaded
local function itemImage(item)
	local base = item and item.base
	return base and Art.Image("item_" .. string.lower((string.gsub(base, "%s", "")))) or nil
end
-- an ImageLabel showing an item's picture inside `parent` (hidden when there is no picture)
local function itemPicture(parent, item, props)
	local defaults = { Name = "Picture", BackgroundTransparency = 1, Image = itemImage(item) or "",
		ScaleType = Enum.ScaleType.Fit, Parent = parent }
	for k, v in props do
		defaults[k] = v
	end
	local picture = make("ImageLabel", defaults)
	picture.Visible = picture.Image ~= ""
	return picture
end

-------------------------------------------------------------------------------
-- toasts: "Picked up Rare Runed Longsword"
-------------------------------------------------------------------------------
local toasts = make("Frame", {
	Size = UDim2.fromOffset(420, 200),
	Position = UDim2.new(1, -16, 1, isTouch and -235 or -170),
	AnchorPoint = Vector2.new(1, 1),
	BackgroundTransparency = 1,
	Parent = root,
}, { make("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom,
	HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 6) }) })

local function toast(text, color, item)
	local image = item and itemImage(item)
	local box = make("Frame", { Size = UDim2.fromOffset(400, image and 52 or 34), BackgroundColor3 = Ui.DARK,
		BackgroundTransparency = 0.15, Parent = toasts }, { corner(8), stroke(color, 2) })
	if image then
		-- the item itself, in a little slot in its rarity colour
		local slot = make("Frame", { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(4, 4),
			BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.65), Parent = box }, { corner(8), stroke(color, 2) })
		itemPicture(slot, item, { Size = UDim2.new(1, -6, 1, -6), Position = UDim2.fromOffset(3, 3) })
		Ui.pop(slot, 1.5)
	end
	local l = label({ Size = UDim2.new(1, image and -64 or -16, 1, -8), Position = UDim2.fromOffset(image and 56 or 8, 4),
		Text = text, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Right, Parent = box })
	Ui.pop(box, 1.15)
	task.delay(4, function()
		TweenService:Create(box, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(l, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
		task.wait(0.5)
		box:Destroy()
	end)
end

-------------------------------------------------------------------------------
-- drops in the world: they pop out of the goblin, land, and glow more the
-- rarer they are. Walk over them to pick them up (they don't come by themselves).
-------------------------------------------------------------------------------
local drops = {} -- [dropId] = { model, base, rarity, asked, landed }
local dropFolder = make("Folder", { Name = "MyLoot", Parent = workspace })
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

-- how loud each rarity is: light range, beam height and width, sparkles per second
local LOUDNESS = {
	{ light = 6, beam = 0, width = 0, sparkles = 0, ring = 2.5 },
	{ light = 9, beam = 0, width = 0, sparkles = 4, ring = 3 },
	{ light = 12, beam = 28, width = 0.8, sparkles = 10, ring = 3.5 },
	{ light = 16, beam = 50, width = 1.3, sparkles = 18, ring = 4.5 },
	{ light = 22, beam = 80, width = 2, sparkles = 30, ring = 6 },
	{ light = 30, beam = 120, width = 3, sparkles = 50, ring = 8 },
}

local function lootPart(model, props)
	local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	for k, v in props do
		p[k] = v
	end
	p.Parent = model
	return p
end

-- a little object that looks like the kind of item it is
local function itemShape(model, slot, color, material)
	local parts = {}
	local function add(props, offset)
		local p = lootPart(model, props)
		table.insert(parts, { part = p, offset = offset })
	end
	if slot == "Weapon" then
		add({ Size = Vector3.new(0.35, 0.15, 3), Material = material, Color = color }, CFrame.new(0, 0, -0.6))
		add({ Size = Vector3.new(1.2, 0.25, 0.25), Color = Color3.fromRGB(120, 80, 40) }, CFrame.new(0, 0, 0.95))
		add({ Size = Vector3.new(0.25, 0.25, 0.8), Color = Color3.fromRGB(90, 60, 30) }, CFrame.new(0, 0, 1.45))
	elseif slot == "Helmet" then
		add({ Shape = Enum.PartType.Ball, Size = Vector3.one * 1.6, Material = material, Color = color }, CFrame.new())
		add({ Size = Vector3.new(1.8, 0.3, 1.8), Material = material, Color = color }, CFrame.new(0, -0.5, 0))
	elseif slot == "Armor" then
		add({ Size = Vector3.new(1.6, 1.8, 0.8), Material = material, Color = color }, CFrame.new())
		add({ Size = Vector3.new(2.4, 0.5, 0.9), Material = material, Color = color }, CFrame.new(0, 0.75, 0))
	elseif slot == "Boots" then
		for _, x in { -0.45, 0.45 } do
			add({ Size = Vector3.new(0.6, 1, 0.6), Material = material, Color = color }, CFrame.new(x, 0.2, 0))
			add({ Size = Vector3.new(0.6, 0.4, 1.1), Material = material, Color = color }, CFrame.new(x, -0.3, -0.25))
		end
	else -- Trinket: a ring with a gem
		add({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.25, 1.4, 1.4), Material = material, Color = color },
			CFrame.Angles(0, math.pi / 2, 0))
		add({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.6, Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1) },
			CFrame.new(0, 0.7, 0))
	end
	return parts
end

Remotes.LootDrop.OnClientEvent:Connect(function(dropId, position, rarityIndex, name, slot)
	local r = Items.Rarities[rarityIndex] or Items.Rarities[1]
	local loud = LOUDNESS[rarityIndex] or LOUDNESS[1]
	local model = make("Model", { Name = "Loot" })
	-- on the ground where it falls: the higher of the monster's own footing (a lane, a bridge) and the terrain
	-- there (a raised floor beside the lane). The ground is not flat any more: never a fixed height.
	local floor = math.max(position.Y, (Ground.At(position.X, position.Z)))
	local base = Vector3.new(position.X, floor + 1.6, position.Z)
	local material = rarityIndex >= 3 and Enum.Material.Neon or Enum.Material.Metal
	local parts = itemShape(model, slot, r.Color, material)
	local core = parts[1].part
	make("PointLight", { Color = r.Color, Range = loud.light, Brightness = 1 + rarityIndex * 0.5, Parent = core })

	-- glowing circle on the ground
	local ring = lootPart(model, { Name = "Ring", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, loud.ring, loud.ring),
		CFrame = CFrame.new(base.X, floor + 0.12, base.Z) * CFrame.Angles(0, 0, math.pi / 2), Color = r.Color,
		Material = Enum.Material.Neon, Transparency = 0.5 })
	-- sparkles
	if loud.sparkles > 0 then
		make("ParticleEmitter", { Texture = SPARKLE, Color = ColorSequence.new(r.Color), LightEmission = 1, Rate = loud.sparkles,
			Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180),
			Size = NumberSequence.new(0.5 + rarityIndex * 0.15, 0), Parent = core })
	end
	-- a light beam you see from far away (Rare and up)
	local beam = nil
	if loud.beam > 0 then
		beam = lootPart(model, { Name = "Beam", Shape = Enum.PartType.Cylinder, Size = Vector3.new(loud.beam, loud.width, loud.width),
			CFrame = CFrame.new(base.X, floor + loud.beam / 2, base.Z) * CFrame.Angles(0, 0, math.pi / 2), Color = r.Color,
			Material = Enum.Material.Neon, Transparency = 0.4 })
	end
	local tag = make("BillboardGui", { Size = UDim2.fromOffset(240, 40), StudsOffset = Vector3.new(0, 2.6, 0),
		AlwaysOnTop = true, MaxDistance = 60 + rarityIndex * 25, Parent = core })
	label({ Size = UDim2.new(1, 0, 0.45, 0), Text = r.Name, Font = Enum.Font.GothamBlack, TextColor3 = r.Color,
		TextStrokeTransparency = 0.1, Parent = tag })
	label({ Size = UDim2.new(1, 0, 0.55, 0), Position = UDim2.fromScale(0, 0.45), Text = name, TextColor3 = Color3.new(1, 1, 1),
		TextStrokeColor3 = r.Color, TextStrokeTransparency = 0.2, Parent = tag })
	model.Parent = dropFolder

	-- it pops out of the goblin and lands
	drops[dropId] = { model = model, parts = parts, ring = ring, beam = beam, base = base, rarity = rarityIndex,
		asked = 0, born = os.clock(), from = base + Vector3.new(0, 4, 0) }
	if rarityIndex >= 3 then
		toast(r.Name .. " drop! " .. name, r.Color)
		Ui.playSound("Coin")
	end
	if rarityIndex >= 5 then
		-- Legendary and Mythic: a big moment
		local big = label({ Size = UDim2.fromOffset(700, 60), Position = UDim2.fromScale(0.5, 0.28), AnchorPoint = Vector2.new(0.5, 0.5),
			Text = string.upper(r.Name) .. " DROP!", Font = Enum.Font.GothamBlack, TextColor3 = r.Color, TextStrokeTransparency = 0,
			Parent = root })
		Ui.pop(big, 1.8)
		task.delay(2.5, function()
			big:Destroy()
		end)
	end
end)

-- quick compare for the toast: better or worse than what is worn in that slot, in Might (Items.Might)
local function compareText(item)
	local wornId = gear and gear[item.slot]
	local worn = nil
	for _, it in inventory or {} do
		if it.id == wornId then
			worn = it
		end
	end
	if not worn or worn.id == item.id then
		return " · new slot", Color3.fromRGB(150, 240, 160)
	end
	local delta = Items.Might({ item }) - Items.Might({ worn })
	if delta > 0 then
		return string.format(" · better +%d", delta), Color3.fromRGB(150, 240, 160)
	end
	return " · not better", Ui.TEXT_DIM
end

local function picked(item)
	local r = rarityOf(item)
	local extra = compareText(item)
	toast(r.Name .. " " .. Items.DisplayName(item) .. extra, r.Color, item)
	Ui.playSound("Coin")
end

Remotes.LootPicked.OnClientEvent:Connect(function(dropId, item, carrier)
	local d = drops[dropId]
	if d and carrier and carrier.Parent then
		-- a pet fetched it: the item rides on the pet to the hero and is delivered there (research briefs: the drop
		-- stays in the level until the pet delivers it, and shows which drop the pet carries)
		d.carrier = carrier
		d.carriedAt = os.clock()
		d.item = item
		if d.ring then
			d.ring.Transparency = 1
		end
		if d.beam then
			d.beam.Transparency = 1
		end
		return
	end
	if d then
		d.model:Destroy()
		drops[dropId] = nil
	end
	if item then
		picked(item)
	end
end)

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local rootPart = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	for dropId, d in drops do
		-- carried by a pet: it rides over the pet's back; delivered when the pet is home (or after 8 seconds)
		if d.carrier then
			local body = d.carrier.PrimaryPart
			local home = d.carrier:GetAttribute("FetchPhase") == "" or d.carrier:GetAttribute("FetchPhase") == nil
			if not body or not d.carrier.Parent or (home and now - d.carriedAt > 0.4) or now - d.carriedAt > 8 then
				d.model:Destroy()
				drops[dropId] = nil
				if d.item then
					picked(d.item)
				end
				continue
			end
			local scale = d.carrier:GetAttribute("PetScale") or 1
			local cf = CFrame.new(body.Position + Vector3.new(0, 1.9 * scale + math.sin(now * 4) * 0.12, 0))
				* CFrame.Angles(math.rad(20), now * 1.5, 0)
			for _, item in d.parts do
				item.part.CFrame = cf * item.offset
			end
			continue
		end
		-- pop out in an arc for the first half second, then float and spin
		local t = math.min(1, (now - d.born) / 0.5)
		local pos
		if t < 1 then
			local flat = d.from:Lerp(d.base, t)
			pos = flat + Vector3.new(0, math.sin(t * math.pi) * 4, 0)
		else
			pos = d.base + Vector3.new(0, math.sin(now * 3) * 0.3, 0)
		end
		local cf = CFrame.new(pos) * CFrame.Angles(math.rad(20), now * 1.5, 0)
		for _, item in d.parts do
			item.part.CFrame = cf * item.offset
		end
		if d.beam and d.rarity >= 5 then
			-- Legendary and Mythic beams pulse (Mythic in rainbow colours)
			d.beam.Transparency = 0.3 + math.sin(now * 4) * 0.15
			if d.rarity >= 6 then
				local c = Color3.fromHSV((now * 0.3) % 1, 0.8, 1)
				d.beam.Color = c
				d.ring.Color = c
			end
		end
		if rootPart and now - d.asked > 0.5 then
			local flat = Vector3.new(rootPart.Position.X, 0, rootPart.Position.Z)
			if (flat - Vector3.new(d.base.X, 0, d.base.Z)).Magnitude <= PICKUP_RANGE then
				d.asked = now
				Remotes.PickupLoot:FireServer(dropId)
			end
		end
	end
end)

-- remind players to grab their loot before leaving the battlefield
local GameState = ReplicatedStorage:WaitForChild("GameState")
GameState:GetAttributeChangedSignal("State"):Connect(function()
	local s = GameState:GetAttribute("State")
	if (s == "Won" or s == "Lost") and next(drops) then
		toast("Grab your loot before going back to the Outpost!", Ui.GOLD)
	end
end)

-------------------------------------------------------------------------------
-- backpack screen
-------------------------------------------------------------------------------
inventory, gear = {}, {}

local bagButton, newDot = require(script.Parent.Menu).Add("Backpack", "Backpack", 3)

local panel = make("Frame", {
	Size = UDim2.fromOffset(820, 500),
	Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Ui.DARK,
	Visible = false,
	ZIndex = 30,
	Parent = root,
}, { corner(18), stroke(Color3.fromRGB(200, 150, 80), 3) })
label({ Size = UDim2.fromOffset(200, 36), Position = UDim2.fromOffset(16, 10), Text = "Backpack",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = panel })
local countLabel = label({ Size = UDim2.fromOffset(90, 26), Position = UDim2.fromOffset(176, 16), Text = "0/60",
	Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, ZIndex = 31, Parent = panel })
local goldLabel = label({ Size = UDim2.fromOffset(isTouch and 100 or 120, 28), Position = UDim2.fromOffset(isTouch and 262 or 276, 14), Text = "0 gold",
	TextColor3 = Ui.GOLD, ZIndex = 31, Parent = panel })
local scrapLabel = label({ Size = UDim2.fromOffset(isTouch and 90 or 110, 28), Position = UDim2.fromOffset(isTouch and 366 or 400, 14), Text = "0 scrap",
	TextColor3 = Ui.SCRAP, ZIndex = 31, Parent = panel })
-- the Legends book (named Legendaries and boss weapons, where each drops): opens over the backpack, below
local bookButton = button({ Name = "Legends", Size = UDim2.fromOffset(isTouch and 112 or 86, isTouch and TAP or 30),
	Position = UDim2.fromOffset(isTouch and 464 or 516, isTouch and 8 or 15), Text = "Legends",
	BackgroundColor3 = Color3.fromRGB(150, 100, 40), ZIndex = 31, Parent = panel })
local closeButton = button({ Size = UDim2.fromOffset(TAP, TAP), Position = UDim2.new(1, -12, 0, 8), AnchorPoint = Vector2.new(1, 0),
	Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 31, Parent = panel })

-- equipped slots row
local slotRow = make("Frame", { Size = UDim2.fromOffset(440, 74), Position = UDim2.fromOffset(16, isTouch and 82 or 56),
	BackgroundTransparency = 1, ZIndex = 31, Parent = panel },
	{ make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }) })
local slotBoxes = {}
for i, slot in Items.Slots do
	local b = make("TextButton", { Size = UDim2.fromOffset(80, 74), BackgroundColor3 = Ui.PANEL, Text = "",
		AutoButtonColor = true, LayoutOrder = i, ZIndex = 32, Parent = slotRow }, { corner(10), stroke() })
	-- (phones: the slot's word 21 high and as wide as the box, 11 px on the smallest phone; 16 high gave 8 px, full
	-- check 2026-12-21)
	label({ Size = isTouch and UDim2.new(1, 0, 0, 21) or UDim2.new(1, -6, 0, 16), Position = UDim2.fromOffset(isTouch and 0 or 3, isTouch and 2 or 4),
		Text = slot, Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, ZIndex = 33, Parent = b })
	local name = label({ Size = UDim2.new(1, -6, 0, 46), Position = UDim2.fromOffset(3, isTouch and 25 or 22), Text = "empty",
		TextWrapped = true, ZIndex = 33, Parent = b })
	local picture = make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1,
		Size = UDim2.fromOffset(isTouch and 47 or 50, isTouch and 47 or 50),
		Position = UDim2.new(0.5, 0, 0, isTouch and 25 or 21), AnchorPoint = Vector2.new(0.5, 0), ScaleType = Enum.ScaleType.Fit, Visible = false,
		ZIndex = 33, Parent = b })
	slotBoxes[slot] = { button = b, name = name, picture = picture }
end
local totalsLabel = label({ Size = UDim2.fromOffset(isTouch and 152 or 222, isTouch and TAP or 40),
	Position = UDim2.fromOffset(16, isTouch and 162 or 134), Text = "",
	Font = Enum.Font.Gotham, TextColor3 = Color3.fromRGB(200, 230, 200), TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = panel })
if isTouch then
	make("UITextSizeConstraint", { MaxTextSize = 24, Parent = totalsLabel })
end

-- gear sets (Items.GearSets): tap a set to put it on; "Save" then a set stores what you wear now
local saving = false
local saveButton = button({ Size = isTouch and UDim2.fromOffset(TAP, TAP) or UDim2.fromOffset(58, 40),
	Position = UDim2.fromOffset(isTouch and 172 or 244, isTouch and 162 or 134), Text = "Save",
	BackgroundColor3 = Color3.fromRGB(70, 60, 50), ZIndex = 31, Parent = panel })
local setButtons = {}
local function paintSets()
	saveButton.BackgroundColor3 = saving and Color3.fromRGB(150, 110, 40) or Color3.fromRGB(70, 60, 50)
	saveButton.Text = saving and "Pick" or "Save"
	for i, b in setButtons do
		local has = player:GetAttribute("GearSet" .. i) == true
		b.BackgroundColor3 = saving and Color3.fromRGB(150, 110, 40) or (has and Color3.fromRGB(60, 110, 70) or Color3.fromRGB(55, 50, 48))
	end
end
for i = 1, Items.GearSets do
	local b = button({ Size = isTouch and UDim2.fromOffset(TAP, TAP) or UDim2.fromOffset(46, 40),
		Position = isTouch and UDim2.fromOffset(172 + i * (TAP + 4), 162) or UDim2.fromOffset(306 + (i - 1) * 50, 134), Text = "Set " .. i,
		ZIndex = 31, Parent = panel })
	b.TextScaled = true
	setButtons[i] = b
	b.Activated:Connect(function()
		local ok, text = Remotes.GearSet:InvokeServer(saving and "save" or "use", i)
		saving = false
		paintSets()
		toast(text or (ok and "Done" or "Can't"), ok and Ui.GOLD or Ui.BAD)
	end)
	player:GetAttributeChangedSignal("GearSet" .. i):Connect(paintSets)
end
saveButton.Activated:Connect(function()
	saving = not saving
	paintSets()
end)
paintSets()

-- auto-salvage: off, Common, Common and Uncommon (worse than what you wear only)
local AUTO_TEXT = { [0] = "Auto-salvage: off", [1] = "Auto-salvage: Common", [2] = "Auto-salvage: Uncommon" }
local autoButton = button({ Size = UDim2.fromOffset(isTouch and 148 or 150, isTouch and TAP or 30),
	Position = UDim2.new(1, isTouch and -12 - TAP - 8 or -64, 0, isTouch and 8 or 15), AnchorPoint = Vector2.new(1, 0),
	Text = AUTO_TEXT[player:GetAttribute("AutoSalvage") or 0], BackgroundColor3 = Color3.fromRGB(70, 60, 50), ZIndex = 31, Parent = panel })
autoButton.TextScaled = true
player:GetAttributeChangedSignal("AutoSalvage"):Connect(function()
	autoButton.Text = AUTO_TEXT[player:GetAttribute("AutoSalvage") or 0] or "Auto-salvage"
end)
autoButton.Activated:Connect(function()
	Remotes.AutoSalvage:InvokeServer()
end)

-- the grid of loot: only what you carry, never what you wear (that shows in the slots above, Lemp 2026-12-01)
local grid = make("ScrollingFrame", {
	Name = "LootGrid",
	Size = UDim2.fromOffset(440, isTouch and 254 or 306),
	Position = UDim2.fromOffset(16, isTouch and 236 or 180),
	BackgroundColor3 = Color3.fromRGB(35, 28, 48),
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	ZIndex = 31,
	Parent = panel,
}, {
	corner(10),
	make("UIGridLayout", { CellSize = UDim2.fromOffset(80, 80), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingTop = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
})

-- details on the right
local detail = make("Frame", { Size = UDim2.fromOffset(330, isTouch and 404 or 420), Position = UDim2.new(1, -16, 0, isTouch and 84 or 66), AnchorPoint = Vector2.new(1, 0),
	BackgroundColor3 = Ui.PANEL, ZIndex = 31, Parent = panel }, { corner(12) })
local dSlot = make("Frame", { Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = Ui.DARK,
	Visible = false, ZIndex = 32, Parent = detail }, { corner(10), stroke(Ui.GOLD, 3) })
local dPicture = make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, -10, 1, -10), Position = UDim2.fromOffset(5, 5),
	ScaleType = Enum.ScaleType.Fit, ZIndex = 33, Parent = dSlot })
-- the reroll forge (shared/Loot): top right of the details, beside the name
local REROLL_W = isTouch and TAP + 16 or 76
local rerollButton = button({ Name = "Reroll", Size = UDim2.fromOffset(REROLL_W, isTouch and TAP or 36),
	Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), Text = "Reroll",
	BackgroundColor3 = Color3.fromRGB(90, 70, 130), Visible = false, ZIndex = 32, Parent = detail })
local dName = label({ Size = UDim2.new(1, -114 - REROLL_W - 6, 0, 52), Position = UDim2.fromOffset(104, 10), Text = "Pick an item",
	TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 32, Parent = detail })
local dRarity = label({ Size = UDim2.new(1, -114 - (isTouch and REROLL_W + 6 or 0), 0, 20), Position = UDim2.fromOffset(104, 66), Text = "",
	Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 32, Parent = detail })
-- (touch: 21 x 0.53 = 11 px text on the smallest phone)
local dStats = label({ Size = UDim2.new(1, -20, 0, isTouch and 404 - 104 - 10 - TAP - 8 or 140), Position = UDim2.fromOffset(10, 104), Text = "",
	Font = Enum.Font.Gotham, TextScaled = false, TextSize = isTouch and 21 or 17, RichText = true, TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 32, Parent = detail })
-- (touch: the three side by side along the bottom, each TAP tall)
local equipButton = button({ Size = isTouch and UDim2.new(1 / 3, -10, 0, TAP) or UDim2.new(1, -20, 0, 42),
	Position = isTouch and UDim2.new(0, 10, 1, -10 - TAP) or UDim2.fromOffset(10, 252),
	BackgroundColor3 = Color3.fromRGB(60, 130, 60), Text = "Equip", ZIndex = 32, Parent = detail })
local upgradeButton = button({ Size = isTouch and UDim2.new(1 / 3, -10, 0, TAP) or UDim2.new(1, -20, 0, 42),
	Position = isTouch and UDim2.new(1 / 3, 5, 1, -10 - TAP) or UDim2.fromOffset(10, 302),
	BackgroundColor3 = Color3.fromRGB(150, 110, 40), Text = "Upgrade", ZIndex = 32, Parent = detail })
local salvageButton = button({ Size = isTouch and UDim2.new(1 / 3, -10, 0, TAP) or UDim2.new(1, -20, 0, 42),
	Position = isTouch and UDim2.new(2 / 3, 0, 1, -10 - TAP) or UDim2.fromOffset(10, 352),
	BackgroundColor3 = Color3.fromRGB(110, 60, 60), Text = "Salvage", ZIndex = 32, Parent = detail })

local selectedId = nil
local salvageArmed = nil -- press Salvage twice on good items

local function findItem(id)
	for _, item in inventory do
		if item.id == id then
			return item
		end
	end
	return nil
end

local function equippedIn(slot)
	return gear[slot] and findItem(gear[slot]) or nil
end

local refresh -- defined below
local afterRefresh = nil -- (the reroll forge closes when another item is picked: set below)

local function showDetail()
	local item = selectedId and findItem(selectedId)
	salvageArmed = nil
	equipButton.Visible, upgradeButton.Visible, salvageButton.Visible = item ~= nil, item ~= nil, item ~= nil
	rerollButton.Visible = item ~= nil and item.rarity >= Loot.RerollMinRarity
	if not item then
		dSlot.Visible = false
		dName.Text = "Pick an item"
		dName.TextColor3 = Color3.new(1, 1, 1)
		dRarity.Text = ""
		dStats.Text = "Click an item to see it.\nWeapons drop from monsters, and every boss drops a Boss Chest and its own weapon."
			.. "\nThe Legends button shows the named Legendaries and where they drop."
		return
	end
	local r = rarityOf(item)
	local image = itemImage(item)
	dSlot.Visible = image ~= nil
	dPicture.Image = image or ""
	dSlot.BackgroundColor3 = r.Color:Lerp(Color3.fromRGB(30, 24, 36), 0.75)
	dSlot:FindFirstChildOfClass("UIStroke").Color = r.Color
	dName.Text = Items.DisplayName(item)
	dName.TextColor3 = r.Color
	dRarity.Text = (item.named and "Named " or "") .. r.Name .. " " .. item.slot .. " · item level " .. item.ilvl
		.. ((item.named or item.boss) and (" · " .. Items.AwakenText(item)) or "")
	dRarity.TextColor3 = r.Color

	-- each stat, compared with what you wear in that slot now. The +level belongs to the slot: the item is shown
	-- with the +level it would carry once worn.
	local current = equippedIn(item.slot)
	local isOn = current and current.id == item.id
	local shown = item
	if current and not isOn and (current.plus or 0) > (item.plus or 0) then
		shown = table.clone(item)
		shown.plus = Items.CarriedPlus(item, current)
	end
	local lines = {}
	local named = item.named and Loot.Named[item.named]
	if named then
		table.insert(lines, string.format('<font color="#%s"><b>%s</b></font>', named.Color:ToHex(), named.Text))
	end
	if item.slot == "Weapon" then
		local w = Items.WeaponTypes[item.base]
		if w then
			table.insert(lines, "<b>" .. w.Name .. "</b>: " .. w.Text)
		end
	end
	for _, stat in Items.StatOrder do
		local v = Items.StatValue(shown, stat)
		local old = current and not isOn and Items.StatValue(current, stat) or v
		if v > 0 or old > 0 then
			local diff = v - old
			local diffText = ""
			if not isOn and math.abs(diff) >= 0.05 then
				diffText = string.format(diff > 0 and '  <font color="#66ff77">(+%.1f)</font>' or '  <font color="#ff7777">(%.1f)</font>', diff)
			end
			table.insert(lines, string.format("+%.1f%% %s <font color=\"#b8b0d0\">%s</font>%s", v, Items.Stats[stat].Name,
				Items.Stats[stat].Text, diffText))
		end
	end
	if current and not isOn then
		table.insert(lines, '<font color="#b8b0d0">Compared with: ' .. Items.DisplayName(current) .. "</font>")
		if shown ~= item then
			table.insert(lines, '<font color="#ffd246">Keeps your +' .. shown.plus .. " when you put it on</font>")
		end
	end
	dStats.Text = table.concat(lines, "\n")

	equipButton.Text = isOn and "Equipped" or "Equip"
	equipButton.BackgroundColor3 = isOn and Color3.fromRGB(70, 70, 80) or Color3.fromRGB(60, 130, 60)
	local gold, scrap = Items.UpgradeCost(item)
	if gold then
		upgradeButton.Text = "Upgrade to +" .. (item.plus + 1) .. ": " .. gold .. " gold" .. (scrap > 0 and (", " .. scrap .. " scrap") or "")
		local canPay = (player:GetAttribute("Gold") or 0) >= gold and (player:GetAttribute("Scrap") or 0) >= scrap
		upgradeButton.BackgroundColor3 = canPay and Color3.fromRGB(150, 110, 40) or Color3.fromRGB(70, 70, 80)
	else
		upgradeButton.Text = "Max +" .. Items.MaxPlus
		upgradeButton.BackgroundColor3 = Color3.fromRGB(70, 70, 80)
	end
	salvageButton.Text = isOn and "Wearing it (can't salvage)" or ("Salvage: +" .. Items.SalvageValue(item) .. " scrap")
	salvageButton.BackgroundColor3 = isOn and Color3.fromRGB(70, 70, 80) or Color3.fromRGB(110, 60, 60)
end

local function card(item, order)
	local r = rarityOf(item)
	local b = make("TextButton", { Name = item.id, Text = "", BackgroundColor3 = Color3.fromRGB(45, 38, 60), AutoButtonColor = true,
		LayoutOrder = order, ZIndex = 32, Parent = grid }, { corner(8), stroke(r.Color, item.id == selectedId and 4 or 2) })
	make("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = r.Color, ZIndex = 33, Parent = b }, { corner(3) })
	b.BackgroundColor3 = r.Color:Lerp(Color3.fromRGB(30, 24, 36), 0.78) -- a hint of its rarity behind the picture
	-- (touch: the level under the picture 25 high, 11 px on the smallest phone; 16 high gave 8)
	local picture = itemPicture(b, item, { Size = UDim2.new(1, -16, 1, Ui.isTouch and -36 or -28), Position = UDim2.fromOffset(8, 8), ZIndex = 33 })
	if not picture.Visible then
		-- (no picture loaded yet: the old text card)
		label({ Size = UDim2.new(1, -6, 0, 16), Position = UDim2.fromOffset(3, 9), Text = item.slot, Font = Enum.Font.Gotham,
			TextColor3 = Ui.TEXT_DIM, ZIndex = 33, Parent = b })
		label({ Size = UDim2.new(1, -6, 0, 34), Position = UDim2.fromOffset(3, 26), Text = item.slot == "Weapon"
			and (Items.WeaponTypes[item.base] and Items.WeaponTypes[item.base].Name or item.base) or item.base,
			TextColor3 = r.Color, TextWrapped = true, ZIndex = 33, Parent = b })
	end
	label({ Size = UDim2.new(1, -6, 0, Ui.isTouch and 25 or 16), Position = UDim2.new(0, 3, 1, Ui.isTouch and -26 or -18),
		Text = (item.plus or 0) > 0 and ("+" .. item.plus) or ("lv " .. item.ilvl),
		TextColor3 = Color3.new(1, 1, 1), ZIndex = 33, Parent = b })
	if item.new then
		make("Frame", { Size = UDim2.fromOffset(12, 12), Position = UDim2.new(1, -14, 0, 10), BackgroundColor3 = Color3.fromRGB(255, 60, 60),
			ZIndex = 34, Parent = b }, { corner(6) })
	end
	b.Activated:Connect(function()
		Ui.playSound("Click")
		selectedId = item.id
		refresh()
	end)
	return b
end

function refresh()
	-- (a controller highlight on a card follows that item, or its place in the grid when it was just worn)
	local focus = GuiService.SelectedObject
	local focusId, focusOrder = nil, nil
	if focus and focus:IsA("TextButton") and focus.Parent == grid then
		focusId, focusOrder = focus.Name, focus.LayoutOrder
	end
	for _, child in grid:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local sorted = Items.Loot(inventory, gear)
	table.sort(sorted, function(a, b)
		if a.rarity ~= b.rarity then
			return a.rarity > b.rarity
		end
		return a.ilvl > b.ilvl
	end)
	local anyNew = false
	local cards = {}
	for i, item in sorted do
		cards[i] = card(item, i)
	end
	for _, item in inventory do
		anyNew = anyNew or item.new == true
	end
	if focusOrder and panel.Visible then
		local again = grid:FindFirstChild(focusId)
		if not again then
			-- the item went into its slot: stay on the card that took its place, or the slot itself when the grid is empty
			local item = findItem(focusId)
			again = cards[math.min(focusOrder, #cards)] or (item and slotBoxes[item.slot] and slotBoxes[item.slot].button)
		end
		GuiService.SelectedObject = again
	end
	newDot.Visible = anyNew and not panel.Visible
	countLabel.Text = #sorted .. "/" .. (player:GetAttribute("BackpackSize") or Items.BackpackSize)

	for slot, box in slotBoxes do
		local item = equippedIn(slot)
		box.button:FindFirstChildOfClass("UIStroke").Thickness = item and item.id == selectedId and 4 or 2
		if item then
			local r = rarityOf(item)
			local image = itemImage(item)
			box.picture.Image = image or ""
			box.picture.Visible = image ~= nil
			box.name.Text = image and "" or Items.DisplayName(item)
			box.name.TextColor3 = r.Color
			box.button:FindFirstChildOfClass("UIStroke").Color = r.Color
		else
			box.picture.Visible = false
			box.name.Text = "empty"
			box.name.TextColor3 = Ui.TEXT_DIM
			box.button:FindFirstChildOfClass("UIStroke").Color = Color3.fromRGB(200, 160, 80)
		end
	end
	local equippedList = {}
	for slot in gear do
		local item = equippedIn(slot)
		if item then
			equippedList[slot] = item
		end
	end
	local totals = Items.Totals(equippedList)
	local parts = {}
	for _, stat in Items.StatOrder do
		if totals[stat] > 0 then
			table.insert(parts, Items.FormatStat(stat, totals[stat]))
		end
	end
	if isTouch then
		-- (phones: the one number for what you wear, at a readable size: the list of every stat in this small box
		-- came out at 7 px. Each piece's own stats are in its panel on the right.)
		totalsLabel.Text = #parts > 0 and ("Your gear\nMight " .. Items.Might(equippedList)) or "No gear\nbonus yet"
	else
		totalsLabel.Text = #parts > 0 and ("Your gear: " .. table.concat(parts, "  ·  ")) or "Your gear gives no bonus yet"
	end
	showDetail()
	if afterRefresh then
		afterRefresh()
	end
end

for slot, box in slotBoxes do
	box.button.Activated:Connect(function()
		local item = equippedIn(slot)
		if item then
			selectedId = item.id
			refresh()
		end
	end)
end

local function refreshMoney()
	goldLabel.Text = (player:GetAttribute("Gold") or 0) .. " gold"
	scrapLabel.Text = (player:GetAttribute("Scrap") or 0) .. " scrap"
	if panel.Visible then
		showDetail()
	end
end
player:GetAttributeChangedSignal("Gold"):Connect(refreshMoney)
player:GetAttributeChangedSignal("Scrap"):Connect(refreshMoney)
refreshMoney()

Remotes.Inventory.OnClientEvent:Connect(function(items, equipped)
	inventory, gear = items or {}, equipped or {}
	refresh()
end)
task.spawn(function()
	local items, equipped = Remotes.GetInventory:InvokeServer()
	if items then
		inventory, gear = items, equipped or {}
		refresh()
	end
end)

local function openBag()
	panel.Visible = not panel.Visible
	if panel.Visible then
		Ui.pop(panel, 0.85)
		refresh()
	else
		Remotes.SeenGear:FireServer()
		for _, item in inventory do
			item.new = nil
		end
		refresh()
	end
end
bagButton.Activated:Connect(openBag)
bagButton.Press.Event:Connect(openBag)
Remotes.OpenPanel.OnClientEvent:Connect(function(name)
	if Ui.anyPanelOpen() then
		return -- (a station never opens over another screen)
	end
	if name == "Backpack" and not panel.Visible then
		openBag()
	end
end)
closeButton.Activated:Connect(function()
	if panel.Visible then
		openBag()
	end
end)

local function act(remote, okText)
	if not selectedId then
		return
	end
	local ok, result = remote:InvokeServer(selectedId)
	if ok then
		local text = okText and okText(result)
		if text then
			toast(text, Ui.GOLD)
		end
		Ui.playSound("Coin")
	else
		toast(result or "Can't do that", Ui.BAD)
	end
end

equipButton.Activated:Connect(function()
	act(Remotes.EquipGear, function(moved)
		return moved and ("Your +" .. tostring(moved) .. " moved to it") or nil
	end)
end)
upgradeButton.Activated:Connect(function()
	act(Remotes.UpgradeGear, function(plus)
		return "Upgraded to +" .. tostring(plus) .. "!"
	end)
end)
salvageButton.Activated:Connect(function()
	local item = selectedId and findItem(selectedId)
	if not item then
		return
	end
	-- Epic and better: press twice so nobody salvages by accident
	if item.rarity >= 4 and salvageArmed ~= item.id then
		salvageArmed = item.id
		salvageButton.Text = "Sure? Press again"
		return
	end
	act(Remotes.SalvageGear, function(scrap)
		return "+" .. tostring(scrap) .. " scrap"
	end)
	selectedId = nil
end)

-------------------------------------------------------------------------------
-- reroll forge (shared/Loot): pay gold and scrap, see 3 new rolls, keep one of them or the old numbers.
-- Gold and scrap only: never gems or Robux (no paid luck).
-------------------------------------------------------------------------------
local OPTION_H = isTouch and TAP or 52
local forge = make("Frame", { Name = "Forge", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.PANEL, Visible = false,
	ZIndex = 40, Parent = detail }, { corner(12), stroke(Color3.fromRGB(150, 120, 220), 3) })
local forgeTitle = label({ Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 8), Text = "Reroll forge",
	TextColor3 = Color3.fromRGB(200, 180, 255), ZIndex = 41, Parent = forge })
local forgeInfo = label({ Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 40), Text = "", Font = Enum.Font.Gotham,
	TextWrapped = true, ZIndex = 41, Parent = forge })
local forgeButtons = {}
for i = 0, Loot.RerollOptions do
	local b = button({ Name = "Option" .. i, Size = UDim2.new(1, -20, 0, OPTION_H), Position = UDim2.fromOffset(10, 80 + i * (OPTION_H + 6)),
		Text = "", RichText = true, BackgroundColor3 = Color3.fromRGB(70, 55, 90), ZIndex = 41, Parent = forge })
	forgeButtons[i] = b
end
local forgeItemId, forgeOptions = nil, nil

local function statsLine(item, stats)
	local copy = table.clone(item)
	copy.stats = stats
	local parts = {}
	for _, stat in Items.StatOrder do
		local v = Items.StatValue(copy, stat)
		if v > 0 then
			table.insert(parts, string.format("+%.1f%% %s", v, Items.Stats[stat].Name))
		end
	end
	return table.concat(parts, " · "), Items.Might({ copy })
end

-- stage 1: the price and a Reroll button; stage 2 (options): the old numbers and the new rolls
local function paintForge()
	local item = forgeItemId and findItem(forgeItemId)
	if not item then
		forge.Visible = false
		return
	end
	if not forgeOptions then
		local gold, scrap = Loot.RerollCost(item)
		forgeTitle.Text = "Reroll forge"
		forgeInfo.Text = string.format("New numbers for your %s. You see %d rolls and keep the one you like, or the old one.",
			item.name, Loot.RerollOptions)
		forgeButtons[0].Text = string.format("Reroll: %d gold, %d scrap", gold, scrap)
		local canPay = (player:GetAttribute("Gold") or 0) >= gold and (player:GetAttribute("Scrap") or 0) >= scrap
		forgeButtons[0].BackgroundColor3 = canPay and Color3.fromRGB(120, 90, 170) or Color3.fromRGB(70, 70, 80)
		forgeButtons[1].Text = "Cancel"
		forgeButtons[1].BackgroundColor3 = Color3.fromRGB(110, 60, 60)
		for i = 0, Loot.RerollOptions do
			forgeButtons[i].Visible = i <= 1
		end
		return
	end
	forgeTitle.Text = "Pick one"
	forgeInfo.Text = "Tap the roll to keep. The top one keeps the numbers you have."
	local oldText, oldMight = statsLine(item, item.stats)
	forgeButtons[0].Text = "Keep: " .. oldText
	forgeButtons[0].BackgroundColor3 = Color3.fromRGB(70, 70, 80)
	for i = 1, Loot.RerollOptions do
		local text, might = statsLine(item, forgeOptions[i])
		local diff = might - oldMight
		forgeButtons[i].Text = text .. string.format(diff >= 0 and '  <font color="#66ff77">(+%d)</font>' or '  <font color="#ff7777">(%d)</font>', diff)
		forgeButtons[i].BackgroundColor3 = Color3.fromRGB(70, 55, 90)
		forgeButtons[i].Visible = true
	end
	forgeButtons[0].Visible = true
end

local function openForge(id)
	forgeItemId, forgeOptions = id, nil
	-- already paid for this one (the rolls wait for you, even after leaving): straight to the picking
	if player:GetAttribute("ForgePending") == id then
		local ok, options = Remotes.RerollGear:InvokeServer(id)
		if ok and type(options) == "table" then
			forgeOptions = options
		end
	end
	forge.Visible = true
	Ui.pop(forge, 0.9)
	paintForge()
end

for i = 0, Loot.RerollOptions do
	forgeButtons[i].Activated:Connect(function()
		if not forgeItemId then
			return
		end
		if not forgeOptions then
			if i == 1 then
				forge.Visible = false -- Cancel
				return
			end
			local ok, result = Remotes.RerollGear:InvokeServer(forgeItemId)
			if ok and type(result) == "table" then
				forgeOptions = result
				Ui.playSound("Coin")
				paintForge()
			else
				toast(result or "Can't reroll", Ui.BAD)
			end
			return
		end
		local ok, result = Remotes.PickReroll:InvokeServer(forgeItemId, i)
		forge.Visible = false
		forgeItemId, forgeOptions = nil, nil
		if ok then
			toast(i == 0 and "Kept the old numbers" or "New numbers forged!", Ui.GOLD)
		else
			toast(result or "Can't do that", Ui.BAD)
		end
	end)
end
rerollButton.Activated:Connect(function()
	if selectedId then
		openForge(selectedId)
	end
end)
-- (a new item picked closes the forge: it belongs to one item)
afterRefresh = function()
	if forge.Visible and forgeItemId ~= selectedId then
		forge.Visible = false
	end
end
panel:GetPropertyChangedSignal("Visible"):Connect(function()
	if not panel.Visible then
		forge.Visible = false
	end
end)
Ui.Gamepad.Panel(forge, { default = forgeButtons[0], close = function()
	-- (B while picking keeps the old numbers: the rolls stay until one is picked, so nothing is lost)
	forge.Visible = false
end })

-------------------------------------------------------------------------------
-- the Legends book: every named Legendary and boss weapon, where it drops, how close you are, how awakened
-------------------------------------------------------------------------------
local book = make("Frame", { Name = "LegendsBook", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.DARK, Visible = false,
	ZIndex = 50, Parent = panel }, { corner(18), stroke(Ui.GOLD, 3) })
label({ Size = UDim2.fromOffset(300, 36), Position = UDim2.fromOffset(16, 10), Text = "Legends", TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 51, Parent = book })
local bookCount = label({ Size = UDim2.fromOffset(260, 26), Position = UDim2.fromOffset(150, 16), Text = "", Font = Enum.Font.Gotham,
	TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 51, Parent = book })
local bookClose = button({ Size = UDim2.fromOffset(TAP, TAP), Position = UDim2.new(1, -12, 0, 8), AnchorPoint = Vector2.new(1, 0),
	Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 51, Parent = book })
local ROW_H = isTouch and 104 or 84
local bookList = make("ScrollingFrame", { Size = UDim2.new(1, -32, 1, -(TAP + 24)), Position = UDim2.fromOffset(16, TAP + 16),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(), ZIndex = 51, Parent = book }, {
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})

local function bookData()
	local ok, data = pcall(function()
		return HttpService:JSONDecode(player:GetAttribute("LegendsBook") or "{}")
	end)
	data = ok and type(data) == "table" and data or {}
	return data.found or {}, data.hunt or {}
end

-- the most awakened one you carry of a named Legendary or boss weapon (nil = none)
local function bestCopy(match)
	local best = nil
	for _, item in inventory do
		if match(item) and (not best or (item.awaken or 0) > (best.awaken or 0)) then
			best = item
		end
	end
	return best
end

local function bookRow(order, entry)
	local have = entry.have
	local color = have and entry.color or Color3.fromRGB(120, 110, 100)
	local row = make("Frame", { Size = UDim2.new(1, -8, 0, ROW_H), BackgroundColor3 = have and Ui.PANEL or Color3.fromRGB(48, 38, 30),
		LayoutOrder = order, ZIndex = 52, Parent = bookList }, { corner(10), stroke(color, have and 2 or 1) })
	local slot = make("Frame", { Size = UDim2.fromOffset(ROW_H - 16, ROW_H - 16), Position = UDim2.fromOffset(8, 8),
		BackgroundColor3 = color:Lerp(Color3.fromRGB(30, 24, 36), 0.7), ZIndex = 53, Parent = row }, { corner(8) })
	local picture = itemPicture(slot, { base = entry.base }, { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), ZIndex = 54 })
	if not have then
		picture.ImageColor3 = Color3.fromRGB(40, 35, 30) -- a dark outline until it is found
	end
	local x = ROW_H + 2
	label({ Size = UDim2.new(0.55, -x, 0, isTouch and 30 or 26), Position = UDim2.fromOffset(x, 6), Text = entry.name, TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 53, Parent = row })
	label({ Size = UDim2.new(0.45, -12, 0, isTouch and 26 or 22), Position = UDim2.new(0.55, 0, 0, 8), Text = entry.status,
		TextColor3 = have and Ui.GOLD or Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 53, Parent = row })
	label({ Size = UDim2.new(1, -x - 10, 0, isTouch and 28 or 22), Position = UDim2.fromOffset(x, isTouch and 40 or 34), Text = entry.effect,
		Font = Enum.Font.Gotham, TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
		ZIndex = 53, Parent = row })
	label({ Size = UDim2.new(1, -x - 10, 0, isTouch and 26 or 20), Position = UDim2.fromOffset(x, isTouch and 72 or 58), Text = entry.source,
		Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 53, Parent = row })
end

local function refreshBook()
	for _, child in bookList:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local found, hunt = bookData()
	local haveCount, total = 0, 0
	for i, id in Loot.NamedOrder do
		local n = Loot.Named[id]
		local copy = bestCopy(function(item)
			return item.named == id
		end)
		local wins = hunt[n.Map .. "/" .. n.Difficulty] or 0
		local status = found[id] and (copy and Items.AwakenText(copy) or "Found")
			or string.format("Hunt: %d of %d wins", wins, Loot.NamedSureBy)
		bookRow(i, { have = found[id] == true, color = n.Color, base = n.Base, name = n.Name, status = status,
			effect = n.Slot .. ": " .. n.Text, source = Loot.SourceText(id) })
		total += 1
		haveCount += found[id] and 1 or 0
	end
	for i, bossName in Loot.BossOrder do
		local reward = Config.BossRewards[bossName]
		local weapon = reward and Items.WeaponTypes[reward.Item]
		if weapon then
			local copy = bestCopy(function(item)
				return item.boss == bossName and not item.named
			end)
			local first = player:GetAttribute("BossFirst_" .. bossName) == true
			local meter = player:GetAttribute("BossMeter_" .. bossName) or 0
			bookRow(#Loot.NamedOrder + i, { have = first, color = Items.Rarities[reward.Rarity].Color, base = reward.Item,
				name = weapon.Name, status = copy and Items.AwakenText(copy) or (first and "Found" or "Not yet"),
				effect = "Weapon: " .. weapon.Text,
				source = Loot.BossSource(bossName) .. (first and string.format(" (meter %d/%d)", meter, reward.Meter) or "") })
			total += 1
			haveCount += first and 1 or 0
		end
	end
	bookCount.Text = haveCount .. "/" .. total .. " found · " .. Loot.AwakenText
end

local function toggleBook()
	book.Visible = not book.Visible
	if book.Visible then
		Ui.pop(book, 0.9)
		refreshBook()
	end
end
bookButton.Activated:Connect(toggleBook)
bookClose.Activated:Connect(toggleBook)
player:GetAttributeChangedSignal("LegendsBook"):Connect(function()
	if book.Visible then
		refreshBook()
	end
end)
Ui.Gamepad.Panel(book, { closeButton = bookClose, close = function()
	book.Visible = false
end })

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.I then
		openBag()
	elseif input.KeyCode == Enum.KeyCode.Q and panel.Visible then
		openBag()
	end
end)

-------------------------------------------------------------------------------
-- Victory Chest reveal
-------------------------------------------------------------------------------
local chestPanel = make("Frame", {
	Size = UDim2.fromOffset(440, 448),
	Position = UDim2.fromScale(0.5, 0.47),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Ui.DARK,
	Visible = false,
	ZIndex = 40,
	Parent = root,
}, { corner(18), stroke(Ui.GOLD, 4) })
local chestTitle = label({ Size = UDim2.new(1, -40, 0, 40), Position = UDim2.fromOffset(20, 18), Text = "VICTORY CHEST",
	Font = Enum.Font.GothamBlack, TextColor3 = Ui.GOLD, ZIndex = 42, Parent = chestPanel })
-- the item you got, big, in a slot in its rarity colour
-- (touch: a slot of 110, so the lines under the name get 118 of height: a named Legendary's power and its numbers
-- are four rows, 7 px in 72 on the smallest phone, maps pass 2026-12-22)
local chestSlot = make("Frame", { Size = UDim2.fromOffset(isTouch and 110 or 150, isTouch and 110 or 150), Position = UDim2.new(0.5, 0, 0, isTouch and 122 or 142),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.PANEL, ZIndex = 42, Parent = chestPanel },
	{ corner(18), stroke(Ui.GOLD, 4) })
local chestPicture = make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, -18, 1, -18),
	Position = UDim2.fromOffset(9, 9), ScaleType = Enum.ScaleType.Fit, ZIndex = 43, Parent = chestSlot })
local chestRarity = label({ Size = UDim2.new(1, -40, 0, 22), Position = UDim2.fromOffset(20, isTouch and 184 or 226), Text = "",
	ZIndex = 42, Parent = chestPanel })
local chestName = label({ Size = UDim2.new(1, -40, 0, 36), Position = UDim2.fromOffset(20, isTouch and 206 or 250), Text = "",
	Font = Enum.Font.GothamBlack, ZIndex = 42, Parent = chestPanel })
local chestStats = label({ Size = UDim2.new(1, -48, 0, isTouch and 118 or 72), Position = UDim2.fromOffset(24, isTouch and 246 or 290), Text = "",
	Font = Enum.Font.Gotham, TextWrapped = true, ZIndex = 42, Parent = chestPanel },
	{ make("UITextSizeConstraint", { MaxTextSize = isTouch and 26 or 100 }) }) -- (one short line stays under the name's size)
-- (touch: 68 tall, 36 px on the smallest phone; 48 was 25 px there, device pass 2026-12-12)
local chestOk = button({ Size = UDim2.fromOffset(200, isTouch and 68 or 48), Position = UDim2.new(0.5, 0, 1, isTouch and -12 or -24),
	AnchorPoint = Vector2.new(0.5, 1),
	BackgroundColor3 = Color3.fromRGB(100, 60, 170), Text = "Nice!", ZIndex = 42, Parent = chestPanel })
chestOk.Activated:Connect(function()
	chestPanel.Visible = false
end)

-- one reveal at a time (6A: one banner at a time): the boss chest, the boss's weapon, a named Legendary and the
-- day's bonus chest can all come within seconds; each waits for the one before to close
local revealQueue = {}
local revealing = false
local function reveal(item, kept, title)
	local r = rarityOf(item)
	-- a boss's own reward says whose it is (Config.BossRewards)
	local boss = item.boss and Config.Enemies[item.boss]
	-- (a chest from a boss kill is not the end of the run: the rest of the wave still has to be beaten. "VICTORY CHEST"
	-- made Lemp take it and leave, 2026-12-02, and the Magma win never counted)
	chestTitle.Text = item.named and "NAMED LEGENDARY" or boss and string.upper(boss.DisplayName .. "'s reward")
		or (type(title) == "string" and title) or "BOSS CHEST"
	chestPanel.Visible = true
	chestRarity.Text = "..."
	chestName.Text = ""
	chestStats.Text = ""
	-- first the open chest, then the item pops out of it
	-- (a raid chest has its own painting once uploaded, docs/raid.md; the boss chest's until then)
	chestPicture.Image = (type(title) == "string" and string.find(title, "^RAID") and Art.Image("chest_raid")) or Art.Image("chest_open") or ""
	chestSlot.BackgroundColor3 = Ui.PANEL
	chestSlot:FindFirstChildOfClass("UIStroke").Color = Ui.GOLD
	chestPanel:FindFirstChildOfClass("UIStroke").Color = Ui.GOLD
	Ui.pop(chestPanel, 0.6)
	task.wait(1.2) -- a little suspense
	chestRarity.Text = r.Name .. " " .. item.slot
	chestRarity.TextColor3 = r.Color
	chestName.Text = Items.DisplayName(item)
	chestName.TextColor3 = r.Color
	chestPanel:FindFirstChildOfClass("UIStroke").Color = r.Color
	chestPicture.Image = itemImage(item) or chestPicture.Image
	chestSlot.BackgroundColor3 = r.Color:Lerp(Color3.fromRGB(30, 24, 36), 0.7)
	chestSlot:FindFirstChildOfClass("UIStroke").Color = r.Color
	Ui.pop(chestSlot, 1.6)
	local parts = {}
	for _, stat in Items.StatOrder do
		local v = Items.StatValue(item, stat)
		if v > 0 then
			table.insert(parts, Items.FormatStat(stat, v))
		end
	end
	local merged = item.merged
	local extra = ""
	if merged and merged.scrap then
		extra = "\nYours is fully awakened: +" .. merged.scrap .. " scrap"
	elseif merged then
		extra = "\nMerged into yours: awakened " .. (merged.awaken or 0) .. "/" .. Items.AwakenSteps
			.. (merged.lifted and (", now item level " .. merged.lifted) or "")
	elseif not kept then
		extra = "\n(backpack full: turned into scrap)"
	end
	local named = item.named and Loot.Named[item.named]
	chestStats.Text = (named and (named.Text .. "\n") or "") .. table.concat(parts, "  ·  ") .. extra
	Ui.pop(chestName, 1.5)
	Ui.playSound("Coin")
	-- closes by itself if nobody taps it
	local shown = chestName.Text
	local started = os.clock()
	while chestPanel.Visible and chestName.Text == shown and os.clock() - started < 7 do
		task.wait(0.1)
	end
	chestPanel.Visible = false
	task.wait(0.3) -- (a breath between two reveals)
end

Remotes.VictoryChest.OnClientEvent:Connect(function(item, kept, title)
	table.insert(revealQueue, { item = item, kept = kept, title = title })
	if revealing then
		return
	end
	revealing = true
	while #revealQueue > 0 do
		local entry = table.remove(revealQueue, 1)
		local ok, err = pcall(reveal, entry.item, entry.kept, entry.title)
		if not ok then
			warn("Chest reveal: " .. tostring(err))
		end
	end
	revealing = false
end)

-- gold earned at the end of a run
player:GetAttributeChangedSignal("LastGold"):Connect(function()
	local g = player:GetAttribute("LastGold") or 0
	if g > 0 then
		toast("+" .. g .. " gold for the blacksmith (open your Backpack)", Ui.GOLD)
	end
end)

-- controllers: the highlight jumps into the panel when it opens, B closes it
Ui.Gamepad.Panel(panel, { closeButton = closeButton, close = function()
	if panel.Visible then
		openBag() -- (closing through here also marks new gear as seen)
	end
end })
Ui.Gamepad.Panel(chestPanel, { default = chestOk })
-- on touch, Roblox's thumbstick and jump button hide while the backpack is open (its grid reached the thumbstick)
Ui.hideTouchControlsWhileOpen(panel)
