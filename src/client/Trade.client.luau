-- The trade window (Lemp 2026-12-10: "make everything tradeable"). Rules and safety: shared/Trade.luau and
-- server/TradeService.luau. This screen only asks; the server decides and moves things.
--
--   Trade button (side menu)  the players here, each with an Ask button, and your last trades
--   Request card              "<name> wants to trade" at the top of the screen, Trade / No, gone after 20 s
--   Trade window              left: your things (tap to put one in). right: what you give and what they give,
--                             a fairness bar, and Ready. Any change takes both Ready presses back.
--   Last look                 both Ready: exactly what leaves and what arrives, in words. Confirm unlocks after 3 s.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Art = require(ReplicatedStorage.Shared.Art)
local Items = require(ReplicatedStorage.Shared.Items)
local Trade = require(ReplicatedStorage.Shared.Trade)
local Config = require(ReplicatedStorage.Shared.Config)
local Units = ReplicatedStorage.Shared:FindFirstChild("Units") and require(ReplicatedStorage.Shared.Units) or nil
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local make, corner, stroke, label, button = Ui.make, Ui.corner, Ui.stroke, Ui.label, Ui.button

local player = Players.LocalPlayer
local isTouch = Ui.isTouch
local TAP = isTouch and 68 or 44 -- (x0.58 on the smallest phone = 39 px; in the Plaza 44 px, its stall screen counts as always on screen, device pass 2026-12-12)
local CARD = isTouch and 96 or 76
-- a card is wider than it is high (Lemp 2026-12-23): a ten-letter word ("Skybreaker", "Dragonmaw") was 9 to 10 px on the
-- two smallest phones and 11 on a 720p TV. 113 is the widest that keeps 3 columns of yours and 2 in each offer in the
-- 900 wide window; a long phone has room for a wider window and cards (setWidths below, again whenever the screen changes)
local CARD_W = isTouch and 113 or 92
local TEXT = isTouch and 22 or 16 -- small text (22 x 0.55 on the smallest phone = 12 px, the readable minimum)
local NAME_H = isTouch and 42 or 32 -- a card's name under its picture: two lines
local GOOD = Color3.fromRGB(110, 210, 120)
local STARLIT = Color3.fromRGB(170, 200, 255)
local SLOT_EMPTY = Color3.fromRGB(44, 32, 24)

local gui = make("ScreenGui", { Name = "TradeHud", ResetOnSpawn = false, DisplayOrder = 4,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui })
Ui.fitRoot(gui, root, 930, 480)

local tradeButton = require(script.Parent.Menu).Add("Trade", "Trade", 9)

local function panelFrame(name, maxSize)
	return make("Frame", { Name = name, Size = UDim2.new(1, -28, 1, -32), Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.DARK, Visible = false, ZIndex = 20, Parent = root },
		{ corner(18), stroke(Ui.GOLD, 3), make("UISizeConstraint", { MaxSize = maxSize }) })
end

local function messageLine(parent, size, position, anchor)
	local line = label({ Size = size, Position = position, AnchorPoint = anchor or Vector2.zero, Text = "",
		Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 23,
		Parent = parent })
	local token = 0
	return function(text, color)
		token += 1
		local my = token
		line.Text = text or ""
		line.TextColor3 = color or Ui.TEXT_DIM
		task.delay(3.5, function()
			if my == token then
				line.Text = ""
			end
		end)
	end
end

-- "Uncommon Helmet" -> "Helmet": the card's colour already says the rarity, and the long word didn't fit a card
-- (device pass 2026-12-12, every device)
local function withoutRarity(text)
	return (text:gsub("^(%a+) ", function(word)
		for _, r in Items.Rarities do
			if r.Name == word then
				return ""
			end
		end
		return word .. " "
	end, 1))
end

-- a thing as a card: its picture (pets) or its name on its rarity colour, a short line under it
local function card(parent, entry, order, onTap)
	local rarity = Items.Rarities[math.clamp(entry.Rarity or 1, 1, #Items.Rarities)]
	local color = entry.Starlit and STARLIT or rarity.Color
	local b = make("TextButton", { Name = entry.Key or "Card", Size = UDim2.fromOffset(CARD_W, CARD), Text = "",
		BackgroundColor3 = color:Lerp(Ui.DARK, 0.72), AutoButtonColor = true, LayoutOrder = order or 0, ZIndex = 24,
		Parent = parent }, { corner(10), stroke(color, entry.Starlit and 3 or 2) })
	-- every thing with a painted picture shows it (pets, gear by its kind, defenders by their base): cards of
	-- words only read as empty boxes (full check 2026-12-21)
	local picture = nil
	if entry.Kind == "Pet" and entry.PetKind then
		picture = Art.Image("pet_" .. string.lower(entry.PetKind))
	elseif entry.Kind == "Item" and type(entry.Base) == "string" then
		picture = Art.Image("item_" .. string.lower((string.gsub(entry.Base, "%s", ""))))
	elseif entry.Kind == "Unit" and Units and entry.PetKind and Units.ById[entry.PetKind] then
		picture = Art.Image(Units.Icon(entry.PetKind))
	end
	local name = entry.Name or "?"
	if entry.Kind == "Item" then
		name = withoutRarity(name)
		if picture then
			-- (under its picture a piece of gear is its kind: "Polished Twin Blades" -> "Twin Blades". The first
			-- word only repeats the rarity, which is the card's colour, and the three words came out at 9 px on a
			-- phone. The last look names every thing in full.)
			for _, list in Items.Prefixes do
				for _, word in list do
					if string.sub(name, 1, #word + 1) == word .. " " then
						name = string.sub(name, #word + 2)
					end
				end
			end
			-- a long joined word breaks where it is joined ("Great-" / "sword"), never inside a part
			name = string.gsub(string.gsub(name, "(%a%a%a)sword", "%1-\nsword"), "(%a%a%a)plate", "%1-\nplate")
		end
	end
	-- (names scale between two sizes and wrap at spaces: one fixed size broke "Greatsword" in the middle)
	local function nameLine(size, position, color)
		return label({ Name = "CardName", Size = size, Position = position, Text = name, TextColor3 = color,
			TextWrapped = true, ZIndex = 25, Parent = b },
			-- (no least size: with one, a ten-letter word that is wider than the card breaks in the middle again)
			-- (mouse and controller: up to 20, a 1080p TV asks for 18; capped at 16 the names measured 16 px there)
			{ make("UITextSizeConstraint", { MaxTextSize = isTouch and TEXT or 20 }) })
	end
	if picture then
		make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, -16, 1, -NAME_H - 8), Position = UDim2.fromOffset(8, 3),
			Image = picture, ScaleType = Enum.ScaleType.Fit, ZIndex = 25, Parent = b })
		nameLine(UDim2.new(1, -4, 0, NAME_H), UDim2.new(0, 2, 1, -NAME_H - 3), Color3.new(1, 1, 1))
	else
		nameLine(UDim2.new(1, -10, 1, -TEXT - 10), UDim2.fromOffset(5, 4), color)
		-- (one fixed text size, cut with "...": scaled text went unreadably small on a phone)
		label({ Size = UDim2.new(1, -6, 0, TEXT + 2), Position = UDim2.new(0, 3, 1, -TEXT - 5),
			Text = entry.Kind == "Unit" and "" or withoutRarity(entry.Sub or ""), TextScaled = false, TextSize = TEXT,
			TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = Color3.new(1, 1, 1), ZIndex = 25, Parent = b })
	end
	-- a defender's stars: gold pips in a row (they were printed as "*")
	if entry.Kind == "Unit" and (entry.Stars or 0) > 0 then
		local pip = isTouch and 11 or 8
		local row = make("Frame", { Name = "Stars", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
			Size = UDim2.fromOffset(entry.Stars * (pip + 2), pip), Position = UDim2.new(1, -5, 0, 5), ZIndex = 26, Parent = b },
			{ make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 2),
				HorizontalAlignment = Enum.HorizontalAlignment.Right }) })
		for _ = 1, entry.Stars do
			make("Frame", { Size = UDim2.fromOffset(pip, pip), BackgroundColor3 = Ui.GOLD, Rotation = 45, ZIndex = 26, Parent = row },
				{ corner(2), stroke(Color3.fromRGB(60, 40, 10), 1) })
		end
	end
	if entry.Starlit then
		label({ Size = UDim2.new(1, -8, 0, TEXT), Position = UDim2.fromOffset(4, 2), Text = "Starlit",
			TextScaled = false, TextSize = TEXT - 2, TextColor3 = STARLIT, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 26,
			Parent = b })
	end
	if entry.CanOffer == false then
		b.BackgroundTransparency = 0.5
		make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45,
			ZIndex = 27, Parent = b }, { corner(10) })
	end
	if onTap then
		b.Activated:Connect(function()
			onTap(entry, b)
		end)
	end
	return b
end

local function grid(parent, name, size, position)
	return make("ScrollingFrame", { Name = name, Size = size, Position = position, BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
		ZIndex = 23, Selectable = true, Parent = parent },
		{ make("UIGridLayout", { CellSize = UDim2.fromOffset(CARD_W, CARD), CellPadding = UDim2.fromOffset(6, 6),
			SortOrder = Enum.SortOrder.LayoutOrder }),
			make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) }) })
end

local function clear(frame)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-------------------------------------------------------------------------------
-- the lobby: who is here, and your last trades
-------------------------------------------------------------------------------
local lobby = panelFrame("TradeLobby", Vector2.new(620, 460))
label({ Size = UDim2.fromOffset(220, 36), Position = UDim2.fromOffset(16, 8 + (TAP - 36) / 2), Text = "Trade",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21, Parent = lobby })
local lobbyClose = button({ Size = UDim2.fromOffset(TAP, TAP), Position = UDim2.new(1, -12, 0, 8), AnchorPoint = Vector2.new(1, 0),
	Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 21, Parent = lobby })
local lobbyNote = label({ Size = UDim2.new(1, -32, 0, 24), Position = UDim2.fromOffset(16, TAP + 14), Text = "",
	Font = Enum.Font.Gotham, TextScaled = false, TextSize = 20, TextColor3 = Ui.TEXT_DIM,
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21, Parent = lobby })
local lobbyList = make("ScrollingFrame", { Name = "People", Size = UDim2.new(1, -32, 1, -TAP - 56),
	Position = UDim2.fromOffset(16, TAP + 46), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 21, Selectable = true, Parent = lobby },
	{ make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
local lobbyMessage = messageLine(lobby, UDim2.new(1, -360 - TAP, 0, 22), UDim2.new(1, -24 - TAP, 0, 8 + (TAP - 22) / 2),
	Vector2.new(1, 0))
-- the Trading Plaza (its own place, 24 players): there and back. Hidden until the Plaza place exists.
local isPlaza = ReplicatedStorage:GetAttribute("IsPlaza") == true
local plazaButton = button({ Name = "Plaza", Size = UDim2.fromOffset(210, TAP), Position = UDim2.fromOffset(110, 8),
	Text = isPlaza and "Back to the game" or "Trading Plaza", BackgroundColor3 = Color3.fromRGB(90, 70, 150),
	Visible = ReplicatedStorage:GetAttribute("PlazaOpen") == true, ZIndex = 21, Parent = lobby })
Ui.evenText(plazaButton, 22)
-- how many are in the Plaza now (server/Plaza writes it every 30 s; no attribute in Studio = no count)
local function plazaCount()
	return tonumber(ReplicatedStorage:GetAttribute("PlazaPlayers"))
end
local function showPlazaCount()
	if isPlaza then
		return
	end
	local n = plazaCount()
	if n == nil then
		plazaButton.Text = "Trading Plaza"
	elseif n == 0 then
		plazaButton.Text = "Plaza: quiet now"
	else
		plazaButton.Text = "Plaza: " .. n .. (n == 1 and " trader" or " traders")
	end
end
ReplicatedStorage:GetAttributeChangedSignal("PlazaPlayers"):Connect(showPlazaCount)
showPlazaCount()
plazaButton.Activated:Connect(function()
	local ok, why = Remotes.TradeAction:InvokeServer(isPlaza and "GoGame" or "GoPlaza")
	if not ok then
		lobbyMessage(why, Ui.BAD)
	end
end)

local function ago(at)
	local s = math.max(0, os.time() - (tonumber(at) or 0))
	if s < 3600 then
		return math.floor(s / 60) .. " min ago"
	elseif s < 86400 then
		return math.floor(s / 3600) .. " h ago"
	end
	return math.floor(s / 86400) .. " days ago"
end

-- your stall in the Trading Plaza (server/BoothService): pick up to 3 things to show on its sign
local picker = make("Frame", { Name = "StallPicker", Size = UDim2.new(1, -24, 1, -TAP - 24), Position = UDim2.fromOffset(12, TAP + 16),
	BackgroundColor3 = Ui.DARK, Visible = false, ZIndex = 30, Parent = lobby }, { corner(12), stroke(Ui.GOLD, 2) })
label({ Size = UDim2.new(1, -260, 0, 30), Position = UDim2.fromOffset(12, 8 + (TAP - 30) / 2), Text = "Show on your stall (up to 3)",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = picker })
local showButton = button({ Name = "ShowThese", Size = UDim2.fromOffset(200, TAP), Position = UDim2.new(1, -8, 0, 8),
	AnchorPoint = Vector2.new(1, 0), Text = "Show these", BackgroundColor3 = Color3.fromRGB(59, 113, 71), ZIndex = 31, Parent = picker })
Ui.evenText(showButton, 22)
local pickGrid = grid(picker, "PickGrid", UDim2.new(1, -16, 1, -TAP - 24), UDim2.fromOffset(8, TAP + 16))
pickGrid.ZIndex = 31
local picked = {} -- list of keys
local pickedAssets = {}
local fillLobby -- (defined below)

local function openPicker()
	picker.Visible = true
	for _, child in pickGrid:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local ok, list = Remotes.TradeAction:InvokeServer("MyStuff")
	picked, pickedAssets = {}, {}
	local n = 0
	for _, entry in ok and type(list) == "table" and list or {} do
		if entry.CanOffer then
			n += 1
			local b = card(pickGrid, entry, n, nil)
			local tick = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 28,
				Parent = b }, { corner(10), stroke(Color3.fromRGB(110, 210, 120), 4) })
			b.Activated:Connect(function()
				local i = table.find(picked, entry.Key)
				if i then
					table.remove(picked, i)
					table.remove(pickedAssets, i)
					tick.Visible = false
				elseif #picked < 3 then
					table.insert(picked, entry.Key)
					table.insert(pickedAssets, entry.Asset)
					tick.Visible = true
				end
			end)
		end
	end
end
showButton.Activated:Connect(function()
	local ok, why = Remotes.TradeAction:InvokeServer("StallShow", pickedAssets)
	picker.Visible = false
	if not ok then
		lobbyMessage(why, Ui.BAD)
	end
	fillLobby()
end)

function fillLobby()
	clear(lobbyList)
	local ok, why = Remotes.TradeAction:InvokeServer("CanTrade")
	lobbyNote.Text = ok and "Pick someone to trade with. Gems, gold and game passes can't be traded."
		or ("You can't trade yet: " .. tostring(why))
	local order = 0
	-- your stall (Trading Plaza only): what it shows, change it, give it up
	if player:GetAttribute("PlazaBooth") then
		order += 1
		local row = make("Frame", { Name = "YourStall", Size = UDim2.new(1, -10, 0, TAP + 12), BackgroundColor3 = Ui.PANEL,
			LayoutOrder = order, ZIndex = 22, Parent = lobbyList }, { corner(10), stroke(Ui.GOLD, 2) })
		label({ Size = UDim2.new(1, -400, 0, 30), Position = UDim2.new(0, 16, 0.5, -15), Text = "Your stall",
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23, Parent = row })
		local change = button({ Name = "Pick", Size = UDim2.fromOffset(170, TAP), Position = UDim2.new(1, -186, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5), Text = "Pick things", BackgroundColor3 = Color3.fromRGB(59, 113, 71), ZIndex = 23,
			Parent = row })
		Ui.evenText(change, 22)
		local leave = button({ Name = "Leave", Size = UDim2.fromOffset(170, TAP), Position = UDim2.new(1, -8, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5), Text = "Leave stall", ZIndex = 23, Parent = row })
		Ui.evenText(leave, 22)
		change.Activated:Connect(openPicker)
		leave.Activated:Connect(function()
			Remotes.TradeAction:InvokeServer("StallLeave")
			fillLobby()
		end)
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			order += 1
			local row = make("Frame", { Name = "Person", Size = UDim2.new(1, -10, 0, TAP + 12), BackgroundColor3 = Ui.PANEL,
				LayoutOrder = order, ZIndex = 22, Parent = lobbyList }, { corner(10) })
			label({ Size = UDim2.new(1, -220, 0, 30), Position = UDim2.new(0, 16, 0.5, -15), Text = other.DisplayName,
				TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23, Parent = row })
			local ask = button({ Name = "Ask", Size = UDim2.fromOffset(170, TAP), Position = UDim2.new(1, -8, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5), Text = "Ask to trade", BackgroundColor3 = Color3.fromRGB(59, 113, 71),
				ZIndex = 23, Parent = row })
			Ui.evenText(ask, 22)
			ask.Activated:Connect(function()
				local done, text = Remotes.TradeAction:InvokeServer("Request", other.UserId)
				lobbyMessage(text, done and GOOD or Ui.BAD)
			end)
		end
	end
	if order == 0 then
		order += 1
		-- (only says the Plaza is busier when it really has traders: "Nothing lies")
		local inPlaza = plazaCount()
		local text = "Nobody else is here yet"
		if plazaButton.Visible and not isPlaza and inPlaza and inPlaza > 0 then
			text = "Nobody else is here. " .. inPlaza .. (inPlaza == 1 and " trader is" or " traders are") .. " in the Trading Plaza"
		end
		label({ Size = UDim2.new(1, -10, 0, 30), Text = text, TextWrapped = true,
			Font = Enum.Font.Gotham, TextScaled = false, TextSize = 20, TextColor3 = Ui.TEXT_DIM, LayoutOrder = order,
			ZIndex = 22, Parent = lobbyList })
	end
	-- your last trades (so a child can see exactly what went where, and show a parent)
	local okH, history = Remotes.TradeAction:InvokeServer("History")
	if okH and type(history) == "table" and #history > 0 then
		order += 1
		label({ Size = UDim2.new(1, -10, 0, 30), Text = "Your last trades", TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = order, ZIndex = 22, Parent = lobbyList })
		for _, h in history do
			order += 1
			local row = make("Frame", { Size = UDim2.new(1, -10, 0, 64), BackgroundColor3 = Ui.PANEL, LayoutOrder = order,
				ZIndex = 22, Parent = lobbyList }, { corner(10) })
			label({ Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 6),
				Text = string.format("With %s, %s", tostring(h.With), ago(h.At)), TextScaled = false, TextSize = 20,
				TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23, Parent = row })
			label({ Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 34),
				Text = "Gave: " .. (#(h.Gave or {}) > 0 and table.concat(h.Gave, ", ") or "nothing")
					.. "   Got: " .. (#(h.Got or {}) > 0 and table.concat(h.Got, ", ") or "nothing"),
				Font = Enum.Font.Gotham, TextScaled = false, TextSize = TEXT, TextTruncate = Enum.TextTruncate.AtEnd,
				TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23, Parent = row })
		end
	end
end

-------------------------------------------------------------------------------
-- the trade window
-------------------------------------------------------------------------------
local window = panelFrame("TradeWindow", Vector2.new(900, 480))
local title = label({ Size = UDim2.fromOffset(420, 36), Position = UDim2.fromOffset(16, 8 + (TAP - 36) / 2), Text = "Trade",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21, Parent = window })
-- (touch: 76, 44 px on the smallest phone: on the last look it is the one button outside that card)
local cancelButton = button({ Name = "Cancel", Size = UDim2.fromOffset(isTouch and 76 or TAP, isTouch and 76 or TAP),
	Position = UDim2.new(1, -12, 0, isTouch and 4 or 8),
	AnchorPoint = Vector2.new(1, 0), Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 21, Parent = window })
local notify = messageLine(window, UDim2.new(0.5, -TAP - 30, 0, 22), UDim2.new(1, -24 - TAP, 0, 8 + (TAP - 22) / 2),
	Vector2.new(1, 0))

local TOP = 8 + TAP + 8
-- left: your things, with kind tabs
local LEFT_W = 3 * (CARD_W + 6) + 12
local kinds = { { Id = "All", Name = "All" }, { Id = "Pet", Name = "Pets" }, { Id = "Item", Name = "Gear" },
	{ Id = "Look", Name = "Looks" } }
-- (a 5th tab only once summoned units exist: five were 31 px wide on a Galaxy A06, under the 36 px touch minimum)
if ReplicatedStorage.Shared:FindFirstChild("Units") then
	table.insert(kinds, { Id = "Unit", Name = "Units" })
end
local kindRow = make("Frame", { Size = UDim2.fromOffset(LEFT_W, TAP), Position = UDim2.fromOffset(16, TOP),
	BackgroundTransparency = 1, ZIndex = 21, Parent = window },
	{ make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder }) })
local stuffGrid = grid(window, "YourThings", UDim2.new(0, LEFT_W, 1, -TOP - TAP - 20), UDim2.fromOffset(16, TOP + TAP + 8))

-- right: what you give, what they give
local RIGHT_X = 16 + LEFT_W + 10
local function offerBox(name, heading, x)
	local box = make("Frame", { Name = name, Size = UDim2.new(0.5, -(RIGHT_X / 2) - 8, 1, -TOP - TAP - 24), -- (two rows of cards show whole, over Ready)
		Position = x, BackgroundColor3 = Ui.PANEL, ZIndex = 21, Parent = window }, { corner(12) })
	local head = label({ Size = UDim2.new(1, -126, 0, 28), Position = UDim2.fromOffset(8, 6), Text = heading,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22, Parent = box })
	local ready = label({ Size = UDim2.new(0, 110, 0, TEXT + 2), Position = UDim2.new(1, -8, 0, 8), AnchorPoint = Vector2.new(1, 0),
		Text = "", TextScaled = false, TextSize = TEXT, TextColor3 = GOOD, TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 22, Parent = box })
	local g = grid(box, "Grid", UDim2.new(1, -4, 1, -42), UDim2.fromOffset(2, 38))
	return box, g, head, ready
end
local mineBox, mineGrid, _, mineReady = offerBox("YouGive", "You give", UDim2.fromOffset(RIGHT_X, TOP))
local theirsBox, theirsGrid, theirsHead, theirsReady = offerBox("TheyGive", "They give",
	UDim2.new(0.5, RIGHT_X / 2, 0, TOP))

-- the fairness bar and Ready, at the bottom right (the bottom-left corner is where a phone's thumbstick rests)
local balance = label({ Name = "Balance", Size = UDim2.new(1, -RIGHT_X - 260, 0, 26),
	Position = UDim2.new(0, RIGHT_X, 1, -TAP / 2 - 26), Text = "", TextScaled = false, TextSize = 20,
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22, Parent = window })
local balanceHint = label({ Size = UDim2.new(1, -RIGHT_X - 260, 0, TEXT + 2), Position = UDim2.new(0, RIGHT_X, 1, -TAP / 2 + 2),
	Text = "A guide, not a price", -- (short: the longer line was cut off on an iPhone SE)
	 Font = Enum.Font.Gotham, TextScaled = false, TextSize = TEXT,
	TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22, Parent = window })
local readyButton = button({ Name = "Ready", Size = UDim2.fromOffset(230, TAP), Position = UDim2.new(1, -16, 1, -12),
	AnchorPoint = Vector2.new(1, 1), Text = "Ready", BackgroundColor3 = Color3.fromRGB(59, 113, 71), ZIndex = 22, Parent = window })
Ui.evenText(readyButton, 24)
local kindButtons = {}

-- the window's and the cards' widths for this screen: 3 columns of yours, 2 in each offer
local function setWidths()
	local scale = root:FindFirstChildOfClass("UIScale")
	if not isTouch or not scale or scale.Scale <= 0 then
		return
	end
	local windowW = math.clamp(math.floor(gui.AbsoluteSize.X / scale.Scale) - 28, 900, 990)
	CARD_W = math.floor((windowW - 108) / 7)
	LEFT_W = 3 * (CARD_W + 6) + 12
	RIGHT_X = 16 + LEFT_W + 10
	window:FindFirstChildOfClass("UISizeConstraint").MaxSize = Vector2.new(windowW, 480)
	kindRow.Size = UDim2.fromOffset(LEFT_W, TAP)
	for _, b in kindButtons do
		b.Size = UDim2.fromOffset((LEFT_W - 16) / #kinds, TAP)
	end
	stuffGrid.Size = UDim2.new(0, LEFT_W, 1, -TOP - TAP - 20)
	for _, box in { mineBox, theirsBox } do
		box.Size = UDim2.new(0.5, -(RIGHT_X / 2) - 8, 1, -TOP - TAP - 24)
	end
	mineBox.Position = UDim2.fromOffset(RIGHT_X, TOP)
	theirsBox.Position = UDim2.new(0.5, RIGHT_X / 2, 0, TOP)
	for _, g in { stuffGrid, mineGrid, theirsGrid } do
		g:FindFirstChildOfClass("UIGridLayout").CellSize = UDim2.fromOffset(CARD_W, CARD)
	end
	balance.Size, balance.Position = UDim2.new(1, -RIGHT_X - 260, 0, 26), UDim2.new(0, RIGHT_X, 1, -TAP / 2 - 26)
	balanceHint.Size, balanceHint.Position = UDim2.new(1, -RIGHT_X - 260, 0, TEXT + 2), UDim2.new(0, RIGHT_X, 1, -TAP / 2 + 2)
end
root:GetPropertyChangedSignal("Size"):Connect(setWidths) -- (fitRoot sets it whenever the screen changes)

-- the last look: both pressed Ready
local lastLook = make("Frame", { Name = "LastLook", Size = UDim2.new(1, -32, 1, -TOP - 12), Position = UDim2.fromOffset(16, TOP),
	BackgroundColor3 = Ui.DARK, Visible = false, ZIndex = 40, Parent = window }, { corner(12), stroke(Ui.GOLD, 2) })
label({ Size = UDim2.new(1, -24, 0, 30), Position = UDim2.fromOffset(12, 8), Text = "Last look. Is this right?",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 41, Parent = lastLook })
local function lastColumn(heading, x)
	label({ Size = UDim2.new(0.5, -24, 0, 26), Position = x + UDim2.fromOffset(0, 46), Text = heading,
		TextColor3 = Ui.GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 41, Parent = lastLook })
	return label({ Size = UDim2.new(0.5, -24, 1, -TAP - 100), Position = x + UDim2.fromOffset(0, 78), Text = "",
		-- (touch: 26, 15 px on the smallest phone; 20 was 7 px on the iPhone SE's last look)
		Font = Enum.Font.Gotham, TextScaled = false, TextSize = isTouch and 26 or 20, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 41, Parent = lastLook })
end
local leavesText = lastColumn("Leaves your bag", UDim2.fromOffset(12, 0))
local arrivesText = lastColumn("Comes to you", UDim2.new(0.5, 12, 0, 0))
local backButton = button({ Name = "Back", Size = UDim2.fromOffset(170, TAP), Position = UDim2.new(1, -258, 1, -12),
	AnchorPoint = Vector2.new(1, 1), Text = "Back", ZIndex = 41, Parent = lastLook })
local confirmButton = button({ Name = "Confirm", Size = UDim2.fromOffset(230, TAP), Position = UDim2.new(1, -12, 1, -12),
	AnchorPoint = Vector2.new(1, 1), Text = "Confirm", BackgroundColor3 = Color3.fromRGB(59, 113, 71), ZIndex = 41,
	Parent = lastLook })
Ui.evenText(confirmButton, 24)
Ui.evenText(backButton, 24) -- (scaled, "Back" came out twice the size of "Confirm (2)")
local partnerConfirm = label({ Size = UDim2.new(1, -460, 0, 24), Position = UDim2.new(0, 12, 1, -12 - TAP / 2 - 12),
	Text = "", TextScaled = false, TextSize = TEXT, TextColor3 = GOOD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 41,
	Parent = lastLook })

local state = nil -- the last state from the server
local stateAt = 0 -- when it came (for the countdowns)
local stuff = {} -- your things (from the server, "MyStuff")
local kind = "All"

local function inOffer(key)
	for _, e in state and state.Mine or {} do
		if e.Key == key then
			return true
		end
	end
	return false
end

local function fillStuff()
	clear(stuffGrid)
	local n = 0
	for _, entry in stuff do
		if (kind == "All" or entry.Kind == kind) and not inOffer(entry.Key) then
			n += 1
			card(stuffGrid, entry, n, function(e)
				if e.CanOffer == false then
					notify(e.Why or "Can't trade that", Ui.BAD)
					return
				end
				local ok, why = Remotes.TradeAction:InvokeServer("Add", e.Asset)
				if not ok then
					notify(why, Ui.BAD)
				end
			end)
		end
	end
	if n == 0 then
		label({ Size = UDim2.fromOffset(LEFT_W - 20, 60), Text = "Nothing here", Font = Enum.Font.Gotham,
			TextColor3 = Ui.TEXT_DIM, TextScaled = false, TextSize = 20, ZIndex = 24, Parent = stuffGrid })
	end
end

for i, k in kinds do
	local b = button({ Name = k.Id, Size = UDim2.fromOffset((LEFT_W - 16) / #kinds, TAP), Text = k.Name, LayoutOrder = i,
		ZIndex = 22, Parent = kindRow })
	-- (five tabs are 62 wide: with 2 of padding "Looks" and "Units" keep 11 px on the smallest phone; they were 10)
	make("UITextSizeConstraint", { MaxTextSize = isTouch and 19 or 18, Parent = b })
	make("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2), Parent = b })
	kindButtons[k.Id] = b
	b.Activated:Connect(function()
		kind = k.Id
		for id, other in kindButtons do
			other.BackgroundColor3 = id == kind and Color3.fromRGB(90, 70, 150) or Ui.PANEL
		end
		fillStuff()
	end)
end
kindButtons.All.BackgroundColor3 = Color3.fromRGB(90, 70, 150)
setWidths()

local function loadStuff()
	local ok, list = Remotes.TradeAction:InvokeServer("MyStuff")
	stuff = ok and type(list) == "table" and list or {}
	fillStuff()
end

local BALANCE = {
	Fair = { "Looks fair", GOOD },
	YouGiveMore = { "You give a lot more", Color3.fromRGB(255, 170, 80) },
	YouGetMore = { "You get a lot more", Color3.fromRGB(140, 200, 255) },
	Empty = { "Put things in to trade", Ui.TEXT_DIM },
}

local function names(list)
	local out = {}
	for _, e in list do
		table.insert(out, e.Name .. ((e.Sub and e.Sub ~= "") and ("  (" .. e.Sub .. ")") or ""))
	end
	return #out > 0 and table.concat(out, "\n") or "Nothing"
end

local function timers()
	local since = os.clock() - stateAt
	return math.max(0, (state.LockLeft or 0) - since), math.max(0, (state.ConfirmLeft or 0) - since)
end

-- the buttons' words and colours, again every frame while a countdown runs
local function showButtons()
	if not state then
		return
	end
	local lockLeft, confirmLeft = timers()
	if state.Busy then
		readyButton.Text, confirmButton.Text = "Trading...", "Trading..."
		return
	end
	if state.ReadyMe then
		readyButton.Text = "Not ready"
		readyButton.BackgroundColor3 = Ui.PANEL
	elseif lockLeft > 0 then
		readyButton.Text = string.format("Check it (%d)", math.ceil(lockLeft))
		readyButton.BackgroundColor3 = Color3.fromRGB(70, 70, 70)
	else
		readyButton.Text = "Ready"
		readyButton.BackgroundColor3 = Color3.fromRGB(59, 113, 71)
	end
	if state.ConfirmMe then
		confirmButton.Text = "Waiting..."
		confirmButton.BackgroundColor3 = Ui.PANEL
	elseif confirmLeft > 0 then
		confirmButton.Text = string.format("Confirm (%d)", math.ceil(confirmLeft))
		confirmButton.BackgroundColor3 = Color3.fromRGB(70, 70, 70)
	else
		confirmButton.Text = "Confirm"
		confirmButton.BackgroundColor3 = Color3.fromRGB(59, 113, 71)
	end
end

local function show(newState)
	local wasOpen = window.Visible
	state = newState
	stateAt = os.clock()
	lobby.Visible = false
	window.Visible = true
	title.Text = "Trade with " .. tostring(state.Partner)
	theirsHead.Text = "They give" -- (the title names the partner: "<name> gives" ran under the Ready mark, full check 2026-12-21)
	clear(mineGrid)
	for i, e in state.Mine do
		card(mineGrid, e, i, function(entry)
			local ok, why = Remotes.TradeAction:InvokeServer("Remove", entry.Key)
			if not ok then
				notify(why, Ui.BAD)
			end
		end)
	end
	clear(theirsGrid)
	for i, e in state.Theirs do
		card(theirsGrid, e, i, nil)
	end
	for i = #state.Mine + 1, Trade.MaxPerSide do
		make("Frame", { Size = UDim2.fromOffset(CARD_W, CARD), BackgroundColor3 = SLOT_EMPTY, LayoutOrder = 100 + i, ZIndex = 24,
			Parent = mineGrid }, { corner(10) })
	end
	mineReady.Text = state.ReadyMe and "Ready" or ""
	theirsReady.Text = state.ReadyThem and "Ready" or ""
	local b = BALANCE[state.Balance] or BALANCE.Empty
	balance.Text = b[1]
	balance.TextColor3 = b[2]
	if #state.Theirs == 0 and #state.Mine > 0 then
		balance.Text, balance.TextColor3 = "You get nothing back", Color3.fromRGB(255, 170, 80)
	end
	balanceHint.Visible = state.Balance ~= "Empty"
	lastLook.Visible = state.Stage == "Confirm"
	-- (the last look covers the tabs and Ready: they hide, so only its own Back and Confirm can be tapped)
	kindRow.Visible = not lastLook.Visible
	readyButton.Visible = not lastLook.Visible
	if lastLook.Visible then
		leavesText.Text = names(state.Mine)
		arrivesText.Text = names(state.Theirs)
		partnerConfirm.Text = state.ConfirmThem and (tostring(state.Partner) .. " confirmed") or ""
	end
	showButtons()
	if not wasOpen then
		loadStuff()
		Ui.pop(window, 0.9)
	else
		fillStuff()
	end
end

local function closeWindow()
	window.Visible = false
	lastLook.Visible = false
	kindRow.Visible, readyButton.Visible = true, true
	state = nil
end

readyButton.Activated:Connect(function()
	if not state or state.Busy then
		return
	end
	local ok, why = Remotes.TradeAction:InvokeServer("Ready", not state.ReadyMe)
	if not ok then
		notify(why, Ui.BAD)
	end
end)
confirmButton.Activated:Connect(function()
	if not state or state.ConfirmMe or state.Busy then
		return
	end
	local ok, why = Remotes.TradeAction:InvokeServer("Confirm")
	if not ok and why then
		notify(why, Ui.BAD)
	end
end)
backButton.Activated:Connect(function()
	Remotes.TradeAction:InvokeServer("Ready", false)
end)
cancelButton.Activated:Connect(function()
	Remotes.TradeAction:InvokeServer("Cancel")
	closeWindow()
end)

RunService.Heartbeat:Connect(function()
	if window.Visible and state then
		local lockLeft, confirmLeft = timers()
		if lockLeft > 0 or confirmLeft > 0 or readyButton.Text:find("%(") or confirmButton.Text:find("%(") then
			showButtons()
		end
	end
end)

-------------------------------------------------------------------------------
-- the request card at the top of the screen
-------------------------------------------------------------------------------
local requestCard = make("Frame", { Name = "TradeRequest", Size = UDim2.fromOffset(440, TAP + 56),
	Position = UDim2.new(0.5, 0, 0, 8), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Ui.DARK, Visible = false,
	ZIndex = 30, Parent = root }, { corner(14), stroke(Ui.GOLD, 2) })
local requestText = label({ Size = UDim2.new(1, -24, 0, 30), Position = UDim2.fromOffset(12, 8), Text = "",
	ZIndex = 31, Parent = requestCard })
local yesButton = button({ Name = "Yes", Size = UDim2.new(0.5, -18, 0, TAP), Position = UDim2.new(0, 12, 1, -8),
	AnchorPoint = Vector2.new(0, 1), Text = "Trade", BackgroundColor3 = Color3.fromRGB(59, 113, 71), ZIndex = 31,
	Parent = requestCard })
local noButton = button({ Name = "No", Size = UDim2.new(0.5, -18, 0, TAP), Position = UDim2.new(1, -12, 1, -8),
	AnchorPoint = Vector2.new(1, 1), Text = "No thanks", ZIndex = 31, Parent = requestCard })
Ui.evenText(noButton, 22)
local requestToken = 0
yesButton.Activated:Connect(function()
	requestCard.Visible = false
	local ok, why = Remotes.TradeAction:InvokeServer("Answer", true)
	if not ok then
		lobby.Visible = true
		fillLobby()
		lobbyMessage(why, Ui.BAD)
	end
end)
noButton.Activated:Connect(function()
	requestCard.Visible = false
	Remotes.TradeAction:InvokeServer("Answer", false)
end)

-------------------------------------------------------------------------------
-- messages from the server
-------------------------------------------------------------------------------
Remotes.Trade.OnClientEvent:Connect(function(what, data)
	if what == "State" and type(data) == "table" then
		show(data)
	elseif what == "Closed" then
		local wasOpen = window.Visible
		closeWindow()
		if wasOpen or lobby.Visible then
			lobby.Visible = true
			fillLobby()
			lobbyMessage(tostring(data), data == "Trade done!" and GOOD or Ui.TEXT_DIM)
		end
	elseif what == "Message" then
		notify(tostring(data), Ui.BAD)
	elseif what == "Request" and type(data) == "table" then
		requestToken += 1
		local my = requestToken
		requestText.Text = tostring(data.From) .. " wants to trade"
		requestCard.Visible = true
		Ui.pop(requestCard, 0.9)
		task.delay(data.Seconds or Trade.RequestSeconds, function()
			if my == requestToken then
				requestCard.Visible = false
			end
		end)
	end
end)

local function toggleLobby()
	if window.Visible then
		return -- (in a trade: the window stays; X cancels it)
	end
	lobby.Visible = not lobby.Visible
	if lobby.Visible then
		Ui.pop(lobby, 0.85)
		fillLobby()
	end
end
tradeButton.Activated:Connect(toggleLobby)
tradeButton.Press.Event:Connect(toggleLobby)
lobbyClose.Activated:Connect(function()
	lobby.Visible = false
end)
Remotes.OpenPanel.OnClientEvent:Connect(function(name)
	if Ui.anyPanelOpen() then
		return -- (a station never opens over another screen)
	end
	if name == "Trade" and not lobby.Visible and not window.Visible then
		toggleLobby()
	elseif name == "Stall" and not window.Visible then
		-- (a stall was just claimed or its owner tapped it: the lobby opens on the picker)
		lobby.Visible = true
		fillLobby()
		openPicker()
	end
end)

-- touch: the thumbstick and jump hide while these are open (their buttons reach the corners)
Ui.hideTouchControlsWhileOpen(lobby)
Ui.hideTouchControlsWhileOpen(window)
-- controllers: the highlight jumps in, B closes the lobby, B in a trade cancels it (the last look: goes back)
Ui.Gamepad.Panel(lobby, { closeButton = lobbyClose })
Ui.Gamepad.Panel(window, { closeButton = cancelButton, default = readyButton, close = function()
	Remotes.TradeAction:InvokeServer("Cancel")
	closeWindow()
end })
Ui.Gamepad.Panel(lastLook, { default = confirmButton, closable = true, close = function()
	Remotes.TradeAction:InvokeServer("Ready", false)
end })
Ui.Gamepad.Panel(requestCard, { default = yesButton, close = function()
	requestCard.Visible = false
	Remotes.TradeAction:InvokeServer("Answer", false)
end })
Ui.Gamepad.Panel(picker, { default = showButton })
lobby:GetPropertyChangedSignal("Visible"):Connect(function()
	if not lobby.Visible then
		picker.Visible = false
	end
end)
