-- The Pets screen: hatch eggs with gold or gems (the exact chances of the next hatch and the pity count are shown before you buy),
-- pick the pet that follows you, evolve pets, fuse five of a kind into a Golden or Rainbow one,
-- recycle spare pets into Pet Dust and buy the pet you want with Dust in the Pet Index.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local make, corner, stroke, label, button = Ui.make, Ui.corner, Ui.stroke, Ui.label, Ui.button

local player = Players.LocalPlayer

local gui = make("ScreenGui", { Name = "PetHud", ResetOnSpawn = false, DisplayOrder = 3,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui })
Ui.fitRoot(gui, root, 964, 564)

local Art = require(ReplicatedStorage.Shared.Art)
local TweenService = game:GetService("TweenService")

-- touch: panel buttons at least 36 px on the smallest phone preset (this screen's scale there: 0.5)
local PET_TAP = Ui.isTouch and 74 or 44
local LIST_TOP = Ui.isTouch and 96 or 66 -- (touch: the pet list starts under the bigger close button)
local ROW_DROP = Ui.isTouch and 12 or 0 -- (touch: the lines under the taller row buttons move down)
-- the Fuse card and Dust shop on touch: their buttons are PET_TAP tall like every other button here
local FUSE_TOP = Ui.isTouch and PET_TAP + 16 or 66 -- where the Fuse card's rows start (under Fuse all)
local FUSE_ROW = Ui.isTouch and PET_TAP + 8 or 58 -- a Fuse card row, tall enough for its Fuse button
local SHOP_H = PET_TAP + 4 -- the Dust shop bar under the Pet Index
-- (touch: the small lines at a fixed 25, 11 px on the smallest phone, where this screen's scale is about 0.46; scaled
-- to their boxes they came out 8-10 px there: the odds, the pity line, "Fetches...", the Dust line, "5/5". Full check
-- 2026-12-21, device text check on the old Android; a fixed 22 still measured 10 px)
local SMALL_TEXT = Ui.isTouch and { TextScaled = false, TextSize = 25 } or {}
local function small(props)
	for k, v in SMALL_TEXT do
		props[k] = v
	end
	return props
end
local petButton = require(script.Parent.Menu).Add("Pets", "Pets", 6)

local function rarityColor(kind)
	return Items.Rarities[Config.Pets[kind].Rarity].Color
end
local STARLIT = Color3.fromRGB(170, 200, 255) -- the Collection Book's ultra-rare form (Config.StarlitChance)

local function petImage(kind)
	return Art.Image("pet_" .. string.lower(kind))
end
local function eggImage(egg)
	return Art.Image("egg_" .. string.lower((string.gsub(egg.Id, "Egg$", ""))))
end

-- 15000 -> "15k": a reward under a 62-unit tile stays one readable size
local function shortNumber(n)
	if n >= 1000 then
		return (string.gsub(string.format("%.1fk", n / 1000), "%.0k$", "k"))
	end
	return tostring(n)
end

local function rainbowGradient(parent)
	local keys = {}
	for i, hue in Config.RainbowHues do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#Config.RainbowHues - 1), hue))
	end
	return make("UIGradient", { Color = ColorSequence.new(keys), Rotation = 30, Parent = parent })
end

-- a Golden or Rainbow tile: a gold (or rainbow) rim and the tier's name on a strip along the bottom
local function tierMark(tile, tier, size, zIndex)
	local info = Config.PetTiers[tier or 0]
	if not info or not info.Color then
		return
	end
	local rim = tile:FindFirstChildOfClass("UIStroke")
	rim.Thickness = 3
	rim.Color = tier == 2 and Color3.new(1, 1, 1) or info.Color
	if tier == 2 then
		rainbowGradient(rim)
	end
	local strip = make("Frame", { Size = UDim2.new(1, 0, 0, math.max(16, math.floor(size * 0.32))), Position = UDim2.fromScale(0, 1),
		AnchorPoint = Vector2.new(0, 1), BackgroundColor3 = Color3.fromRGB(30, 22, 16), BackgroundTransparency = 0.25,
		ZIndex = zIndex + 2, Parent = tile }, { corner(math.floor(size / 6)) })
	local text = label({ Size = UDim2.new(1, -4, 1, -2), Position = UDim2.fromOffset(2, 1), Text = info.Name,
		TextColor3 = tier == 2 and Color3.new(1, 1, 1) or info.Color, ZIndex = zIndex + 3, Parent = strip })
	if tier == 2 then
		rainbowGradient(text)
	end
end

-- a square tile with a pet's picture on a plate in its rarity colour (its name when the picture isn't loaded)
local function petTile(parent, kind, size, zIndex, props, tier)
	local color = rarityColor(kind)
	local defaults = { Size = UDim2.fromOffset(size, size), BackgroundColor3 = color:Lerp(Color3.fromRGB(30, 24, 36), 0.72),
		ZIndex = zIndex, Parent = parent }
	for k, v in props or {} do
		defaults[k] = v
	end
	local tile = make("Frame", defaults, { corner(math.floor(size / 6)), stroke(color, 2) })
	local image = petImage(kind)
	if image then
		make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, -6, 1, -6), Position = UDim2.fromOffset(3, 3),
			Image = image, ScaleType = Enum.ScaleType.Fit, ZIndex = zIndex + 1, Parent = tile })
	else
		label({ Size = UDim2.new(1, -4, 1, -4), Position = UDim2.fromOffset(2, 2), Text = Config.Pets[kind].Name, TextWrapped = true,
			TextColor3 = color, ZIndex = zIndex + 1, Parent = tile })
	end
	tierMark(tile, tier, size, zIndex)
	return tile
end

local panel = make("Frame", { Size = UDim2.fromOffset(940, 540), Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.DARK, Visible = false, ZIndex = 30, Parent = root },
	{ corner(18), stroke(Color3.fromRGB(140, 255, 160), 3) })
label({ Size = UDim2.fromOffset(120, 36), Position = UDim2.fromOffset(24, 16), Text = "Pets",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = panel })
local goldLabel = label({ Size = UDim2.fromOffset(200, 28), Position = UDim2.fromOffset(130, 20), Text = "",
	TextColor3 = Ui.GOLD, ZIndex = 31, Parent = panel })
-- (phone rule, 2026-11-24: every line on this screen is at least 26 units tall, bold and short; 18-22 unit Gotham
-- lines measured 6-9 pt on an iPhone 13, the Fuse card's 26-unit bold lines 13 pt)
-- (touch: two rows, at most 25 high: "New pet in your Index: +200 gold, +10 gems" on one row was 10 px on the
-- smallest phone, map 4 pass 2026-12-22; a ten-egg hatch's long list of names still shrinks to fit)
local message = label({ Size = UDim2.fromOffset(440, Ui.isTouch and 60 or 28), Position = UDim2.fromOffset(350, Ui.isTouch and 6 or 20), Text = "",
	TextWrapped = Ui.isTouch, TextColor3 = Ui.TEXT_DIM, ZIndex = 31, Parent = panel },
	{ make("UITextSizeConstraint", { MaxTextSize = Ui.isTouch and 25 or 100 }) })
local closeButton = button({ Size = UDim2.fromOffset(PET_TAP, PET_TAP), Position = UDim2.new(1, -18, 0, 14), AnchorPoint = Vector2.new(1, 0),
	Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 31, Parent = panel })

-------------------------------------------------------------------------------
-- the hatch reveal: the egg shakes, then the pet pops out
-------------------------------------------------------------------------------
local reveal = make("Frame", { Size = UDim2.fromOffset(380, 400), Position = UDim2.fromScale(0.5, 0.48),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.DARK, Visible = false, ZIndex = 50, Parent = root },
	{ corner(18), stroke(Ui.GOLD, 4) })
local revealTitle = label({ Size = UDim2.new(1, -40, 0, 34), Position = UDim2.fromOffset(20, 18), Text = "", Font = Enum.Font.GothamBlack,
	TextColor3 = Ui.GOLD, ZIndex = 52, Parent = reveal })
local revealSlot = make("Frame", { Size = UDim2.fromOffset(180, 180), Position = UDim2.new(0.5, 0, 0, 150),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.PANEL, ZIndex = 52, Parent = reveal }, { corner(22), stroke(Ui.GOLD, 4) })
local revealPicture = make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, -16, 1, -16), Position = UDim2.fromOffset(8, 8),
	ScaleType = Enum.ScaleType.Fit, ZIndex = 53, Parent = revealSlot })
local revealName = label({ Size = UDim2.new(1, -40, 0, 36), Position = UDim2.fromOffset(20, 250), Text = "", Font = Enum.Font.GothamBlack,
	ZIndex = 52, Parent = reveal })
local revealInfo = label({ Size = UDim2.new(1, -40, 0, 24), Position = UDim2.fromOffset(20, 290), Text = "", Font = Enum.Font.Gotham,
	TextColor3 = Ui.TEXT_DIM, ZIndex = 52, Parent = reveal })
local revealOk = button({ Size = UDim2.fromOffset(180, Ui.isTouch and PET_TAP or 46), Position = UDim2.new(0.5, 0, 1, -22), AnchorPoint = Vector2.new(0.5, 1),
	BackgroundColor3 = Color3.fromRGB(60, 130, 60), Text = "Nice!", ZIndex = 52, Parent = reveal })
revealOk.Activated:Connect(function()
	reveal.Visible = false
end)
local revealToken = 0
local function showReveal(egg, pet, chance)
	revealToken += 1
	local my = revealToken
	local info = Config.Pets[pet.kind]
	local color = pet.starlit and STARLIT or rarityColor(pet.kind)
	reveal.Visible = true
	revealTitle.Text = egg.Name
	revealName.Text = ""
	revealInfo.Text = "..."
	revealPicture.Image = eggImage(egg) or ""
	revealSlot.BackgroundColor3 = Ui.PANEL
	revealSlot:FindFirstChildOfClass("UIStroke").Color = Ui.GOLD
	reveal:FindFirstChildOfClass("UIStroke").Color = Ui.GOLD
	Ui.pop(reveal, 0.7)
	-- the egg wobbles, faster and faster
	for i = 1, 6 do
		if my ~= revealToken then
			return
		end
		TweenService:Create(revealPicture, TweenInfo.new(0.09), { Rotation = (i % 2 == 0 and 1 or -1) * (6 + i * 2) }):Play()
		task.wait(0.19 - i * 0.015)
	end
	if my ~= revealToken then
		return
	end
	revealPicture.Rotation = 0
	revealPicture.Image = petImage(pet.kind) or ""
	revealSlot.BackgroundColor3 = color:Lerp(Color3.fromRGB(30, 24, 36), 0.65)
	revealSlot:FindFirstChildOfClass("UIStroke").Color = color
	reveal:FindFirstChildOfClass("UIStroke").Color = color
	revealName.Text = Config.PetNameOf(pet)
	revealName.TextColor3 = color
	revealInfo.Text = string.format("%s  ·  %s chance", Items.Rarities[info.Rarity].Name,
		chance >= 1 and string.format("%.0f%%", chance) or string.format("%.2f%%", chance))
		.. (pet.starlit and string.format("  ·  Starlit 1 in %d", math.floor(1 / Config.StarlitChance + 0.5)) or "")
	Ui.pop(revealSlot, info.Rarity >= 5 and 2 or 1.5)
	Ui.pop(revealName, 1.4)
	Ui.playSound("Coin")
end

-- the same card for a fused pet or a pet bought with Dust: no egg, the pet pops in at once
local function showResult(title, pet, info)
	revealToken += 1
	local tier = Config.PetTierOf(pet)
	local color = tier.Color or rarityColor(pet.kind)
	reveal.Visible = true
	revealTitle.Text = title
	revealPicture.Rotation = 0
	revealPicture.Image = petImage(pet.kind) or ""
	revealSlot.BackgroundColor3 = color:Lerp(Color3.fromRGB(30, 24, 36), 0.65)
	revealSlot:FindFirstChildOfClass("UIStroke").Color = color
	reveal:FindFirstChildOfClass("UIStroke").Color = color
	revealName.Text = Config.PetNameOf(pet)
	revealName.TextColor3 = color
	revealInfo.Text = info
	Ui.pop(reveal, 0.85)
	Ui.pop(revealSlot, 1.3)
	Ui.playSound("Coin")
end

-------------------------------------------------------------------------------
-- eggs on the left: the egg, its price, and a picture of every pet inside with its chance
-------------------------------------------------------------------------------
local eggColumn = make("ScrollingFrame", { Size = UDim2.fromOffset(440, 450), Position = UDim2.fromOffset(24, 66),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(), ZIndex = 31, Parent = panel }, { make("UIListLayout", { Padding = UDim.new(0, 10) }) })
-- (built each time the screen opens: the pictures load a moment after the game starts)
local eggLinks = {} -- the pity listeners of the cards on screen (dropped when the cards are rebuilt)
local function buildEggs()
	for _, link in eggLinks do
		link:Disconnect()
	end
	table.clear(eggLinks)
	for _, child in eggColumn:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i, egg in Config.Eggs do
		local rows = math.ceil(#egg.Chances / 4)
		-- gem hatching (paid random item): only where the player's country allows it (server attribute)
		local gems = egg.GemPrice ~= nil and player:GetAttribute("PaidRandomRestricted") == false
		local GEM_ROW = gems and PET_TAP + 8 or 0
		local PITY_ROW = 26
		local card = make("Frame", { Size = UDim2.fromOffset(428, PET_TAP + 66 + GEM_ROW + PITY_ROW + rows * 92 + (Ui.isTouch and 52 or 26)),
			BackgroundColor3 = Ui.PANEL, LayoutOrder = i, ZIndex = 32, Parent = eggColumn }, { corner(12), stroke(egg.Color, 2) })
		local eggSlot = make("Frame", { Size = UDim2.fromOffset(88, 88), Position = UDim2.fromOffset(10, 10),
			BackgroundColor3 = egg.Color:Lerp(Color3.fromRGB(30, 24, 36), 0.7), ZIndex = 33, Parent = card }, { corner(14), stroke(egg.Color, 2) })
		make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4),
			Image = eggImage(egg) or "", ScaleType = Enum.ScaleType.Fit, ZIndex = 34, Parent = eggSlot })
		label({ Size = UDim2.fromOffset(300, 30), Position = UDim2.fromOffset(110, 10), Text = egg.Name, TextColor3 = egg.Color,
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = card })
		local hatch = button({ Size = UDim2.fromOffset(212, PET_TAP), Position = UDim2.fromOffset(110, 50),
			BackgroundColor3 = Color3.fromRGB(60, 130, 60), Text = "Hatch: " .. egg.Price .. " gold", ZIndex = 33, Parent = card })
		-- three at once: the same price each and the same odds
		local hatch3 = button({ Size = UDim2.fromOffset(80, PET_TAP), Position = UDim2.fromOffset(330, 50),
			BackgroundColor3 = Color3.fromRGB(50, 105, 50), Text = "x3", ZIndex = 33, Parent = card })
		local gemHatch, gemHatch3
		if gems then
			gemHatch = button({ Size = UDim2.fromOffset(212, PET_TAP), Position = UDim2.fromOffset(110, 58 + PET_TAP),
				BackgroundColor3 = Color3.fromRGB(50, 110, 150), Text = "Hatch: " .. egg.GemPrice .. " gems", ZIndex = 33, Parent = card })
			gemHatch3 = button({ Size = UDim2.fromOffset(80, PET_TAP), Position = UDim2.fromOffset(330, 58 + PET_TAP),
				BackgroundColor3 = Color3.fromRGB(40, 90, 125), Text = "x3", ZIndex = 33, Parent = card })
		end
		-- the pity line: how many hatches until a sure Legendary or better
		local pityLine = label(small({ Size = UDim2.new(1, -20, 0, Ui.isTouch and 26 or 22), Position = UDim2.fromOffset(10, PET_TAP + 60 + GEM_ROW),
			Text = "", TextColor3 = Items.Rarities[Config.EggPityRarity].Color, TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 33, Parent = card }))
		-- what can come out, with the exact odds of the NEXT hatch (they switch when pity is reached)
		local inside = make("Frame", { Size = UDim2.new(1, -20, 0, rows * 92), Position = UDim2.fromOffset(10, PET_TAP + 62 + GEM_ROW + PITY_ROW),
			BackgroundTransparency = 1, ZIndex = 33, Parent = card },
			{ make("UIGridLayout", { CellSize = UDim2.fromOffset(96, 86), CellPadding = UDim2.fromOffset(6, 6),
				SortOrder = Enum.SortOrder.LayoutOrder }) })
		local percentLabels = {}
		for n, c in egg.Chances do
			local cell = make("Frame", { BackgroundTransparency = 1, LayoutOrder = n, ZIndex = 33, Parent = inside })
			petTile(cell, c[1], 62, 34, { Position = UDim2.new(0.5, 0, 0, 0), AnchorPoint = Vector2.new(0.5, 0) })
			percentLabels[n] = label(small({ Size = UDim2.new(1, 0, 0, Ui.isTouch and 26 or 20), Position = UDim2.fromOffset(0, Ui.isTouch and 62 or 64),
				Text = "", TextColor3 = rarityColor(c[1]), ZIndex = 34, Parent = cell }))
		end
		-- the Collection Book's ultra-rare form: the same exact chance on top of every pet above
		label({ Size = UDim2.new(1, -20, 0, Ui.isTouch and 48 or 22), Position = UDim2.new(0, 10, 1, Ui.isTouch and -52 or -28),
			Text = string.format("Any pet: 1 in %d hatches Starlit (%.2f%%)", math.floor(1 / Config.StarlitChance + 0.5),
				Config.StarlitChance * 100),
			-- (touch: 23, 11 px on the smallest phone; 18 was 8 px there)
			Font = Enum.Font.Gotham, TextScaled = false, TextSize = Ui.isTouch and 23 or 18, TextColor3 = STARLIT, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 34, Parent = card })
		local function refreshOdds()
			local done = player:GetAttribute("PetPity_" .. egg.Id) or 0
			local left = egg.PityAt and math.max(1, egg.PityAt - done) or nil
			local pity = left == 1
			for n, c in Config.EggOdds(egg, pity) do
				local percent = c[2]
				-- (Roblox odds rule: a number for every outcome; whole numbers stay short, the rest keep their decimals)
				percentLabels[n].Text = percent == math.floor(percent) and string.format("%d%%", percent)
					or percent >= 1 and string.format("%.1f%%", percent) or string.format("%.2f%%", percent)
			end
			if not left then
				pityLine.Text = ""
			elseif pity then
				-- (touch: the short words, so the line fits at 11 px on the smallest phone)
				pityLine.Text = Ui.isTouch and "Next hatch: sure Legendary+" or "Next hatch: Legendary or better for sure"
			else
				pityLine.Text = string.format(Ui.isTouch and "Sure Legendary+ in %d hatches" or "Legendary or better for sure within %d hatches", left)
			end
		end
		refreshOdds()
		table.insert(eggLinks, player:GetAttributeChangedSignal("PetPity_" .. egg.Id):Connect(refreshOdds))
		local function hatchThree(pay)
			local ok, result = Remotes.HatchEgg:InvokeServer(egg.Id, 3, pay)
			if ok and type(result) == "table" and result[1] then
				-- the rarest of the three gets the reveal, the line names all three
				local names = {}
				local indexGold = 0
				for _, pet in result do
					table.insert(names, Config.Pets[pet.kind].Name)
					indexGold += pet.indexGold or 0
				end
				local best = result[1]
				message.Text = "Hatched: " .. table.concat(names, ", ") .. (indexGold > 0 and (" · Pet Index +" .. indexGold .. " gold") or "")
				message.TextColor3 = Ui.GOLD
				task.spawn(showReveal, egg, best, best.chance or 0)
			else
				message.Text = (type(result) == "string" and result) or "Can't hatch"
				message.TextColor3 = Ui.BAD
			end
		end
		local function hatchOne(pay)
			local ok, result = Remotes.HatchEgg:InvokeServer(egg.Id, 1, pay)
			if ok then
				message.Text = ""
				if (result.indexGold or 0) > 0 then
					-- a new kind: what the Pet Index paid for it
					message.Text = string.format("New pet in your Index: +%d gold, +%d gems", result.indexGold, result.indexGems or 0)
					message.TextColor3 = Ui.GOLD
				end
				task.spawn(showReveal, egg, result, result.chance or 0)
			else
				message.Text = result or "Can't hatch"
				message.TextColor3 = Ui.BAD
			end
		end
		hatch.Activated:Connect(function()
			hatchOne(nil)
		end)
		-- the device pass presses Hatch through this (scripts can't click); the first egg's button only
		if i == 1 then
			hatch.Name = "Hatch"
			make("BindableEvent", { Name = "Press", Parent = hatch }).Event:Connect(function()
				hatchOne(nil)
			end)
		end
		hatch3.Activated:Connect(function()
			hatchThree(nil)
		end)
		if gems then
			gemHatch.Activated:Connect(function()
				hatchOne("Gems")
			end)
			gemHatch3.Activated:Connect(function()
				hatchThree("Gems")
			end)
		end
	end
end

-------------------------------------------------------------------------------
-- your pets on the right
-------------------------------------------------------------------------------
local list = make("ScrollingFrame", { Size = UDim2.fromOffset(430, 516 - LIST_TOP), Position = UDim2.new(1, -24, 0, LIST_TOP), AnchorPoint = Vector2.new(1, 0),
	BackgroundColor3 = Color3.fromRGB(35, 28, 48), BorderSizePixel = 0, ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 31, Parent = panel },
	{ corner(10), make("UIListLayout", { Padding = UDim.new(0, 6) }),
		make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingTop = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }) })

local pets, equippedId = {}, nil
local team, index, slots = {}, {}, 1 -- the ids walking with you (lead first), the kinds ever hatched, open team slots
local dust = 0 -- Pet Dust, from recycling spare pets
local shopKind = nil -- the pet picked in the Pet Index to buy with Dust
local refresh -- (below)

local function take(list2, equipped, team2, index2, slots2, dust2)
	pets, equippedId = list2 or {}, equipped
	team, index, slots = team2 or (equipped and { equipped } or {}), index2 or {}, slots2 or 1
	dust = tonumber(dust2) or dust
end

-- helper = a team pet that is not the lead: it gives a part of its bonus
local function bonusText(pet, helper)
	local info = Config.Pets[pet.kind]
	local value = Config.PetBonusValue(pet) * (helper and Config.PetHelperBonus or 1)
	return string.format("+%.1f%% %s", value, Items.Stats[info.Stat] and Items.Stats[info.Stat].Name or info.Stat)
end

-- the Pet Index under the eggs: every kind of pet, the ones you have hatched in colour. (It was on top, so on a
-- phone the eggs and their odds started below the fold and a player could buy a hatch without ever seeing the
-- chances: full check 2026-12-21. Now the first egg's buttons and its exact odds show as the screen opens.)
local function buildIndex()
	local old = eggColumn:FindFirstChild("IndexCard")
	if old then
		old:Destroy()
	end
	-- (lists sort by name unless told otherwise: the eggs are cards 1 to 3, the Index card 100 after them)
	eggColumn:FindFirstChildOfClass("UIListLayout").SortOrder = Enum.SortOrder.LayoutOrder
	local kinds = {}
	for kind in Config.Pets do
		table.insert(kinds, kind)
	end
	table.sort(kinds, function(a, b)
		local ra, rb = Config.Pets[a].Rarity, Config.Pets[b].Rarity
		if ra ~= rb then
			return ra < rb
		end
		return a < b
	end)
	local found = 0
	for _, kind in kinds do
		if index[kind] then
			found += 1
		end
	end
	local nextAt = nil
	for _, m in Config.PetIndexMilestones do
		if found < m.At then
			nextAt = m
			break
		end
	end
	-- (touch: 4 bigger tiles a row; 62 was 30 px on a phone, device pass 2026-12-12)
	local cellSize = Ui.isTouch and 96 or 62
	local perRow = Ui.isTouch and 4 or 6
	local rows = math.ceil(#kinds / perRow)
	local card = make("Frame", { Name = "IndexCard", Size = UDim2.fromOffset(428, 70 + rows * (cellSize + 6) + SHOP_H + 10), BackgroundColor3 = Ui.PANEL,
		LayoutOrder = 100, ZIndex = 32, Parent = eggColumn }, { corner(12), stroke(Ui.GOLD, 2) })
	label({ Size = UDim2.fromOffset(200, 26), Position = UDim2.fromOffset(12, 6), Text = string.format("Pet Index %d/%d", found, #kinds),
		TextColor3 = Ui.GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = card })
	label({ Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 34),
		Text = nextAt and string.format("New pets pay gold · %d found: +%d", nextAt.At, nextAt.Gold) or "Complete! You found every pet",
		TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = card })
	local grid = make("Frame", { Size = UDim2.new(1, -20, 0, rows * (cellSize + 6)), Position = UDim2.fromOffset(10, 66),
		BackgroundTransparency = 1, ZIndex = 33, Parent = card },
		{ make("UIGridLayout", { CellSize = UDim2.fromOffset(cellSize, cellSize), CellPadding = UDim2.fromOffset(6, 6),
			SortOrder = Enum.SortOrder.LayoutOrder }) })
	-- the Dust shop along the bottom: tap a pet above, then Buy
	local shop = make("Frame", { Size = UDim2.new(1, -20, 0, SHOP_H), Position = UDim2.new(0, 10, 1, -(SHOP_H + 6)),
		BackgroundColor3 = Ui.DARK, ZIndex = 33, Parent = card }, { corner(10) })
	local shopText = label(small({ Size = UDim2.new(1, -138, 0, Ui.isTouch and 50 or 28), Position = UDim2.new(0, 10, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
		TextWrapped = Ui.isTouch, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 34, Parent = shop }))
	local buy = button({ Size = UDim2.fromOffset(120, PET_TAP), Position = UDim2.new(1, -2, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
		Text = "Buy", BackgroundColor3 = Color3.fromRGB(120, 90, 170), ZIndex = 34, Parent = shop })
	local picks = {} -- [kind] = the rim shown round the picked tile
	local function showShop()
		for kind, rim in picks do
			rim.Visible = kind == shopKind
		end
		local price = shopKind and Config.PetDustPrice[shopKind]
		if not price then
			shopText.Text = "Dust " .. dust .. " · tap a pet to buy"
			shopText.TextColor3 = Ui.TEXT_DIM
			buy.Visible = false
			return
		end
		local locked = Config.PetDustFoundOnly and not index[shopKind]
		shopText.Text = string.format("%s · %d Dust", Config.Pets[shopKind].Name, price)
		shopText.TextColor3 = dust >= price and Ui.TEXT_DIM or Ui.BAD
		buy.Visible = not locked
		buy.AutoButtonColor = dust >= price
		buy.BackgroundColor3 = dust >= price and Color3.fromRGB(120, 90, 170) or Color3.fromRGB(70, 60, 80)
		buy.Text = dust >= price and "Buy" or ("Need " .. (price - dust))
	end
	buy.Activated:Connect(function()
		local kind = shopKind
		if not kind or dust < (Config.PetDustPrice[kind] or math.huge) then
			return
		end
		local ok, result = Remotes.BuyPetWithDust:InvokeServer(kind)
		if ok and type(result) == "table" then
			message.Text = (result.indexGold or 0) > 0
				and string.format("New pet in your Index: +%d gold, +%d gems", result.indexGold, result.indexGems or 0) or ""
			message.TextColor3 = Ui.GOLD
			showResult("Bought with Dust", result, Items.Rarities[Config.Pets[kind].Rarity].Name)
		else
			message.Text = (type(result) == "string" and result) or "Can't buy"
			message.TextColor3 = Ui.BAD
		end
	end)
	for n, kind in kinds do
		local cell = make("Frame", { BackgroundTransparency = 1, LayoutOrder = n, ZIndex = 33, Parent = grid })
		petTile(cell, kind, cellSize, 34)
		picks[kind] = make("Frame", { Size = UDim2.new(1, 6, 1, 6), Position = UDim2.fromOffset(-3, -3), BackgroundTransparency = 1,
			Visible = false, ZIndex = 39, Parent = cell }, { corner(12), stroke(Color3.fromRGB(200, 170, 255), 3) })
		-- the whole tile is the button (touch and controller): it picks the pet for the Dust shop
		local pick = make("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 40,
			Parent = cell })
		pick.Activated:Connect(function()
			shopKind = kind
			Ui.playSound("Click")
			showShop()
		end)
		if not index[kind] then
			-- not found yet: in the dark, with the reward it will pay
			local rarity = Config.Pets[kind].Rarity
			local shade = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(20, 16, 24),
				BackgroundTransparency = 0.18, ZIndex = 36, Parent = cell }, { corner(10) })
			label({ Size = UDim2.new(1, -4, 0, 30), Position = UDim2.fromOffset(2, 6), Text = "?", TextColor3 = rarityColor(kind),
				ZIndex = 37, Parent = shade })
			label({ Size = UDim2.new(1, -4, 0, 24), Position = UDim2.new(0, 2, 1, -25),
				Text = "+" .. shortNumber(Config.PetIndexGold[rarity] or 0), TextColor3 = Ui.GOLD, ZIndex = 37, Parent = shade })
		end
	end
	showShop()
end

-- how many pets of each kind and tier you have: [kind .. tier] = { kind, tier, count }
local function groups()
	local found = {}
	for _, pet in pets do
		if Config.Pets[pet.kind] then
			local _, tier = Config.PetTierOf(pet)
			local key = pet.kind .. tier
			found[key] = found[key] or { kind = pet.kind, tier = tier, count = 0 }
			found[key].count += 1
		end
	end
	return found
end

-- the Fuse card on top of your pets: Pet Dust, Fuse all, and every pet you have two or more of with how close it
-- is to five (always a visible next goal)
local function buildFuse()
	local need = Config.PetFuseCount
	local list2, sets = {}, 0
	for _, g in groups() do
		if Config.PetTiers[g.tier + 1] and g.count >= 2 then
			table.insert(list2, g)
			sets += math.floor(g.count / need)
		end
	end
	table.sort(list2, function(a, b)
		local ra, rb = a.count >= need, b.count >= need
		if ra ~= rb then
			return ra
		end
		if a.tier ~= b.tier then
			return a.tier > b.tier
		end
		if a.count ~= b.count then
			return a.count > b.count
		end
		return Config.Pets[a.kind].Rarity > Config.Pets[b.kind].Rarity
	end)
	local shown = math.min(#list2, 6)
	local card = make("Frame", { Size = UDim2.new(1, -12, 0, FUSE_TOP + 6 + shown * (FUSE_ROW + 6)), BackgroundColor3 = Ui.PANEL, LayoutOrder = -2,
		ZIndex = 32, Parent = list }, { corner(8), stroke(Config.PetTiers[1].Color, 2) })
	label({ Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(10, 8), Text = "Fuse " .. need .. " of a kind",
		TextColor3 = Config.PetTiers[1].Color, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = card })
	-- (phone check 2026-11-24: 20-unit Gotham lines were about 6 px tall on an iPhone 13; lines here are 26 and bold)
	label({ Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(10, 36), Font = Enum.Font.GothamBold, TextColor3 = Ui.TEXT_DIM,
		Text = "Always works · Dust " .. dust, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = card })
	local all = button({ Size = UDim2.fromOffset(130, PET_TAP), Position = UDim2.new(1, -8, 0, 8), AnchorPoint = Vector2.new(1, 0),
		Text = sets > 0 and ("Fuse all (" .. sets .. ")") or "Fuse all", AutoButtonColor = sets > 0,
		BackgroundColor3 = sets > 0 and Color3.fromRGB(170, 125, 30) or Color3.fromRGB(70, 60, 55), ZIndex = 33, Parent = card })
	all.Activated:Connect(function()
		if sets == 0 then
			return
		end
		local ok, result = Remotes.FuseAllPets:InvokeServer()
		if ok and type(result) == "table" and result[1] then
			message.Text = string.format("Fused %d new pet%s", #result, #result == 1 and "" or "s")
			message.TextColor3 = Ui.GOLD
			local best = result[1]
			showResult("Fused!", best, string.format("%s · x%d bonus", Items.Rarities[Config.Pets[best.kind].Rarity].Name,
				Config.PetTierOf(best).Bonus))
		else
			message.Text = (type(result) == "string" and result) or "Nothing to fuse"
			message.TextColor3 = Ui.BAD
		end
	end)
	if shown == 0 then
		label({ Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, FUSE_TOP), Font = Enum.Font.GothamBold, TextColor3 = Ui.TEXT_DIM,
			Text = "Get " .. need .. " of one pet to fuse a Golden", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = card })
		card.Size = UDim2.new(1, -12, 0, FUSE_TOP + 34)
		return
	end
	for n = 1, shown do
		local g = list2[n]
		local ready = g.count >= need
		local into = { kind = g.kind, tier = g.tier + 1 }
		local row = make("Frame", { Size = UDim2.new(1, -16, 0, FUSE_ROW), Position = UDim2.fromOffset(8, FUSE_TOP + (n - 1) * (FUSE_ROW + 6)),
			BackgroundColor3 = Ui.DARK, ZIndex = 33, Parent = card }, { corner(8) })
		petTile(row, g.kind, 50, 34, { Position = UDim2.fromOffset(4, 4) }, g.tier)
		local title = label({ Size = UDim2.new(1, -170, 0, 26), Position = UDim2.fromOffset(62, 3),
			Text = Config.PetNameOf(into) .. " x" .. Config.PetTiers[into.tier].Bonus,
			TextColor3 = into.tier == 2 and Color3.new(1, 1, 1) or Config.PetTiers[into.tier].Color,
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 34, Parent = row })
		if into.tier == 2 then
			rainbowGradient(title)
		end
		-- how close it is: a bar that fills to five
		local bar = make("Frame", { Size = UDim2.new(1, -170, 0, Ui.isTouch and 28 or 20), Position = UDim2.fromOffset(62, 32),
			BackgroundColor3 = Color3.fromRGB(25, 18, 14), ZIndex = 34, Parent = row }, { corner(7) })
		make("Frame", { Size = UDim2.fromScale(math.min(g.count / need, 1), 1), BackgroundColor3 = Config.PetTiers[into.tier].Color,
			ZIndex = 35, Parent = bar }, { corner(7) })
		label(small({ Size = UDim2.new(1, 0, 1, 2), Text = math.min(g.count, need) .. "/" .. need, TextColor3 = Color3.new(1, 1, 1),
			ZIndex = 36, Parent = bar }))
		local go = button({ Size = UDim2.fromOffset(96, PET_TAP), Position = UDim2.new(1, -6, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
			Text = ready and "Fuse" or (need - g.count) .. " more", AutoButtonColor = ready,
			BackgroundColor3 = ready and Color3.fromRGB(170, 125, 30) or Color3.fromRGB(70, 60, 55), ZIndex = 34, Parent = row })
		go.Activated:Connect(function()
			if not ready then
				return
			end
			local ok, result = Remotes.FusePet:InvokeServer(g.kind, g.tier)
			if ok and type(result) == "table" then
				message.Text = ""
				showResult("Fused!", result, string.format("Lv %d · x%d bonus · stronger move, faster fetch", result.level or 1,
					Config.PetTierOf(result).Bonus))
			else
				message.Text = (type(result) == "string" and result) or "Can't fuse"
				message.TextColor3 = Ui.BAD
			end
		end)
	end
end

function refresh()
	goldLabel.Text = (player:GetAttribute("Gold") or 0) .. " gold"
	buildIndex()
	list:FindFirstChildOfClass("UIListLayout").SortOrder = Enum.SortOrder.LayoutOrder
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	do
		-- the team line: how many walk with you, and when the next slot opens
		local nextLevel = Config.PetTeamLevels[slots + 1]
		local line = make("Frame", { Size = UDim2.new(1, -12, 0, 28), BackgroundTransparency = 1, LayoutOrder = -1, ZIndex = 32, Parent = list })
		label({ Size = UDim2.fromScale(1, 1), TextColor3 = Ui.TEXT_DIM, ZIndex = 33, Parent = line,
			Text = string.format("Team %d/%d", #team, slots) .. (nextLevel and (" · next slot at hero Lv " .. nextLevel) or "") })
	end
	buildFuse()
	if #pets == 0 then
		local empty = make("Frame", { Size = UDim2.new(1, -12, 0, 60), BackgroundTransparency = 1, ZIndex = 32, Parent = list })
		label({ Size = UDim2.new(1, 0, 0, 28), Text = "No pets yet. Hatch an egg with gold!",
			TextColor3 = Ui.TEXT_DIM, ZIndex = 33, Parent = empty })
		return
	end
	local sorted = table.clone(pets)
	table.sort(sorted, function(a, b)
		local ra, rb = Config.Pets[a.kind].Rarity, Config.Pets[b.kind].Rarity
		local ta, tb = table.find(team, a.id), table.find(team, b.id)
		if ta ~= tb then
			return (ta or 99) < (tb or 99) -- the team first, the lead on top
		end
		if (a.tier or 0) ~= (b.tier or 0) then
			return (a.tier or 0) > (b.tier or 0) -- then Rainbow, then Golden
		end
		if ra ~= rb then
			return ra > rb
		end
		return (a.level or 1) > (b.level or 1)
	end)
	for i, pet in sorted do
		local info = Config.Pets[pet.kind]
		local color = Items.Rarities[info.Rarity].Color
		-- (touch: the move's line and the "Fetches" line on two rows each, 24 more for each)
		local row = make("Frame", { Size = UDim2.new(1, -12, 0, 158 + ROW_DROP + (Ui.isTouch and 48 or 0)), BackgroundColor3 = Ui.PANEL, LayoutOrder = i, ZIndex = 32,
			Parent = list }, { corner(8), stroke(color, table.find(team, pet.id) and 3 or 1) })
		local place = table.find(team, pet.id) -- 1 = lead, 2 or 3 = helper, nil = not in the team
		local tierInfo, tier = Config.PetTierOf(pet)
		petTile(row, pet.kind, 60, 33, { Position = UDim2.fromOffset(6, 6) }, tier)
		-- (the Lead / Lead it / Equip button already says where it is in the team; "evolved" moved to the line below)
		local name = label({ Size = UDim2.fromOffset(Ui.isTouch and 150 or 170, 28), Position = UDim2.fromOffset(76, 6),
			Text = Config.PetNameOf(pet),
			TextColor3 = tier == 2 and Color3.new(1, 1, 1) or tierInfo.Color or color, TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 33, Parent = row })
		if tier == 2 then
			rainbowGradient(name)
		end
		-- (only the level beside the buttons: the bonus there was squeezed to 9 pt on a phone, it has its own line below)
		label({ Size = UDim2.fromOffset(Ui.isTouch and 150 or 170, 26), Position = UDim2.fromOffset(76, 38),
			Text = "Lv " .. (pet.level or 1) .. (pet.evolved and " · evolved" or ""),
			TextColor3 = Ui.TEXT_DIM,
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = row })
		label({ Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 70 + ROW_DROP), Text = bonusText(pet, place ~= nil and place > 1),
			TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = row })
		local move = Config.PetMoves[info.Stat]
		if move then
			-- what it does in a fight, under its bonus
			-- (touch: on two rows at 11 px; "Rally: Boosts a nearby defender's damage" on one was 9 px on the smallest
			-- phone, map 4 pass 2026-12-22)
			label(small({ Size = UDim2.new(1, -16, 0, Ui.isTouch and 50 or 26), Position = UDim2.fromOffset(8, 98 + ROW_DROP),
				Text = move.Name .. ": " .. move.Text, TextWrapped = Ui.isTouch,
				TextYAlignment = Ui.isTouch and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
				TextColor3 = place == 1 and Ui.GOLD or Ui.TEXT_DIM,
				TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = row }))
		end
		local carry = Config.PetCarryOf(pet.kind, pet.evolved, player:GetAttribute("PassAutoCollect") == true, tier)
		if carry then
			-- what it fetches from the ground (Config.PetCarry)
			local best = carry.MaxItemRarity >= #Items.Rarities and "all gear" or ("gear up to " .. Items.Rarities[carry.MaxItemRarity].Name)
			-- (touch: on two lines at 11 px; on one it was squeezed to 9 px on the smallest phone)
			label(small({ Size = UDim2.new(1, -16, 0, Ui.isTouch and 50 or 26), Position = UDim2.fromOffset(8, 126 + ROW_DROP + (Ui.isTouch and 24 or 0)),
				Text = string.format("Fetches %s, %d a trip%s", best, carry.Carry, carry.Pass and ", 2x" or ""), TextWrapped = Ui.isTouch,
				TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = row }))
		end
		local equip = button({ Size = UDim2.fromOffset(Ui.isTouch and 78 or 70, PET_TAP),
			Position = UDim2.new(1, Ui.isTouch and -176 or -164, 0, Ui.isTouch and 42 or 36), AnchorPoint = Vector2.new(0, 0.5),
			Text = place == 1 and "Lead" or place and "Lead it" or "Equip",
			BackgroundColor3 = place == 1 and Color3.fromRGB(60, 60, 70) or place and Color3.fromRGB(150, 110, 40)
				or Color3.fromRGB(60, 130, 60), ZIndex = 33, Parent = row })
		equip.Activated:Connect(function()
			if place ~= 1 then
				-- not in the team: it joins. A helper: it becomes the lead
				Remotes.EquipPet:InvokeServer(pet.id, place and "Lead" or nil)
			end
		end)
		local maxed = (pet.level or 1) >= Config.PetMaxLevel and not pet.evolved
		local petDust = Config.PetDustOf(pet)
		-- a pet worth keeping asks once more before it is recycled (the button says "Sure?" for 3 seconds)
		local precious = info.Rarity >= 4 or tier > 0 or pet.evolved or (pet.level or 1) >= 5
		local other = button({ Size = UDim2.fromOffset(84, PET_TAP), Position = UDim2.new(1, -8, 0, Ui.isTouch and 42 or 36), AnchorPoint = Vector2.new(1, 0.5),
			Text = maxed and "Evolve" or place and "Rest" or ("+" .. petDust .. " Dust"), ZIndex = 33,
			BackgroundColor3 = maxed and Color3.fromRGB(150, 110, 40) or place and Color3.fromRGB(60, 60, 70)
				or Color3.fromRGB(110, 60, 60), Parent = row })
		other.Activated:Connect(function()
			local ok, result
			if place and not maxed then
				-- a team pet takes a rest (leaves the team)
				Remotes.EquipPet:InvokeServer(pet.id, "Off")
				return
			end
			if maxed then
				ok, result = Remotes.EvolvePet:InvokeServer(pet.id)
				message.Text = ok and (info.Name .. " evolved!") or (result or "Can't evolve")
			else
				if precious and other.Text ~= "Sure?" then
					other.Text = "Sure?"
					task.delay(3, function()
						if other.Parent and other.Text == "Sure?" then
							other.Text = "+" .. petDust .. " Dust"
						end
					end)
					return
				end
				ok, result = Remotes.ReleasePet:InvokeServer(pet.id)
				message.Text = ok and ("Recycled " .. Config.PetNameOf(pet) .. " into " .. tostring(result) .. " Pet Dust")
					or (result or "Can't recycle")
			end
			message.TextColor3 = ok and Ui.GOLD or Ui.BAD
		end)
	end
end

Remotes.Pets.OnClientEvent:Connect(function(list2, equipped, team2, index2, slots2, dust2)
	take(list2, equipped, team2, index2, slots2, dust2)
	if panel.Visible then
		refresh()
	end
end)
player:GetAttributeChangedSignal("Gold"):Connect(function()
	if panel.Visible then
		goldLabel.Text = (player:GetAttribute("Gold") or 0) .. " gold"
	end
end)

local function toggle()
	panel.Visible = not panel.Visible
	if panel.Visible then
		buildEggs() -- (before asking the server, so the screen is never empty while it answers)
		take(Remotes.GetPets:InvokeServer())
		message.Text = "5 of a kind fuse into Golden"
		message.TextColor3 = Ui.TEXT_DIM
		Ui.pop(panel, 0.85)
		refresh()
		-- (refresh rebuilds the pet list: a controller highlight that sat on an old button comes back into the screen)
		if panel.Visible then
			Ui.Gamepad.Focus()
		end
	else
		reveal.Visible = false
	end
end
petButton.Activated:Connect(toggle)
petButton.Press.Event:Connect(toggle)
closeButton.Activated:Connect(function()
	panel.Visible = false
	reveal.Visible = false
end)
Remotes.OpenPanel.OnClientEvent:Connect(function(name)
	if Ui.anyPanelOpen() then
		return -- (a station never opens over another screen)
	end
	if name == "Pets" and not panel.Visible then
		toggle()
	end
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.P then
		toggle()
	elseif input.KeyCode == Enum.KeyCode.Q then
		panel.Visible = false
		reveal.Visible = false
	end
end)

-- controllers: the highlight jumps into the panel when it opens, B closes it (the hatch reveal first)
-- on touch, Roblox's thumbstick and jump button hide while the Pets screen is open (its buttons reach the corners)
Ui.hideTouchControlsWhileOpen(panel)
Ui.Gamepad.Panel(panel, { closeButton = closeButton, close = function()
	panel.Visible = false
	reveal.Visible = false
end })
Ui.Gamepad.Panel(reveal, { default = revealOk })
