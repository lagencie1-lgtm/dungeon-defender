-- The Collection Book screen (shared/Collection.luau): every creature, defender unit and named Legendary, numbered,
-- with its four forms. Found ones show their picture; the rest a dark shape and "???" (you know something is there).
-- The top line is always the next goal: how many stamps to the next reward, or the Claim button when one is ready.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(ReplicatedStorage.Shared.Art)
local Collection = require(ReplicatedStorage.Shared.Collection)
local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Loot = require(ReplicatedStorage.Shared.Loot)
local Units = require(ReplicatedStorage.Shared.Units)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local make, corner, stroke, label, button = Ui.make, Ui.corner, Ui.stroke, Ui.label, Ui.button

local player = Players.LocalPlayer
local isTouch = Ui.isTouch
local TAP = isTouch and 64 or 44
-- (24 / 18 taller than before: the name has two lines, "Keen Ranger" and 5 to 10 more names were cut to "Keen…" on
-- every device, full check 2026-12-21)
local CARD_W, CARD_H = isTouch and 128 or 104, isTouch and 174 or 142
local UNKNOWN = Color3.fromRGB(70, 60, 55)
local TEXT = isTouch and 22 or 16 -- small text on a page

local gui = make("ScreenGui", { Name = "BookHud", ResetOnSpawn = false, DisplayOrder = 3,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui })
Ui.fitRoot(gui, root, 930, 480)

local bookButton, readyDot = require(script.Parent.Menu).Add("Book", "Book", 10)

local panel = make("Frame", { Name = "Book", Size = UDim2.new(1, -28, 1, -32), Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.DARK, Visible = false, ZIndex = 20, Parent = root },
	{ corner(18), stroke(Ui.GOLD, 3), make("UISizeConstraint", { MaxSize = Vector2.new(820, 480) }) })
label({ Size = UDim2.fromOffset(260, 36), Position = UDim2.fromOffset(16, 8 + (TAP - 36) / 2), Text = "Collection Book",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21, Parent = panel })
local closeButton = button({ Size = UDim2.fromOffset(TAP, TAP), Position = UDim2.new(1, -12, 0, 8), AnchorPoint = Vector2.new(1, 0),
	Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 21, Parent = panel })
-- the next goal (always visible): stamps, and the next reward or the Claim button
local goal = label({ Name = "Goal", Size = UDim2.new(1, -290 - TAP - 24, 0, 26), Position = UDim2.fromOffset(290, 8 + (TAP - 26) / 2),
	Text = "", TextScaled = false, TextSize = isTouch and 22 or 20, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 21, Parent = panel })
local claimButton = button({ Name = "Claim", Size = UDim2.fromOffset(200, TAP), Position = UDim2.new(1, -24 - TAP, 0, 8),
	AnchorPoint = Vector2.new(1, 0), Text = "Claim reward", BackgroundColor3 = Color3.fromRGB(59, 113, 71), Visible = false,
	ZIndex = 21, Parent = panel })
Ui.evenText(claimButton, 22)

local SUB_TOP = 8 + TAP + 8
local sectionRow = make("Frame", { Size = UDim2.new(1, -32, 0, TAP), Position = UDim2.fromOffset(16, SUB_TOP),
	BackgroundTransparency = 1, ZIndex = 21, Parent = panel },
	{ make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder }) })
-- the detail line: what you tapped, its forms, and where it comes from
local detail = label({ Name = "Detail", Size = UDim2.new(1, -32, 0, 24), Position = UDim2.fromOffset(16, SUB_TOP + TAP + 6),
	Text = "Tap a page to see where it comes from", Font = Enum.Font.Gotham, TextScaled = false, TextSize = isTouch and 22 or 19,
	TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21,
	Parent = panel })
local CONTENT_TOP = SUB_TOP + TAP + 36
local pages = make("ScrollingFrame", { Name = "Pages", Size = UDim2.new(1, -32, 1, -CONTENT_TOP - 12),
	Position = UDim2.fromOffset(16, CONTENT_TOP), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Selectable = true, ZIndex = 21, Parent = panel },
	{ make("UIGridLayout", { CellSize = UDim2.fromOffset(CARD_W, CARD_H), CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder }), make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) }) })

local section = Collection.Sections[1].Id
local sectionButtons = {}

local function book()
	local ok, data = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("Book") or "{}")
	return ok and type(data) == "table" and data or {}
end
local function claimed()
	local ok, data = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("BookClaimed") or "{}")
	return ok and type(data) == "table" and data or {}
end

-- where an entry comes from, in words a child can follow
local function source(entry)
	if entry.Section == "Creatures" then
		local eggs = {}
		for _, egg in Config.Eggs do
			local total, mine = 0, 0
			for _, c in egg.Chances do
				total += c[2]
				if c[1] == entry.Kind then
					mine = c[2]
				end
			end
			if mine > 0 then
				local p = mine / total * 100
				table.insert(eggs, egg.Name .. " " .. (p >= 1 and string.format("%.0f%%", p) or string.format("%.2f%%", p)))
			end
		end
		return (#eggs > 0 and table.concat(eggs, ", ") or "Pet Dust") .. ". Golden: fuse 5. Rainbow: fuse 5 Goldens."
			.. string.format(" Starlit: 1 in %d hatches", math.floor(1 / Config.StarlitChance + 0.5))
	elseif entry.Section == "Defenders" then
		return "Summons, or a trade"
	elseif entry.Section == "Legends" then
		return entry.Text or "A named Legendary from a map's hard runs"
	end
	return ""
end

local function page(entry, forms, order)
	local found = forms ~= nil and forms ~= ""
	local color = found and entry.Color or UNKNOWN
	local b = make("TextButton", { Name = entry.Key, Size = UDim2.fromOffset(CARD_W, CARD_H), Text = "",
		BackgroundColor3 = color:Lerp(Ui.DARK, 0.75), AutoButtonColor = true, LayoutOrder = order, ZIndex = 22, Parent = pages },
		{ corner(10), stroke(color, 2) })
	-- (phone text: 22 x 0.55 on the smallest phone = 12 px, the readable minimum; 2026-12-10 device check found 8-10 px)
	label({ Size = UDim2.fromOffset(70, TEXT + 2), Position = UDim2.fromOffset(6, 4), Text = Collection.NumberText(entry),
		TextScaled = false, TextSize = TEXT, TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 24,
		Parent = b })
	-- Every page has a picture (full check 2026-12-21: defenders you own were empty coloured boxes and the Legends
	-- page was all blank): a creature's own painting, a defender's tower painting (the one on its summon card), a
	-- Legendary's item painting.
	local picture
	if entry.Section == "Creatures" then
		picture = Art.Image("pet_" .. string.lower(entry.Kind))
	elseif entry.Section == "Defenders" then
		local unit = Units.ById[entry.Kind]
		picture = unit and Config.TowerIcons[unit.Base] and Art.Image(Config.TowerIcons[unit.Base])
	elseif entry.Section == "Legends" then
		local named = Loot.Named[entry.Kind]
		picture = named and named.Base and Art.Image("item_" .. string.lower((string.gsub(named.Base, "%s", ""))))
	end
	if picture then
		-- a lighter plate behind it: a page not found yet shows the same picture as a dark shape, and on the dark card
		-- that shape could not be made out
		local plate = make("Frame", { Size = UDim2.new(1, -16, 1, -TEXT * 3 - 34), Position = UDim2.fromOffset(8, TEXT + 6),
			BackgroundColor3 = found and color:Lerp(Ui.DARK, 0.45) or Color3.fromRGB(104, 90, 78), ZIndex = 23, Parent = b },
			{ corner(8) })
		make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, -6, 1, -6), Position = UDim2.fromOffset(3, 3),
			Image = picture, ScaleType = Enum.ScaleType.Fit, ImageColor3 = found and Color3.new(1, 1, 1) or Color3.new(0, 0, 0),
			ImageTransparency = found and 0 or 0.2, ZIndex = 24, Parent = plate })
	end
	label({ Size = UDim2.new(1, -8, 0, TEXT * 2 + 4), Position = UDim2.new(0, 4, 1, -TEXT * 2 - 24), Text = found and entry.Name or "???",
		TextScaled = false, TextSize = TEXT, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = Color3.new(1, 1, 1),
		ZIndex = 24, Parent = b })
	-- one pip per form: filled when found
	local n = #entry.Forms
	for i, formId in entry.Forms do
		local _, form = Collection.FormName(formId)
		local pipColor = (form and form.Color) or entry.Color
		local have = forms and string.find(forms, formId, 1, true) ~= nil
		make("Frame", { Size = UDim2.fromOffset(14, 14), Position = UDim2.new(0.5, (i - (n + 1) / 2) * 20 - 7, 1, -16),
			BackgroundColor3 = pipColor, BackgroundTransparency = have and 0 or 0.85, ZIndex = 24, Parent = b },
			{ corner(7), stroke(pipColor, 1.5) })
	end
	b.Activated:Connect(function()
		local have = {}
		for _, formId in entry.Forms do
			if forms and string.find(forms, formId, 1, true) then
				table.insert(have, (Collection.FormName(formId)))
			end
		end
		local rarity = Items.Rarities[math.clamp(entry.Rarity, 1, #Items.Rarities)].Name
		detail.Text = string.format("%s %s  ·  %s  ·  %s  ·  %s", Collection.NumberText(entry), found and entry.Name or "???",
			rarity, #have > 0 and ("Have: " .. table.concat(have, ", ")) or "Not found yet", source(entry))
		detail.TextColor3 = found and Color3.new(1, 1, 1) or Ui.TEXT_DIM
	end)
end

local function refreshGoal()
	local have = player:GetAttribute("BookStamps") or 0
	local total = player:GetAttribute("BookTotal") or 0
	local nextOne = Collection.NextMilestone(claimed())
	local ready = nextOne ~= nil and have >= nextOne.At
	claimButton.Visible = ready
	readyDot.Visible = ready
	-- (the Claim button sits where the end of the line would be)
	goal.Size = UDim2.new(1, -290 - TAP - 24 - (ready and 212 or 0), 0, 26)
	if not nextOne then
		goal.Text = string.format("%d/%d stamps, all rewards claimed", have, total)
	elseif ready then
		goal.Text = string.format("%d/%d stamps", have, total)
	else
		-- (short: it has to fit a small phone; the detail line below says more when you tap a page)
		goal.Text = string.format("%d/%d stamps, next reward at %d", have, total, nextOne.At)
	end
end

local function refresh()
	refreshGoal()
	for _, child in pages:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local data = book()
	for i, entry in Collection.BySection[section] or {} do
		page(entry, data[entry.Key], i)
	end
	if #(Collection.BySection[section] or {}) == 0 then
		label({ Size = UDim2.fromOffset(500, 40), Text = "Coming soon", TextColor3 = Ui.TEXT_DIM, ZIndex = 22, Parent = pages })
	end
end

for i, s in Collection.Sections do
	local b = button({ Name = s.Id, Size = UDim2.fromOffset(180, TAP), Text = s.Name, LayoutOrder = i, ZIndex = 21,
		Parent = sectionRow })
	Ui.evenText(b, 22)
	make("BindableEvent", { Name = "Press", Parent = b }) -- (the test build presses tabs through this)
	sectionButtons[s.Id] = b
	local function pick()
		section = s.Id
		for id, other in sectionButtons do
			other.BackgroundColor3 = id == section and Color3.fromRGB(90, 70, 150) or Ui.PANEL
		end
		refresh()
	end
	b.Activated:Connect(pick)
	b.Press.Event:Connect(pick)
end
sectionButtons[section].BackgroundColor3 = Color3.fromRGB(90, 70, 150)

claimButton.Activated:Connect(function()
	local ok, gold, gems = Remotes.ClaimBook:InvokeServer()
	if ok then
		-- (the gems fly to the wallet by themselves: Menu watches the Gems attribute)
		detail.Text = string.format("Book reward: +%d gold%s", gold or 0, (gems or 0) > 0 and (", +" .. gems .. " gems") or "")
		detail.TextColor3 = Ui.GOLD
	else
		detail.Text = tostring(gold)
		detail.TextColor3 = Ui.BAD
	end
	refreshGoal()
end)

for _, name in { "Book", "BookClaimed", "BookStamps" } do
	player:GetAttributeChangedSignal(name):Connect(function()
		if panel.Visible then
			refresh()
		else
			refreshGoal()
		end
	end)
end
refreshGoal()

local function toggle()
	panel.Visible = not panel.Visible
	if panel.Visible then
		Ui.pop(panel, 0.85)
		refresh()
	end
end
bookButton.Activated:Connect(toggle)
bookButton.Press.Event:Connect(toggle)
closeButton.Activated:Connect(function()
	panel.Visible = false
end)
Remotes.OpenPanel.OnClientEvent:Connect(function(name)
	if Ui.anyPanelOpen() then
		return -- (a station never opens over another screen)
	end
	if name == "Book" and not panel.Visible then
		toggle()
	end
end)

Ui.hideTouchControlsWhileOpen(panel)
Ui.Gamepad.Panel(panel, { closeButton = closeButton })
