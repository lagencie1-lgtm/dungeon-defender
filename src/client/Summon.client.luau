-- The Summon screen (shared/Units, server/UnitService): summon defenders from a banner with the exact odds of the
-- next summon on screen, see the pity counts, and pick which unit each build card places (My defenders), or get the
-- one you want for a fixed price in Crests or gems.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Units = require(ReplicatedStorage.Shared.Units)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons)
local make, corner, stroke, label, button = Ui.make, Ui.corner, Ui.stroke, Ui.label, Ui.button

local player = Players.LocalPlayer

local gui = make("ScreenGui", { Name = "SummonHud", ResetOnSpawn = false, DisplayOrder = 3,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui })
Ui.fitRoot(gui, root, 964, 564)

-- (touch: every button at least 36 px on the smallest phone preset, like the Pets screen; lines at least 26 units)
local TAP = Ui.isTouch and 74 or 44
local menuButton = require(script.Parent.Menu).Add("Summon", "Summon", 9)

local state = nil -- the server's answer to GetUnits
local current = "Hall" -- the banner on screen, or "Mine" for My defenders

-- a line in one fixed size that wraps instead of shrinking (phone pass 2026-12-10: scaled names like "Skybreaker
-- Obelisk" shrank to 7-8 pt on an iPhone SE; 20-22 units bold read like the Pets screen's 26-unit lines)
local function fixed(lbl, size)
	lbl.TextScaled = false
	lbl.TextSize = size or 22
	lbl.TextWrapped = true
	return lbl
end

local function rarityColor(rarity)
	return Items.Rarities[rarity].Color
end

-- a unit's picture: its defender's painted icon on a plate in its rarity's colour
local function unitTile(parent, unit, size, zIndex, props)
	local color = rarityColor(unit.Rarity)
	local defaults = { Size = UDim2.fromOffset(size, size), BackgroundColor3 = color:Lerp(Color3.fromRGB(30, 24, 36), 0.72),
		ZIndex = zIndex, Parent = parent }
	for k, v in props or {} do
		defaults[k] = v
	end
	local tile = make("Frame", defaults, { corner(math.floor(size / 6)), stroke(color, 2) })
	local icon = Icons.Draw(tile, Config.TowerIcons[unit.Base], Config.Towers[unit.Base].Color,
		{ Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4) })
	icon.ZIndex = zIndex + 1
	for _, child in icon:GetDescendants() do
		if child:IsA("GuiObject") then
			child.ZIndex = zIndex + 1
		end
	end
	return tile
end

local panel = make("Frame", { Size = UDim2.fromOffset(940, 540), Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.DARK, Visible = false, ZIndex = 30, Parent = root },
	{ corner(18), stroke(Color3.fromRGB(214, 170, 80), 3) })
-- (full check 2026-12-21: the title ran into the wallet, "Summon12 Scrolls"; the title is 130 wide and the wallet
-- starts 26 further right. On touch the tabs stand beside the title and the wallet goes under them: one row less
-- above the list, so a defender's card and its buttons fit a phone, where the buttons were below the fold)
label({ Size = UDim2.fromOffset(130, 36), Position = UDim2.fromOffset(24, Ui.isTouch and 14 + (TAP - 36) / 2 or 16), Text = "Summon",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = panel })
local wallet = label({ Size = UDim2.fromOffset(Ui.isTouch and 640 or 420, 28), Position = Ui.isTouch and UDim2.fromOffset(24, TAP + 18) or UDim2.fromOffset(196, 20), Text = "",
	TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = panel })
local closeButton = button({ Size = UDim2.fromOffset(TAP, TAP), Position = UDim2.new(1, -18, 0, 14), AnchorPoint = Vector2.new(1, 0),
	Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 31, Parent = panel })
-- one line at the bottom for what just happened, on its own dark chip over the list, gone after a few seconds
-- (it used to keep a row of its own under the list, right against cards the list had cut off: "the footer is
-- drawn over the cards", full check 2026-12-21)
local message = label({ Size = UDim2.new(1, -48, 0, 32), Position = UDim2.new(0, 24, 1, -12), AnchorPoint = Vector2.new(0, 1), Text = "",
	TextColor3 = Ui.TEXT_DIM, BackgroundColor3 = Ui.DARK, BackgroundTransparency = 0.08, Visible = false, ZIndex = 45, Parent = panel })
corner(8).Parent = message
stroke(Color3.fromRGB(214, 170, 80), 1).Parent = message
make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 3),
	PaddingBottom = UDim.new(0, 3), Parent = message })
do
	local shown = 0
	message:GetPropertyChangedSignal("Text"):Connect(function()
		shown += 1
		local my = shown
		message.Visible = message.Text ~= ""
		if message.Text ~= "" then
			task.delay(6, function()
				if my == shown then
					message.Text = ""
				end
			end)
		end
	end)
end

-- the tabs: one per banner, then My defenders
local TAB_TOP = Ui.isTouch and 14 or 62
local TAB_W = Ui.isTouch and 162 or 212
local tabs = {}
local tabRow = make("Frame", { Size = Ui.isTouch and UDim2.new(1, -164 - 28 - TAP, 0, TAP) or UDim2.new(1, -48, 0, TAP),
	Position = UDim2.fromOffset(Ui.isTouch and 164 or 24, TAB_TOP), BackgroundTransparency = 1,
	ZIndex = 31, Parent = panel }, { make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder }) })
local BODY_TOP = Ui.isTouch and TAP + 50 or TAB_TOP + TAP + 10
local BODY_H = 540 - BODY_TOP - 14

local body = make("Frame", { Size = UDim2.new(1, -48, 0, BODY_H), Position = UDim2.fromOffset(24, BODY_TOP), BackgroundTransparency = 1,
	ZIndex = 31, Parent = panel })

local refresh -- (below)

local function addTab(id, text, color, order)
	local b = Ui.evenText(button({ Size = UDim2.fromOffset(TAB_W, TAP), Text = text, LayoutOrder = order,
		BackgroundColor3 = Ui.PANEL, ZIndex = 32, Parent = tabRow }), 22)
	tabs[id] = { button = b, color = color }
	b.Activated:Connect(function()
		current = id
		refresh()
	end)
end
for i, banner in Units.Banners do
	addTab(banner.Id, banner.Name, banner.Color, i)
end
addTab("Mine", "My defenders", Ui.GOLD, #Units.Banners + 1)

local function clearBody()
	for _, child in body:GetChildren() do
		child:Destroy()
	end
end

-------------------------------------------------------------------------------
-- the result card: every unit of the summon, rarest first, popping in one after another
-------------------------------------------------------------------------------
local reveal = make("Frame", { Size = UDim2.fromOffset(700, Ui.isTouch and 500 or 470), Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.DARK, Visible = false, ZIndex = 50, Parent = root },
	{ corner(18), stroke(Ui.GOLD, 4) })
local revealTitle = label({ Size = UDim2.new(1, -40, 0, 34), Position = UDim2.fromOffset(20, 14), Text = "", Font = Enum.Font.GothamBlack,
	TextColor3 = Ui.GOLD, ZIndex = 52, Parent = reveal })
local revealGrid = make("Frame", { Size = UDim2.new(1, -40, 0, 350), Position = UDim2.fromOffset(20, 56), BackgroundTransparency = 1,
	ZIndex = 52, Parent = reveal }, { make("UIGridLayout", { CellSize = UDim2.fromOffset(124, 170), CellPadding = UDim2.fromOffset(8, 8),
	HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }) })
local revealOk = button({ Size = UDim2.fromOffset(200, TAP), Position = UDim2.new(0.5, 0, 1, -14), AnchorPoint = Vector2.new(0.5, 1),
	BackgroundColor3 = Color3.fromRGB(60, 130, 60), Text = "Nice!", ZIndex = 52, Parent = reveal })
revealOk.Activated:Connect(function()
	reveal.Visible = false
end)
local revealToken = 0

local function resultLine(r)
	if r.new then
		return "New!"
	elseif r.crests then
		return "+" .. r.crests .. " Crests"
	end
	return r.stars .. " stars"
end

local function showResults(title, results)
	revealToken += 1
	local my = revealToken
	for _, child in revealGrid:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	revealTitle.Text = title
	reveal.Visible = true
	local best = results[1] and Units.ById[results[1].kind]
	reveal:FindFirstChildOfClass("UIStroke").Color = best and rarityColor(best.Rarity) or Ui.GOLD
	Ui.pop(reveal, 0.9)
	-- one after another, about 0.08 s apart (ten in 0.8 s), each settling with a small overshoot; nothing flashes
	for i, r in results do
		local unit = Units.ById[r.kind]
		local cell = make("Frame", { BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 52, Parent = revealGrid })
		local tile = unitTile(cell, unit, 64, 53, { Position = UDim2.new(0.5, 0, 0, 0), AnchorPoint = Vector2.new(0.5, 0) })
		fixed(label({ Size = UDim2.new(1, 0, 0, 48), Position = UDim2.fromOffset(0, 68), Text = unit.Name, TextColor3 = rarityColor(unit.Rarity),
			ZIndex = 53, Parent = cell }))
		fixed(label({ Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 118), Text = resultLine(r),
			ZIndex = 53, Parent = cell }))
		fixed(label({ Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 144),
			Text = r.chance and (r.pity and "sure pick" or Units.Percent(r.chance)) or "",
			TextColor3 = Ui.TEXT_DIM, ZIndex = 53, Parent = cell }), 22) -- (20 was 10 px on a Galaxy A06, 2026-12-16)
		Ui.pop(tile, unit.Rarity >= Units.LegendRarity and 1.35 or 1.2)
		if #results > 1 then
			task.wait(0.08)
			if my ~= revealToken then
				return
			end
		end
	end
	Ui.playSound("Coin")
end

-------------------------------------------------------------------------------
-- a banner: what it is, the pity counts, the summon buttons; on the right the exact odds of the next summon
-------------------------------------------------------------------------------
local function pityBar(parent, y, text, count, goal, color)
	fixed(label({ Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, y), Text = text, TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = parent }), 24)
	local bar = make("Frame", { Size = UDim2.new(1, -20, 0, 10), Position = UDim2.fromOffset(10, y + 30), BackgroundColor3 = Color3.fromRGB(30, 22, 16),
		ZIndex = 33, Parent = parent }, { corner(5) })
	make("Frame", { Size = UDim2.fromScale(math.clamp(count / goal, 0, 1), 1), BackgroundColor3 = color, ZIndex = 34, Parent = bar }, { corner(5) })
end

local function doSummon(bannerId, count, pay)
	local ok, result = Remotes.SummonUnits:InvokeServer(bannerId, count, pay)
	if ok and type(result) == "table" then
		message.Text = ""
		showResults(Units.Banner(bannerId).Name, result)
		state = Remotes.GetUnits:InvokeServer() or state
		refresh()
	else
		message.Text = tostring(result or "Try again")
		message.TextColor3 = Ui.BAD
	end
end

local function showBanner(banner)
	local pity = state and state.Pity or { Legend = 0, Mythic = 0 }
	local nextPity = Units.PityFor(pity.Legend, pity.Mythic)
	local odds = Units.Odds(banner.Id, nextPity)
	local left = make("Frame", { Size = UDim2.new(0, 430, 1, 0), BackgroundColor3 = Ui.PANEL, ZIndex = 32, Parent = body },
		{ corner(12), stroke(banner.Color, 2) })
	-- (the banner's name is on its tab, and its featured units' rows are lit in the odds list: on a phone the
	-- card has room for the odds, the pity bars and two rows of buttons only)
	-- the rarities of the next summon in two lines (they change when a pity summon is next)
	local parts = {}
	for _, r in Units.Rarities do
		local p = Units.RarityPercent(odds, r.Rarity)
		if p > 0 then
			table.insert(parts, Items.Rarities[r.Rarity].Name .. " " .. Units.Percent(p))
		end
	end
	-- (phone pass 2: two per line at 20 was still small on an iPhone SE; now a 2 x 2 grid at 24, "Legendary 5.20%"
	-- fits a half)
	for i, part in parts do
		fixed(label({ Size = UDim2.new(0.5, -10, 0, 28), Position = UDim2.new(((i - 1) % 2) * 0.5, 10, 0, 6 + math.floor((i - 1) / 2) * 30),
			Text = part, TextColor3 = i <= 2 and Color3.new(1, 1, 1) or banner.Color,
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = left }), 24)
	end
	-- the pity counts: shared by every banner, free summons count too
	local legendLeft = Units.PityLegend - pity.Legend
	local mythicLeft = Units.PityMythic - pity.Mythic
	pityBar(left, 70, nextPity == "Legend" and "Next: sure Legendary or better"
		or ("Sure Legendary in " .. legendLeft .. " summons"), pity.Legend, Units.PityLegend - 1, rarityColor(5))
	pityBar(left, 114, nextPity == "Mythic" and "Next: sure Mythic"
		or ("Sure Mythic in " .. mythicLeft .. " summons"), pity.Mythic, Units.PityMythic - 1, rarityColor(6))
	-- the buttons: Scrolls first (free), then gems; gems only where paid random items are allowed
	local scrolls = state and state.Scrolls or 0
	local y = 160
	local half = 205
	local s1 = button({ Size = UDim2.fromOffset(half, TAP), Position = UDim2.fromOffset(10, y), Text = "1 for 1 Scroll",
		BackgroundColor3 = Color3.fromRGB(60, 130, 60), ZIndex = 33, Parent = left })
	local s10 = button({ Size = UDim2.fromOffset(half, TAP), Position = UDim2.fromOffset(215, y), Text = "10 for 10 Scrolls",
		BackgroundColor3 = Color3.fromRGB(50, 105, 50), ZIndex = 33, Parent = left })
	s1.Activated:Connect(function()
		doSummon(banner.Id, 1, "Scrolls")
	end)
	s10.Activated:Connect(function()
		doSummon(banner.Id, 10, "Scrolls")
	end)
	s1.AutoButtonColor, s10.AutoButtonColor = scrolls >= 1, scrolls >= 10
	-- (a price you can't pay is grey, and the words keep clear of the rim: at 0 gems both gem buttons looked ready,
	-- and "1 for 1 Scroll" touched its borders, full check 2026-12-21)
	local function price(b, canPay)
		Ui.evenText(b, 26)
		if not canPay then
			b.BackgroundColor3 = Color3.fromRGB(69, 64, 65)
			b.TextColor3 = Ui.TEXT_DIM
			b.AutoButtonColor = false
		end
	end
	price(s1, scrolls >= 1)
	price(s10, scrolls >= 10)
	y += TAP + 6
	if state and state.Restricted then
		label({ Size = UDim2.new(1, -20, 0, 52), Position = UDim2.fromOffset(10, y), TextWrapped = true,
			Text = "Gem summons are off in your country. Scrolls work, and every defender has a fixed price in My defenders",
			TextColor3 = Ui.TEXT_DIM, ZIndex = 33, Parent = left })
	else
		local g1 = button({ Size = UDim2.fromOffset(half, TAP), Position = UDim2.fromOffset(10, y), Text = "1 for " .. Units.SummonGems .. " gems",
			BackgroundColor3 = Color3.fromRGB(40, 110, 140), ZIndex = 33, Parent = left })
		local g10 = button({ Size = UDim2.fromOffset(half, TAP), Position = UDim2.fromOffset(215, y), Text = "10 for " .. Units.TenGems .. " gems",
			BackgroundColor3 = Color3.fromRGB(30, 90, 120), ZIndex = 33, Parent = left })
		g1.Activated:Connect(function()
			doSummon(banner.Id, 1, "Gems")
		end)
		g10.Activated:Connect(function()
			doSummon(banner.Id, 10, "Gems")
		end)
		price(g1, (player:GetAttribute("Gems") or 0) >= Units.SummonGems)
		price(g10, (player:GetAttribute("Gems") or 0) >= Units.TenGems)
	end
	-- (what a summon always gives, in the free room under the buttons: as a line at the bottom of the screen it lay
	-- on the odds list, full check 2026-12-21)
	fixed(label({ Size = UDim2.new(1, -20, 0, 50), Position = UDim2.fromOffset(10, y + ((state and state.Restricted) and 58 or TAP + 8)),
		Text = "Every summon pays 1 Crest. Copies add stars", Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 33, Parent = left }), 22)
	-- the exact odds of the next summon, every unit
	local right = make("ScrollingFrame", { Size = UDim2.new(1, -442, 1, 0), Position = UDim2.fromOffset(442, 0), BackgroundColor3 = Ui.PANEL,
		BorderSizePixel = 0, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
		ZIndex = 32, Parent = body }, { corner(12), make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 12) }) })
	fixed(label({ Size = UDim2.new(1, 0, 0, #banner.Featured > 0 and 52 or 26), Text = #banner.Featured > 0 and "Exact odds of your next summon (lit = more often)"
		or "Exact odds of your next summon", LayoutOrder = 0, TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 33, Parent = right }))
	local featured = {}
	for _, id in banner.Featured do
		featured[id] = true
	end
	local rows = {}
	for _, entry in odds do
		table.insert(rows, entry)
	end
	-- rarest first, then the biggest chance first
	table.sort(rows, function(a, b)
		local ra, rb = Units.ById[a[1]].Rarity, Units.ById[b[1]].Rarity
		if ra ~= rb then
			return ra > rb
		end
		return a[2] > b[2]
	end)
	for i, entry in rows do
		local unit = Units.ById[entry[1]]
		local row = make("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 33, Parent = right })
		unitTile(row, unit, 40, 34, { Position = UDim2.fromOffset(0, 2) })
		-- (a featured unit's row is lit and its percent is bigger than its plain neighbours'; the header says what the
		-- lit rows mean, so the name keeps the whole width at 22)
		if featured[unit.Id] then
			row.BackgroundTransparency = 0.82
			row.BackgroundColor3 = banner.Color
			corner(8).Parent = row
		end
		fixed(label({ Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(48, 9), Text = unit.Name,
			TextColor3 = rarityColor(unit.Rarity), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 34, Parent = row }))
		fixed(label({ Size = UDim2.fromOffset(96, 26), Position = UDim2.new(1, -96, 0, 9), Text = entry[2] > 0 and Units.Percent(entry[2]) or "0%",
			TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 34, Parent = row }))
	end
end

-------------------------------------------------------------------------------
-- My defenders: every unit by its defender; owned ones go on the build card, the rest have their fixed prices
-------------------------------------------------------------------------------
local function ownedCopy(kind)
	local best
	for _, copy in state and state.Units or {} do
		if copy.kind == kind and (not best or (copy.stars or 1) > (best.stars or 1)) then
			best = copy
		end
	end
	return best
end

local function showMine()
	local list = make("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 32, Parent = body },
		{ make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local HttpService = game:GetService("HttpService")
	local okCleared, cleared = pcall(function()
		return HttpService:JSONDecode(player:GetAttribute("Cleared") or "{}")
	end)
	local okOwned, ownedData = pcall(function()
		return HttpService:JSONDecode(player:GetAttribute("Owned") or "{}")
	end)
	-- (device pass 2026-12-16: at 20 the card lines were 10 px on a Galaxy A06, whose Summon screen is drawn at 0.5;
	-- 22 makes 11, and the card is 16 taller for a third line of the unit's trick)
	local CARD_H = 166 + TAP
	-- The loadout (Config.Loadout): the defenders you bring into a run. One line on top says how many are in; every
	-- defender's row has one button, "Bring" or "Leave at home". The ones you bring come first, in bar order.
	local loadout = Config.LoadoutOf(player)
	-- (phone pass 2026-12-18: on a small phone one defender's row fills the list, so the five you bring were never on
	-- screen together. A strip on top shows them as icons in bar order; picking one leaves it at home.)
	local STRIP = TAP + 4
	local strip = make("Frame", { Name = "LoadoutStrip", Size = UDim2.new(1, -14, 0, STRIP), BackgroundTransparency = 1,
		LayoutOrder = 0, ZIndex = 33, Parent = list })
	fixed(label({ Name = "LoadoutLine", Size = UDim2.new(1, -(Config.Loadout.Size * (STRIP + 6) + 8), 1, 0), ZIndex = 33, Parent = strip,
		Text = "Your loadout: " .. #loadout .. " of " .. Config.Loadout.Size .. ". These are the cards on your build bar",
		TextColor3 = #loadout < Config.Loadout.Size and Ui.GOLD or Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left }), 23)
	for i = 1, Config.Loadout.Size do
		local towerType = loadout[i]
		local info = towerType and Config.Towers[towerType]
		local slotButton = button({ Name = "Slot" .. i, Size = UDim2.fromOffset(STRIP - 2, STRIP - 2), AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -(Config.Loadout.Size - i) * (STRIP + 6), 0.5, 0), Text = info and "" or "Empty",
			BackgroundColor3 = Ui.PANEL, BackgroundTransparency = info and 0 or 0.5, ZIndex = 34, Parent = strip })
		local rim = slotButton:FindFirstChildOfClass("UIStroke")
		if rim and info then
			rim.Color, rim.Thickness = Ui.GOLD, 2
		end
		if info then
			local icon = Icons.Draw(slotButton, Config.TowerIcons[towerType], info.Color,
				{ Size = UDim2.new(1, -10, 1, -10), Position = UDim2.fromOffset(5, 5), ZIndex = 35 })
			for _, child in icon:GetDescendants() do
				if child:IsA("GuiObject") then
					child.ZIndex = 35
				end
			end
			slotButton.Activated:Connect(function()
				local ok, why = Remotes.SetLoadout:InvokeServer(towerType, false)
				message.Text = ok and (info.DisplayName .. " stays at home") or tostring(why)
				message.TextColor3 = ok and Ui.TEXT_DIM or Ui.BAD
				refresh()
			end)
		else
			slotButton.TextColor3 = Ui.TEXT_DIM
			slotButton.Active = false
			slotButton.AutoButtonColor = false
			slotButton.Selectable = false
		end
	end
	for order, towerType in Config.TowerOrder do
		local info = Config.Towers[towerType]
		if not Config.TowerShown(towerType) then
			continue
		end
		local unlocked = Config.TowerUnlocked(towerType, okCleared and cleared or {}, okOwned and ownedData and ownedData.Towers or {})
		local slot = table.find(loadout, towerType)
		local units = Units.For(towerType)
		-- (device pass 2026-12-18, Galaxy A06 at 0.49: the Bring button was 32 px tall and the line 10 px; the head row is
		-- 4 taller, the button fills it and the line is 23, which makes 37 px and 11 px there)
		local HEAD_ROW = TAP + 4
		local HEAD = HEAD_ROW + 6
		-- (in the loadout first, in bar order; then the unlocked ones; the locked ones last)
		local group = make("Frame", { Size = UDim2.new(1, -14, 0, HEAD + (#units > 0 and CARD_H or 0)), BackgroundTransparency = 1,
			LayoutOrder = slot or ((unlocked and 20 or 40) + order), ZIndex = 32, Parent = list })
		local head = make("Frame", { Name = "Head_" .. towerType, Size = UDim2.new(1, 0, 0, HEAD_ROW), BackgroundColor3 = Ui.PANEL,
			BackgroundTransparency = slot and 0 or 0.5, ZIndex = 32, Parent = group }, { corner(10), stroke(slot and Ui.GOLD or Ui.PANEL, slot and 2 or 1) })
		local headIcon = Icons.Draw(head, Config.TowerIcons[towerType], info.Color,
			{ Size = UDim2.fromOffset(TAP - 8, TAP - 8), Position = UDim2.fromOffset(6, 4), ZIndex = 33 })
		for _, child in headIcon:GetDescendants() do
			if child:IsA("GuiObject") then
				child.ZIndex = 33
			end
		end
		fixed(label({ Size = UDim2.new(1, -(TAP + 250), 1, 0), Position = UDim2.fromOffset(TAP + 6, 0), ZIndex = 33, Parent = head,
			Text = info.DisplayName .. "  ·  " .. (unlocked and info.Description or (Config.TowerUnlockText(towerType) .. " to unlock")),
			TextColor3 = unlocked and Color3.new(1, 1, 1) or Ui.GOLD, TextXAlignment = Enum.TextXAlignment.Left }), 23)
		if unlocked then
			local bring = button({ Name = "Bring", Size = UDim2.fromOffset(220, HEAD_ROW - 2), Position = UDim2.new(1, -6, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
				Text = slot and "Leave at home" or "Bring", ZIndex = 34, Parent = head,
				BackgroundColor3 = slot and Color3.fromRGB(110, 90, 40) or Color3.fromRGB(60, 130, 60) })
			bring.Activated:Connect(function()
				local ok, why = Remotes.SetLoadout:InvokeServer(towerType, not slot)
				if not ok then
					message.Text, message.TextColor3 = tostring(why), Ui.BAD
				else
					message.Text, message.TextColor3 = slot and (info.DisplayName .. " stays at home") or (info.DisplayName .. " is in your loadout"), Ui.TEXT_DIM
				end
				refresh()
			end)
		end
		local row = make("Frame", { Size = UDim2.new(1, 0, 0, CARD_H), Position = UDim2.fromOffset(0, HEAD), BackgroundTransparency = 1,
			Visible = #units > 0, ZIndex = 32, Parent = group }, { make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder }) })
		for i, unit in Units.For(towerType) do
			local color = rarityColor(unit.Rarity)
			local copy = ownedCopy(unit.Id)
			local onCard = copy and state.Squad[towerType] == copy.id
			local card = make("Frame", { Size = UDim2.fromOffset(210, CARD_H), BackgroundColor3 = Ui.PANEL, LayoutOrder = i, ZIndex = 33,
				Parent = row }, { corner(12), stroke(onCard and Ui.GOLD or color, onCard and 3 or 2) })
			local tile = unitTile(card, unit, 52, 34, { Position = UDim2.fromOffset(8, 8) })
			if not copy then
				tile.BackgroundTransparency = 0.5
			end
			fixed(label({ Size = UDim2.fromOffset(140, 52), Position = UDim2.fromOffset(64, 4), Text = unit.Name, TextColor3 = color,
				TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 34, Parent = card }))
			fixed(label({ Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 62),
				Text = copy and ((onCard and "In use  ·  " or "") .. copy.stars .. "/" .. Units.MaxStars .. " stars") or Items.Rarities[unit.Rarity].Name,
				TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 34, Parent = card }), 22)
			fixed(label({ Size = UDim2.new(1, -16, 0, 68), Position = UDim2.fromOffset(8, 90), Text = unit.Text,
				TextColor3 = Color3.new(1, 1, 1), ZIndex = 34, Parent = card }), 22)
			if copy then
				local use = button({ Size = UDim2.new(1, -16, 0, TAP), Position = UDim2.new(0, 8, 1, -8), AnchorPoint = Vector2.new(0, 1),
					Text = onCard and "Take off card" or "Use on card",
					BackgroundColor3 = onCard and Color3.fromRGB(110, 90, 40) or Color3.fromRGB(60, 130, 60), ZIndex = 34, Parent = card })
				use.Activated:Connect(function()
					local ok, why = Remotes.SetSquad:InvokeServer(towerType, (not onCard) and copy.id or nil)
					if not ok then
						message.Text, message.TextColor3 = tostring(why), Ui.BAD
					end
					state = Remotes.GetUnits:InvokeServer() or state
					refresh()
				end)
			else
				-- the fixed prices: Crests (every summon pays one) or gems (also the route where gem summons are off)
				local crest = button({ Size = UDim2.new(0.5, -12, 0, TAP), Position = UDim2.new(0, 8, 1, -8), AnchorPoint = Vector2.new(0, 1),
					Text = Units.CrestPrice[unit.Rarity] .. " Crests", BackgroundColor3 = Color3.fromRGB(110, 90, 40), ZIndex = 34, Parent = card })
				local gems = button({ Size = UDim2.new(0.5, -12, 0, TAP), Position = UDim2.new(1, -8, 1, -8), AnchorPoint = Vector2.new(1, 1),
					Text = Units.GemPrice[unit.Rarity] .. " gems", BackgroundColor3 = Color3.fromRGB(40, 110, 140), ZIndex = 34, Parent = card })
				local function buy(pay)
					local ok, result = Remotes.BuyUnit:InvokeServer(unit.Id, pay)
					if ok and type(result) == "table" then
						message.Text = ""
						showResults("Yours: " .. unit.Name, { result })
						state = Remotes.GetUnits:InvokeServer() or state
						refresh()
					else
						message.Text, message.TextColor3 = tostring(result or "Try again"), Ui.BAD
					end
				end
				for b, canPay in { [crest] = (player:GetAttribute("Crests") or 0) >= Units.CrestPrice[unit.Rarity],
					[gems] = (player:GetAttribute("Gems") or 0) >= Units.GemPrice[unit.Rarity] } do
					Ui.evenText(b, 24)
					if not canPay then
						b.BackgroundColor3 = Color3.fromRGB(69, 64, 65)
						b.TextColor3 = Ui.TEXT_DIM
						b.AutoButtonColor = false
					end
				end
				crest.Activated:Connect(function()
					buy("Crests")
				end)
				gems.Activated:Connect(function()
					buy("Gems")
				end)
			end
		end
	end
end

refresh = function()
	clearBody()
	for id, tab in tabs do
		local on = id == current
		tab.button.BackgroundColor3 = on and tab.color:Lerp(Ui.PANEL, 0.45) or Ui.PANEL
		tab.button.TextColor3 = on and Color3.new(1, 1, 1) or Ui.TEXT_DIM
	end
	wallet.Text = (player:GetAttribute("Scrolls") or 0) .. " Scrolls  ·  " .. (player:GetAttribute("Crests") or 0) .. " Crests  ·  "
		.. (player:GetAttribute("Gems") or 0) .. " gems"
	if current == "Mine" then
		showMine()
	else
		showBanner(Units.Banner(current) or Units.Banners[1])
	end
	-- (the rows were rebuilt: a controller's highlight goes back into the panel)
	if panel.Visible then
		task.defer(Ui.Gamepad.Focus)
	end
end

player.AttributeChanged:Connect(function(name)
	if panel.Visible and name == "Loadout" and current == "Mine" then
		refresh() -- (the loadout changed: the rows' order and buttons)
	end
	if panel.Visible and (name == "Scrolls" or name == "Crests" or name == "Gems") then
		wallet.Text = (player:GetAttribute("Scrolls") or 0) .. " Scrolls  ·  " .. (player:GetAttribute("Crests") or 0) .. " Crests  ·  "
			.. (player:GetAttribute("Gems") or 0) .. " gems"
	end
end)

local function toggle()
	panel.Visible = not panel.Visible
	if panel.Visible then
		refresh() -- (before asking the server, so the screen is never empty while it answers)
		state = Remotes.GetUnits:InvokeServer() or state
		message.Text = ""
		Ui.pop(panel, 0.85)
		refresh()
	else
		reveal.Visible = false
	end
end
menuButton.Activated:Connect(toggle)
menuButton.Press.Event:Connect(toggle)
closeButton.Activated:Connect(function()
	panel.Visible = false
	reveal.Visible = false
end)
-- OpenPanel("Summon", tab, results): opens on a banner's tab or "Mine"; results (a summon the server made, e.g. a
-- gift) shows on the result card
Remotes.OpenPanel.OnClientEvent:Connect(function(name, tab, results)
	if name ~= "Summon" then
		return
	end
	if type(tab) == "string" and (tab == "Mine" or Units.Banner(tab)) then
		current = tab
	end
	if not panel.Visible then
		toggle()
	else
		state = Remotes.GetUnits:InvokeServer() or state
		refresh()
	end
	if type(results) == "table" and #results > 0 then
		showResults((Units.Banner(current) or Units.Banners[1]).Name, results)
	end
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.U then
		toggle()
	end
end)

Ui.hideTouchControlsWhileOpen(panel)
Ui.Gamepad.Panel(panel, { closeButton = closeButton, close = function()
	panel.Visible = false
	reveal.Visible = false
end })
Ui.Gamepad.Panel(reveal, { default = revealOk })
