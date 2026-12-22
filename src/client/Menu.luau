-- The side menu: one wooden dock with square icon buttons, shared by all
-- the screens (shop, backpack, heroes...). Each screen adds its own button.
local Players = game:GetService("Players")
local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons)
local make, corner, label = Ui.make, Ui.corner, Ui.label

local Menu = {}

local player = Players.LocalPlayer
local isTouch = Ui.isTouch
local SIZE = isTouch and 60 or 54

local WOOD = Color3.fromRGB(70, 46, 30)
local WOOD_DARK = Color3.fromRGB(40, 26, 18)
local BRASS = Color3.fromRGB(214, 170, 80)

local gui = make("ScreenGui", { Name = "SideMenu", ResetOnSpawn = false, DisplayOrder = 1,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui })
local rootScale = Ui.fitRoot(gui, root, 520, 330)

-- the dock: a dark wooden board with a brass frame
local dock = make("Frame", {
	Name = "Dock",
	AutomaticSize = Enum.AutomaticSize.Y,
	Size = UDim2.fromOffset(SIZE + 16, 0),
	Position = UDim2.fromOffset(8, isTouch and 94 or 96),
	BackgroundColor3 = WOOD,
	Visible = not isTouch,
	Parent = root,
}, {
	corner(14),
	make("UIStroke", { Color = BRASS, Thickness = 3 }),
	make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 130, 120)), Rotation = 90 }),
	make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8) }),
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})

local menuButton
if isTouch then
	dock.Active = true
	dock.Size = UDim2.fromOffset(4 * SIZE + 40, 2 * SIZE + 24)
	dock.AutomaticSize = Enum.AutomaticSize.None
	dock:FindFirstChildOfClass("UIListLayout"):Destroy()
	make("UIGridLayout", { CellSize = UDim2.fromOffset(SIZE, SIZE), CellPadding = UDim2.fromOffset(8, 8),
		FillDirectionMaxCells = 4, SortOrder = Enum.SortOrder.LayoutOrder, Parent = dock })
	-- a painted icon button with one small word under it (like the dock's buttons), not a block of text
	menuButton = Ui.button({ Name = "OpenMenu", Size = UDim2.fromOffset(66, 66), Position = UDim2.fromOffset(8, 40),
		Text = "Menu", BackgroundColor3 = WOOD, Parent = root })
	menuButton.TextYAlignment = Enum.TextYAlignment.Bottom
	menuButton.TextScaled = false
	menuButton.TextSize = 14
	Icons.Draw(menuButton, "backpack", Color3.fromRGB(235, 195, 115), {
		Size = UDim2.new(1, -22, 1, -26), Position = UDim2.fromOffset(11, 4) })
	menuButton.Activated:Connect(function()
		dock.Visible = not dock.Visible
	end)
	dock:GetPropertyChangedSignal("Visible"):Connect(function()
		menuButton.Text = dock.Visible and "Close" or "Menu"
	end)
	-- the open dock's lower rows reach the thumbstick's resting place: the thumbstick and jump button hide while it
	-- is open, so a tap there opens a screen and never walks the hero (device pass 2026-12-12)
	Ui.hideTouchControlsWhileOpen(dock)
end

-- controllers: d-pad up puts the highlight on the first menu button (and opens the dock on a phone with a
-- controller), B leaves the menu
local GuiService = game:GetService("GuiService")
local Gamepad = Ui.Gamepad
Gamepad.Area(dock, Enum.KeyCode.DPadUp)
local function menuHasFocus()
	local current = GuiService.SelectedObject
	return current ~= nil and current:IsDescendantOf(dock)
end
local function leaveMenu()
	GuiService.SelectedObject = nil
	if menuButton then
		dock.Visible = false
	end
end
function Menu.Focus()
	if menuHasFocus() then
		leaveMenu()
		return
	end
	dock.Visible = true
	local first
	for _, b in dock:GetChildren() do
		if b:IsA("GuiButton") and b.Visible and (not first or b.LayoutOrder < first.LayoutOrder) then
			first = b
		end
	end
	GuiService.SelectedObject = first
end
Gamepad.Bind("Menu", { Enum.KeyCode.DPadUp }, function()
	Menu.Focus()
	return true
end)
Gamepad.OnBack(function()
	if menuHasFocus() then
		leaveMenu()
		return true
	end
end)
-- (no Menu button (PC, TV): the badge goes on the dock's corner through a Folder, because a direct child of the
-- dock is a cell of its grid: the "Up" badge filled a whole menu slot and pushed Guild to a row of its own, full
-- check 2026-12-21)
do
	local upBadge = Gamepad.Hint(menuButton or make("Folder", { Name = "PadHintHolder", Parent = dock }), Enum.KeyCode.DPadUp,
		UDim2.new(1, -4, 0, 2))
	if not menuButton then
		upBadge.ZIndex = dock.ZIndex + 6
		upBadge.Key.ZIndex = dock.ZIndex + 7
	end
end

-- the Menu button's own dot (phones): on while any dock button has its dot on
local dots = {}
local menuDot = menuButton and make("Frame", { Name = "Dot", Size = UDim2.fromOffset(18, 18), Position = UDim2.new(1, -12, 0, -6),
	BackgroundColor3 = Color3.fromRGB(255, 60, 60), Visible = false, ZIndex = 3, Parent = menuButton },
	{ corner(9), make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1.5 }) })
local function refreshMenuDot()
	if not menuDot then
		return
	end
	local any = false
	for _, d in dots do
		any = any or d.Visible
	end
	menuDot.Visible = any
end

-- adds a button. Returns the button and a red dot to show "something new"
function Menu.Add(name, icon, order, color)
	local b = make("TextButton", {
		Name = name,
		Size = UDim2.fromOffset(SIZE, SIZE),
		BackgroundColor3 = WOOD_DARK,
		Text = "",
		AutoButtonColor = true,
		LayoutOrder = order,
		Parent = dock,
	}, {
		corner(12),
		make("UIStroke", { Color = color or BRASS, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 160, 150)), Rotation = 90 }),
	})
	local drawn = Icons.Draw(b, icon, color or Color3.fromRGB(235, 195, 115), {
		Size = UDim2.new(1, -18, 1, -24), Position = UDim2.fromOffset(9, 4) })
	-- (the phone's menu is closed at first, and a hidden picture is only fetched when it shows: the first time the
	-- menu opened on an iPhone SE its tiles were blank, full check 2026-12-21. So the pictures are fetched now.)
	task.spawn(function()
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync({ drawn })
		end)
	end)
	-- (the caption may reach 3 past each side of its tile, so "Backpack" keeps the size of the shorter words: 11 px on
	-- the smallest phone, and 12 px on a laptop and a 720p TV with the 2 taller line there)
	label({ Name = "Caption", Size = UDim2.new(1, 6, 0, isTouch and 13 or 15), Position = UDim2.new(0, -3, 1, isTouch and -15 or -17), Text = name,
		Font = Enum.Font.GothamBold, TextColor3 = Color3.fromRGB(255, 230, 180), TextStrokeTransparency = 0.4, Parent = b })
	local dot = make("Frame", { Name = "Dot", Size = UDim2.fromOffset(16, 16), Position = UDim2.new(1, -10, 0, -6),
		BackgroundColor3 = Color3.fromRGB(255, 60, 60), Visible = false, ZIndex = 3, Parent = b },
		{ corner(8), make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1.5 }) })
	-- the test build presses menu buttons through this (scripts can't click)
	make("BindableEvent", { Name = "Press", Parent = b })
	-- phones: the closed dock's dots show on the Menu button, so "something to claim" is seen without opening it
	-- (Lemp 2026-12-15: the rewards didn't show that there was something to get)
	table.insert(dots, dot)
	dot:GetPropertyChangedSignal("Visible"):Connect(refreshMenuDot)
	local scale = make("UIScale", { Parent = b })
	b.MouseEnter:Connect(function()
		scale.Scale = 1.08
	end)
	b.MouseLeave:Connect(function()
		scale.Scale = 1
	end)
	if isTouch then
		-- (the phone dock is a 4-wide grid: it grows a row when a 9th, 13th... button joins)
		local count = 0
		for _, child in dock:GetChildren() do
			if child:IsA("GuiButton") then
				count += 1
			end
		end
		local rows = math.max(2, math.ceil(count / 4))
		dock.Size = UDim2.fromOffset(4 * SIZE + 40, rows * SIZE + (rows - 1) * 8 + 16)
	else
		-- PC/console: one column holds 8 buttons inside a 720-high layout; from the 9th on it becomes two columns
		local count = 0
		for _, child in dock:GetChildren() do
			if child:IsA("GuiButton") then
				count += 1
			end
		end
		local list = dock:FindFirstChildOfClass("UIListLayout")
		if count > 8 and list then
			list:Destroy()
			make("UIGridLayout", { CellSize = UDim2.fromOffset(SIZE, SIZE), CellPadding = UDim2.fromOffset(8, 8),
				FillDirectionMaxCells = 2, SortOrder = Enum.SortOrder.LayoutOrder, Parent = dock })
			dock.Size = UDim2.fromOffset(2 * SIZE + 24, 0)
		end
	end
	b.Activated:Connect(function()
		if menuButton then
			dock.Visible = false
		end
		Ui.playSound("Click")
		Ui.pop(b, 0.9)
	end)
	return b, dot
end

-- the wallet in the top-left corner: gems and gold
local wallet = make("Frame", {
	Name = "Wallet",
	-- (touch: 190 wide, and big numbers written short ("99.5k"): in 142 a number of five digits was 7-9 px on the
	-- smallest phone, maps pass 2026-12-22)
	Size = UDim2.fromOffset(isTouch and 190 or 250, 34),
	Position = UDim2.fromOffset(8, isTouch and 2 or 52),
	BackgroundColor3 = WOOD,
	Parent = root,
}, { corner(10), make("UIStroke", { Color = BRASS, Thickness = 2 }) })
Icons.Draw(wallet, "Gem", Ui.GEM, { Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(6, 5) })
Icons.Draw(wallet, "Gold", Ui.GOLD, { Size = UDim2.fromOffset(24, 24), Position = UDim2.new(0.5, 0, 0, 5) })
local gemsText = label({ Size = UDim2.new(0.5, -35, 1, -8), Position = UDim2.fromOffset(34, 4), Text = "0",
	TextColor3 = Ui.GEM, TextXAlignment = Enum.TextXAlignment.Left, Parent = wallet })
local goldText = label({ Size = UDim2.new(0.5, -40, 1, -8), Position = UDim2.new(0.5, 28, 0, 4), Text = "0",
	TextColor3 = Ui.GOLD, TextXAlignment = Enum.TextXAlignment.Left, Parent = wallet })
local TweenService = game:GetService("TweenService")
local shownGems = player:GetAttribute("Gems")
-- (rounded down, so the wallet never shows more than the player has)
local function short(n)
	if not isTouch or n < 10000 then
		return tostring(n)
	elseif n < 100000 then
		return (string.gsub(string.format("%.1fk", math.floor(n / 100) / 10), "%.0k", "k"))
	elseif n < 1000000 then
		return math.floor(n / 1000) .. "k"
	end
	return (string.gsub(string.format("%.1fM", math.floor(n / 100000) / 10), "%.0M", "M"))
end
local function refreshWallet()
	gemsText.Text = short(shownGems or player:GetAttribute("Gems") or 0)
	goldText.Text = short(player:GetAttribute("Gold") or 0)
end

-- a few gems fly from the middle of the screen into the wallet, then the number counts
local function flyGems(count)
	local target = gemsText.AbsolutePosition - root.AbsolutePosition
	local scale = rootScale.Scale
	local finish = UDim2.fromOffset(target.X / scale - 14, target.Y / scale)
	for i = 1, math.clamp(count, 1, 6) do
		local holder = make("Frame", { Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, ZIndex = 50,
			Position = UDim2.new(0.5, math.random(-60, 60), 0.62, math.random(-30, 30)), Parent = root })
		Icons.Draw(holder, "Gem", Ui.GEM)
		task.delay((i - 1) * 0.035, function()
			local tween = TweenService:Create(holder, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = finish })
			tween:Play()
			tween.Completed:Wait()
			holder:Destroy()
		end)
	end
end

player:GetAttributeChangedSignal("Gems"):Connect(function()
	local new = player:GetAttribute("Gems") or 0
	local old = shownGems or new
	if new > old then
		flyGems(new - old)
		task.delay(0.45, function()
			shownGems = player:GetAttribute("Gems")
			refreshWallet()
			Ui.pop(gemsText, 1.19)
		end)
	else
		shownGems = new
		refreshWallet()
	end
end)
player:GetAttributeChangedSignal("Gold"):Connect(refreshWallet)
refreshWallet()

return Menu
