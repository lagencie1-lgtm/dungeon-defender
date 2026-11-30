-- The Looks screen (skins doc, rollout step 2), on the side menu's 8th button:
--   Wardrobe  wear any gear look you own over the stat gear you have on: the matching sets, the shop's weapons,
--             and every helmet, armor and weapon glow you ever picked up in a drop (looks only, stats stay)
--   Codex     every look in the game, where it is earned, and which ones you have. A gear row opens the
--             wardrobe on that look.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Codex = require(ReplicatedStorage.Shared.Codex)
local GearLooks = require(ReplicatedStorage.Shared.GearLooks)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local ShopLooks = require(script.Parent.ShopLooks)
local make, corner, stroke, label, button = Ui.make, Ui.corner, Ui.stroke, Ui.label, Ui.button

local player = Players.LocalPlayer
local isTouch = Ui.isTouch
-- the same sizes as the shop (Hud.client.luau): 64 x 0.58 = 37 px on the smallest phone
local TAP = isTouch and 64 or 44
local ROW_H = isTouch and 76 or 64
local SUB_TOP = 8 + TAP + 8 -- the row of slot / group buttons
local CONTENT_TOP = SUB_TOP + TAP + 8
local SELECTED = Color3.fromRGB(90, 70, 150)
local HAVE = Color3.fromRGB(130, 235, 150)

local gui = make("ScreenGui", { Name = "LooksHud", ResetOnSpawn = false, DisplayOrder = 3,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui })
Ui.fitRoot(gui, root, 930, 480)

local looksButton, newDot = require(script.Parent.Menu).Add("Looks", "Looks", 8)

local panel = make("Frame", { Name = "Looks", Size = UDim2.new(1, -28, 1, -32), Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.DARK, Visible = false, ZIndex = 20, Parent = root },
	{ corner(18), stroke(Ui.GOLD, 3), make("UISizeConstraint", { MaxSize = Vector2.new(780, 480) }) })
label({ Size = UDim2.fromOffset(100, 36), Position = UDim2.fromOffset(16, 8 + (TAP - 36) / 2), Text = "Looks",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21, Parent = panel })
local closeButton = button({ Size = UDim2.fromOffset(TAP, TAP), Position = UDim2.new(1, -12, 0, 8), AnchorPoint = Vector2.new(1, 0),
	Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 21, Parent = panel })
local message = label({ Size = UDim2.new(1, -560 - TAP, 0, 22), Position = UDim2.new(1, -24 - TAP, 0, 8 + (TAP - 22) / 2),
	AnchorPoint = Vector2.new(1, 0), Text = "", Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM,
	TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 21, Parent = panel })
local messageToken = 0
local function notify(text, color)
	messageToken += 1
	local my = messageToken
	message.Text = text
	message.TextColor3 = color or Ui.TEXT_DIM
	task.delay(3, function()
		if my == messageToken then
			message.Text = ""
		end
	end)
end

local wardrobeTab = button({ Name = "Wardrobe", Size = UDim2.fromOffset(190, TAP), Position = UDim2.fromOffset(128, 8),
	Text = "Wardrobe", ZIndex = 21, Parent = panel })
local codexTab = button({ Name = "Codex", Size = UDim2.fromOffset(220, TAP), Position = UDim2.fromOffset(326, 8),
	Text = "Codex", ZIndex = 21, Parent = panel })
for _, tab in { wardrobeTab, codexTab } do
	make("BindableEvent", { Name = "Press", Parent = tab }) -- (the test build presses tabs through this)
end

local function subRow(name)
	return make("Frame", { Name = name, Size = UDim2.new(1, -32, 0, TAP), Position = UDim2.fromOffset(16, SUB_TOP),
		BackgroundTransparency = 1, Visible = false, ZIndex = 21, Parent = panel },
		{ make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder }) })
end
local function scrollList(name)
	return make("ScrollingFrame", { Name = name, Size = UDim2.new(1, -32, 1, -CONTENT_TOP - 12),
		Position = UDim2.fromOffset(16, CONTENT_TOP), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Visible = false, ZIndex = 21, Parent = panel },
		{ make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
end

local function decode(name)
	local ok, data = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute(name) or "{}")
	return ok and type(data) == "table" and data or {}
end

-------------------------------------------------------------------------------
-- wardrobe: the shop's look list and 3D preview (ShopLooks), one gear slot at a time
-------------------------------------------------------------------------------
local slotRow = subRow("WardrobeSlots")
local wardrobeList = scrollList("WardrobeList")
local wardrobe = ShopLooks.new(panel, wardrobeList, notify, SUB_TOP, TAP)
local slotButtons = {}
local wardrobeSlot = GearLooks.Slots[1].Id

-------------------------------------------------------------------------------
-- codex: every look, where it is earned, and whether you have it
-------------------------------------------------------------------------------
local groupRow = subRow("CodexGroups")
local codexList = scrollList("CodexList")
codexList.Selectable = true -- (a controller scrolls it with the stick while it has the highlight)
local groupButtons = {}
local codexGroup = Codex.Groups[1].Id
local season = nil -- the season state (level, pass) for "Lv 7/20" on season skins

local mode = "Wardrobe"
local showMode -- defined below

-- A row is a plain panel (no button in the bottom-left corner, where a phone's thumbstick rests). Owned gear looks
-- get a Wear button on the right that opens the wardrobe on them; the rest show a status there.
local function codexRow(entry, order)
	local row = make("Frame", { Name = entry.Id or entry.Name, Size = UDim2.new(1, -10, 0, ROW_H),
		BackgroundColor3 = Ui.PANEL, LayoutOrder = order, ZIndex = 22, Parent = codexList }, { corner(10) })
	local got = entry.Have >= entry.Total
	local wearable = entry.Pick ~= nil and entry.Have > 0
	make("Frame", { Size = UDim2.fromOffset(10, ROW_H - 20), Position = UDim2.fromOffset(10, 10),
		BackgroundColor3 = entry.Color or Ui.TEXT_DIM, ZIndex = 23, Parent = row }, { corner(4) })
	local statusWidth = 110
	local right = statusWidth + 20 + (entry.Chips and 6 * 28 or 0)
	label({ Size = UDim2.new(1, -40 - right, 0, 28), Position = UDim2.fromOffset(30, ROW_H / 2 - 30),
		Text = entry.For and (entry.Name .. "  ·  " .. entry.For) or entry.Name, TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = (got or entry.Have > 0) and Color3.new(1, 1, 1) or Ui.TEXT_DIM, ZIndex = 23, Parent = row })
	-- (one size for every row, cut with "..." rather than shrunk: scaled, a long line went unreadably small on a phone)
	label({ Size = UDim2.new(1, -40 - right, 0, 22), Position = UDim2.fromOffset(30, ROW_H / 2 + 2), Text = entry.Source or "",
		Font = Enum.Font.Gotham, TextScaled = false, TextSize = 20, TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23, Parent = row })
	if entry.Chips then
		-- one chip per rarity: filled when found, an empty frame in that rarity's colour when not
		for i, chip in entry.Chips do
			make("Frame", { Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -right + 6 + (i - 1) * 28, 0.5, -11),
				BackgroundColor3 = chip.Color, BackgroundTransparency = chip.Have and 0 or 0.85, ZIndex = 23, Parent = row },
				{ corner(5), stroke(chip.Color, 2) })
		end
	end
	if wearable then
		local wear = button({ Name = "Wear", Size = UDim2.fromOffset(statusWidth, math.min(TAP, ROW_H - 12)),
			Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Text = "Wear",
			BackgroundColor3 = Color3.fromRGB(59, 113, 71), ZIndex = 23, Parent = row })
		wear.Activated:Connect(function()
			showMode("Wardrobe", entry.Kind, entry.Pick)
		end)
		return
	end
	local status, color = "Not yet", Ui.TEXT_DIM
	if got then
		status, color = entry.Total > 1 and "All " .. entry.Total or "Yours", HAVE
	elseif entry.Have > 0 then
		status, color = entry.Have .. "/" .. entry.Total, HAVE
	elseif entry.Season and season then
		-- the season level you are at, against the level that gives it (the pass track needs the Season Pass)
		status = "Lv " .. math.min(season.Level or 0, entry.Season.Level) .. "/" .. entry.Season.Level
	elseif entry.Chips then
		status = "0/" .. entry.Total
	end
	label({ Size = UDim2.fromOffset(statusWidth, 26), Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
		Text = status, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 23, Parent = row })
end

local function refreshCount()
	local have, total = Codex.Count(decode("Owned"), decode("OwnedSkins"))
	codexTab.Text = "Codex " .. have .. "/" .. total
end

local function refreshCodex()
	for _, child in codexList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for id, b in groupButtons do
		b.BackgroundColor3 = id == codexGroup and SELECTED or Ui.PANEL
	end
	for i, entry in Codex.Entries(codexGroup, decode("Owned"), decode("OwnedSkins")) do
		codexRow(entry, i)
	end
end

-------------------------------------------------------------------------------
-- switching between the two
-------------------------------------------------------------------------------
function showMode(nextMode, slotId, pick)
	mode = nextMode
	wardrobeTab.BackgroundColor3 = mode == "Wardrobe" and SELECTED or Ui.PANEL
	codexTab.BackgroundColor3 = mode == "Codex" and SELECTED or Ui.PANEL
	slotRow.Visible = mode == "Wardrobe"
	wardrobeList.Visible = mode == "Wardrobe"
	groupRow.Visible = mode == "Codex"
	codexList.Visible = mode == "Codex"
	refreshCount()
	if mode == "Wardrobe" then
		wardrobeSlot = slotId or wardrobeSlot
		for id, b in slotButtons do
			b.BackgroundColor3 = id == wardrobeSlot and SELECTED or Ui.PANEL
		end
		wardrobe.Show(wardrobeSlot, pick)
	else
		wardrobe.Hide()
		codexList.CanvasPosition = Vector2.zero
		refreshCodex()
	end
end

for i, slot in GearLooks.Slots do
	local b = button({ Name = slot.Id, Size = UDim2.new(1 / #GearLooks.Slots, -7, 1, 0), Text = slot.Name, LayoutOrder = i,
		ZIndex = 22, Parent = slotRow })
	Ui.evenText(b)
	b.Activated:Connect(function()
		wardrobeList.CanvasPosition = Vector2.zero
		showMode("Wardrobe", slot.Id)
	end)
	slotButtons[slot.Id] = b
end
for i, group in Codex.Groups do
	local b = button({ Name = group.Id, Size = UDim2.new(1 / #Codex.Groups, -7, 1, 0), Text = group.Name, LayoutOrder = i,
		ZIndex = 22, Parent = groupRow })
	Ui.evenText(b)
	b.Activated:Connect(function()
		codexGroup = group.Id
		codexList.CanvasPosition = Vector2.zero
		refreshCodex()
	end)
	groupButtons[group.Id] = b
end
local function toWardrobe()
	showMode("Wardrobe")
end
local function toCodex()
	showMode("Codex")
end
wardrobeTab.Activated:Connect(toWardrobe)
wardrobeTab.Press.Event:Connect(toWardrobe)
codexTab.Activated:Connect(toCodex)
codexTab.Press.Event:Connect(toCodex)

-------------------------------------------------------------------------------
-- opening, closing, and the red dot when a drop added a new look
-------------------------------------------------------------------------------
local function foundIds()
	local ids = {}
	for kind, looks in decode("Owned") do
		if type(looks) == "table" then
			for id in looks do
				if type(id) == "string" and id:sub(1, 6) == "Found:" then
					ids[kind .. "/" .. id] = true
				end
			end
		end
	end
	return ids
end
local knownFound = nil -- (the first read is the save: nothing in it is new)

-- on touch, Roblox's thumbstick and jump button hide while this full-screen panel is open: its rows reach into
-- both bottom corners, and a tap there must pick a look, not walk or jump the hero (device pass "Thumbs")
local GuiService = game:GetService("GuiService")
panel:GetPropertyChangedSignal("Visible"):Connect(function()
	if isTouch then
		GuiService.TouchControlsEnabled = not panel.Visible
	end
end)

local function open(nextMode)
	panel.Visible = true
	newDot.Visible = false
	knownFound = foundIds()
	task.spawn(function()
		local ok, state = pcall(Remotes.GetSeason.InvokeServer, Remotes.GetSeason)
		if ok and type(state) == "table" then
			season = state
			if panel.Visible and mode == "Codex" then
				refreshCodex()
			end
		end
	end)
	showMode(nextMode or mode)
	Ui.pop(panel, 0.85)
end
local function toggle()
	if panel.Visible then
		panel.Visible = false
	else
		open()
	end
end
looksButton.Activated:Connect(toggle)
looksButton.Press.Event:Connect(toggle)
closeButton.Activated:Connect(function()
	panel.Visible = false
end)
panel:GetPropertyChangedSignal("Visible"):Connect(function()
	if not panel.Visible then
		wardrobe.Hide()
	end
end)
Remotes.OpenPanel.OnClientEvent:Connect(function(name)
	if name == "Looks" and not panel.Visible then
		open()
	elseif name == "Codex" then
		open("Codex")
	end
end)
Remotes.Season.OnClientEvent:Connect(function(state)
	season = state
end)

local function ownedChanged()
	local now = foundIds()
	if knownFound == nil then
		knownFound = now
	else
		for id in now do
			if not knownFound[id] then
				newDot.Visible = not panel.Visible
				break
			end
		end
		knownFound = now
	end
	if panel.Visible then
		refreshCount()
		if mode == "Codex" then
			refreshCodex()
		end
	end
end
player:GetAttributeChangedSignal("Owned"):Connect(ownedChanged)
player:GetAttributeChangedSignal("OwnedSkins"):Connect(ownedChanged)
if player:GetAttribute("Owned") then
	ownedChanged()
end

-- controllers: the highlight jumps into the panel when it opens, B closes it
Ui.Gamepad.Panel(panel, { closeButton = closeButton, default = wardrobeTab })
