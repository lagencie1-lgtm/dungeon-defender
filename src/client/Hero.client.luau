-- The Heroes screen: pick your hero and spend stat points.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons)
local make, corner, stroke, label, button = Ui.make, Ui.corner, Ui.stroke, Ui.label, Ui.button

local player = Players.LocalPlayer

local gui = make("ScreenGui", { Name = "HeroHud", ResetOnSpawn = false, DisplayOrder = 3,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui })
-- (touch: scaled by the phone's width, the panel scrolls, Ui.scrollOnTouch; a 624-high layout on a phone made
-- its +1 buttons 12 px, device pass 2026-12-12)
Ui.fitRoot(gui, root, 784, Ui.isTouch and 340 or 624)
-- touch sizes: 44 units = 36 px on the smallest phone
local TAP = Ui.isTouch and 44 or 32
local ROW_H = Ui.isTouch and 48 or 34
local ROW_STEP = ROW_H + 6
-- the three abilities, one line each (one scaled line named the F, E and R keys on phones and consoles too and came
-- out too small to read: full check 2026-12-21)
local HELP_SIZE = Ui.isTouch and 16 or 15
local HELP_H = 3 * (HELP_SIZE + 4)
-- (phones: the hero cards are 42 taller, so the role, the three abilities and "Locked: ..." get two or three rows at
-- 11 px or more; in one or two scaled rows they were 9-10 px on the smallest phone. Mouse and controller: 26 taller,
-- so the abilities and "Locked: ..." get two rows too; in one row they were 10-11 px on a laptop and a 720p TV)
local CARD_H = Ui.isTouch and 192 or 176
local ROWS_TOP = 106 + CARD_H + HELP_H
local ROWS_END = ROWS_TOP + #Config.StatPoints * ROW_STEP
local PANEL_H = ROWS_END + 10 + TAP + 8 + 22 + 6 + TAP + 8 + TAP + 12

local heroButton, pointDot = require(script.Parent.Menu).Add("Heroes", "Heroes", 4)

local panel = make("Frame", { Size = UDim2.fromOffset(760, math.max(600, PANEL_H)), Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.DARK, Visible = false, ZIndex = 30, Parent = root },
	{ corner(18), stroke(Color3.fromRGB(120, 200, 120), 3) })
label({ Size = UDim2.fromOffset(300, 36), Position = UDim2.fromOffset(16, 10), Text = "Heroes",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = panel })
local closeButton = button({ Size = UDim2.fromOffset(Ui.isTouch and 48 or 44, Ui.isTouch and 48 or 44), Position = UDim2.new(1, -12, 0, 8), AnchorPoint = Vector2.new(1, 0),
	Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 31, Parent = panel })

-- hero cards
local cardRow = make("Frame", { Size = UDim2.new(1, -32, 0, CARD_H), Position = UDim2.fromOffset(16, 56), BackgroundTransparency = 1,
	ZIndex = 31, Parent = panel }, { make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12) }) })
local cards = {}
for i, heroId in Config.HeroOrder do
	local hero = Config.Heroes[heroId]
	local b = make("TextButton", { Size = UDim2.fromOffset(173, CARD_H), Text = "", BackgroundColor3 = Ui.PANEL, AutoButtonColor = true,
		LayoutOrder = i, ZIndex = 32, Parent = cardRow }, { corner(12), stroke(hero.Color, 2) })
	Icons.Draw(b, Config.HeroIcons[heroId], hero.Color, { Size = UDim2.fromOffset(56, 56), Position = UDim2.fromOffset(6, 4), ZIndex = 33 })
	label({ Size = UDim2.new(1, -70, 0, 40), Position = UDim2.fromOffset(64, 10), Text = hero.Name, TextColor3 = hero.Color,
		TextWrapped = true, ZIndex = 33, Parent = b })
	local role = label({ Size = Ui.isTouch and UDim2.new(1, -12, 0, 60) or UDim2.new(1, -20, 0, 40),
		Position = UDim2.fromOffset(Ui.isTouch and 6 or 10, 54), Text = hero.Role, Font = Enum.Font.Gotham,
		TextColor3 = Ui.TEXT_DIM, TextWrapped = true, ZIndex = 33, Parent = b })
	local moves = label({ Size = Ui.isTouch and UDim2.new(1, -12, 0, 36) or UDim2.new(1, -12, 0, 38),
		Position = Ui.isTouch and UDim2.fromOffset(6, 116) or UDim2.fromOffset(6, 95),
		Text = hero.Abilities.F .. " · " .. hero.Abilities.E .. " · " .. hero.Abilities.R, Font = Enum.Font.Gotham,
		TextColor3 = Color3.new(1, 1, 1), TextWrapped = true, ZIndex = 33, Parent = b })
	local state = label({ Size = Ui.isTouch and UDim2.new(1, -12, 0, 36) or UDim2.new(1, -20, 0, 36),
		Position = Ui.isTouch and UDim2.fromOffset(6, 153) or UDim2.fromOffset(10, 134), Text = "Pick",
		TextColor3 = Ui.GOLD, TextWrapped = true, ZIndex = 33, Parent = b })
	if Ui.isTouch then
		make("UITextSizeConstraint", { MaxTextSize = 18, Parent = role })
	end
	make("UITextSizeConstraint", { MaxTextSize = Ui.isTouch and 17 or 18, Parent = moves }) -- (18: the least a 1080p TV asks)
	make("UITextSizeConstraint", { MaxTextSize = Ui.isTouch and 22 or 20, Parent = state })
	b.Activated:Connect(function()
		Ui.playSound("Click")
		local ok, reason = Remotes.SelectHero:InvokeServer(heroId)
		if not ok then
			state.Text = reason or "Not now"
		end
	end)
	cards[heroId] = { button = b, state = state }
end

local helpLabel = label({ Size = UDim2.new(1, -32, 0, HELP_H), Position = UDim2.fromOffset(16, 60 + CARD_H), Text = "",
	Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, TextScaled = false, TextSize = HELP_SIZE, LineHeight = 1.15,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 31, Parent = panel })
-- with a keyboard each line starts with its key; on a phone or with a controller with the ability's name, which is
-- what its button on screen says
local function helpText(hero)
	local f, e, r = string.match(hero.Help, "^F: (.-)%s+E: (.-)%s+R: (.+)$")
	if not f then
		return hero.Help
	end
	local keys = not Ui.isTouch and not Ui.Gamepad.active
	return (keys and "F" or hero.Abilities.F) .. ": " .. f .. "\n" .. (keys and "E" or hero.Abilities.E) .. ": " .. e
		.. "\n" .. (keys and "R" or hero.Abilities.R) .. ": " .. r
end

-- stat points
local levelLabel = label({ Size = UDim2.fromOffset(400, 28), Position = UDim2.fromOffset(16, ROWS_TOP - 34), Text = "",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = panel })
local freeLabel = label({ Size = UDim2.fromOffset(300, 28), Position = UDim2.new(1, -16, 0, ROWS_TOP - 34), AnchorPoint = Vector2.new(1, 0),
	Text = "", TextColor3 = Ui.GOLD, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 31, Parent = panel })
local rows = {}
for i, s in Config.StatPoints do
	local row = make("Frame", { Size = UDim2.new(1, -32, 0, ROW_H), Position = UDim2.fromOffset(16, ROWS_TOP + (i - 1) * ROW_STEP),
		BackgroundColor3 = Ui.PANEL, ZIndex = 31, Parent = panel }, { corner(8) })
	label({ Size = UDim2.fromOffset(140, 26), Position = UDim2.new(0, 10, 0.5, -13), Text = s.Name,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 32, Parent = row })
	local value = label({ Size = UDim2.fromOffset(420, 22), Position = UDim2.new(0, 160, 0.5, -11), Text = "",
		Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 32, Parent = row })
	local plus = button({ Size = UDim2.fromOffset(Ui.isTouch and 76 or 60, Ui.isTouch and TAP or 28), Position = UDim2.new(1, -6, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
		Text = "+1", BackgroundColor3 = Color3.fromRGB(60, 130, 60), ZIndex = 32, Parent = row })
	plus.Activated:Connect(function()
		local ok, reason = Remotes.SpendPoint:InvokeServer(s.Id)
		if not ok then
			freeLabel.Text = reason or "Can't"
		end
	end)
	rows[s.Id] = { value = value, plus = plus }
end
-- Rebirth and Ascension (for heroes at the level cap)
local rebirthLabel = label({ Size = UDim2.fromOffset(440, 24), Position = UDim2.fromOffset(16, ROWS_END + 10 + (TAP - 24) / 2), Text = "",
	Font = Enum.Font.Gotham, TextColor3 = Color3.fromRGB(255, 240, 170), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = panel })
local rebirthButton = button({ Size = UDim2.fromOffset(220, TAP), Position = UDim2.new(1, -16, 0, ROWS_END + 10), AnchorPoint = Vector2.new(1, 0),
	Text = "Rebirth", BackgroundColor3 = Color3.fromRGB(150, 120, 40), ZIndex = 31, Parent = panel })
rebirthButton.Activated:Connect(function()
	local ok, result = Remotes.Rebirth:InvokeServer()
	freeLabel.Text = ok and ("Reborn! Rebirth " .. tostring(result)) or (result or "Can't")
end)
local ascLabel = label({ Size = UDim2.new(1, -32, 0, 22), Position = UDim2.fromOffset(16, ROWS_END + 10 + TAP + 8), Text = "",
	Font = Enum.Font.Gotham, TextColor3 = Color3.fromRGB(200, 220, 255), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = panel })
local ascRow = make("Frame", { Size = UDim2.new(1, -32, 0, math.max(34, TAP)), Position = UDim2.fromOffset(16, ROWS_END + 10 + TAP + 8 + 22 + 6), BackgroundTransparency = 1,
	ZIndex = 31, Parent = panel }, { make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }) })
local ascButtons = {}
for i, perk in Config.AscensionPerks do
	local b = button({ Size = UDim2.fromOffset(176, math.max(34, TAP)), Text = "", BackgroundColor3 = Color3.fromRGB(60, 70, 120), LayoutOrder = i,
		ZIndex = 32, Parent = ascRow })
	b.Activated:Connect(function()
		local ok, reason = Remotes.SpendAscension:InvokeServer(perk.Id)
		if not ok then
			freeLabel.Text = reason or "Can't"
		end
	end)
	ascButtons[perk.Id] = b
end

local resetButton = button({ Size = UDim2.fromOffset(260, TAP), Position = UDim2.new(0.5, 0, 1, -12), AnchorPoint = Vector2.new(0.5, 1),
	Text = "Reset points", BackgroundColor3 = Color3.fromRGB(110, 60, 60), ZIndex = 31, Parent = panel })
-- phones: everything under the title scrolls (the panel is as tall as the phone)
Ui.scrollOnTouch(panel, 56)

resetButton.Activated:Connect(function()
	local ok, result = Remotes.ResetPoints:InvokeServer()
	freeLabel.Text = ok and ("Reset done (-" .. tostring(result) .. " gold)") or (result or "Can't")
end)

local function refresh()
	local heroId = player:GetAttribute("HeroId") or "Swordmaster"
	local hero = Config.Heroes[heroId] or Config.Heroes.Swordmaster
	for id, c in cards do
		local picked = id == heroId
		local info = Config.Heroes[id]
		local locked = info.UnlockWins and (player:GetAttribute("Wins") or 0) < info.UnlockWins
		c.state.Text = picked and "PLAYING" or (locked and ("Locked: " .. (info.UnlockText or "")) or "Pick")
		c.state.TextColor3 = picked and Color3.fromRGB(120, 255, 120) or (locked and Ui.TEXT_DIM or Ui.GOLD)
		c.button:FindFirstChildOfClass("UIStroke").Thickness = picked and 5 or 2
	end
	helpLabel.Text = helpText(hero)
	local level = player:GetAttribute("HeroLevel") or 1
	levelLabel.Text = hero.Name .. " level " .. level .. " · " .. (player:GetAttribute("HeroMaxHealth") or 100) .. " health"
	local free = player:GetAttribute("StatPointsFree") or 0
	freeLabel.Text = free .. " free point" .. (free == 1 and "" or "s")
	pointDot.Visible = free > 0
	for _, s in Config.StatPoints do
		local n = player:GetAttribute("Stat" .. s.Id) or 0
		rows[s.Id].value.Text = n .. " points = +" .. (n * s.Per) .. s.Text
		rows[s.Id].plus.BackgroundColor3 = free > 0 and Color3.fromRGB(60, 130, 60) or Color3.fromRGB(70, 70, 80)
	end
	resetButton.Text = level < Config.FreeStatResetBelow and "Reset points (free)"
		or ("Reset points (" .. level * Config.StatResetGoldPerLevel .. " gold)")
	local rebirths = player:GetAttribute("Rebirths") or 0
	rebirthLabel.Text = "Rebirths: " .. rebirths .. " (+" .. rebirths * Config.RebirthBonus .. "% xp and gold forever)"
	local canRebirth = level >= Config.HeroMaxLevel
	rebirthButton.Text = canRebirth and "Rebirth now!" or ("Rebirth at level " .. Config.HeroMaxLevel)
	rebirthButton.BackgroundColor3 = canRebirth and Color3.fromRGB(150, 120, 40) or Color3.fromRGB(70, 70, 80)
	local ascPoints = player:GetAttribute("AscensionPoints") or 0
	ascLabel.Text = "Ascension: " .. ascPoints .. " point(s) to spend"
		.. (canRebirth and string.format(" · next point %d/%d xp", player:GetAttribute("AscensionXp") or 0, Config.AscensionXp)
			or " · earned with xp after level " .. Config.HeroMaxLevel)
	for _, perk in Config.AscensionPerks do
		local n = player:GetAttribute("Asc" .. perk.Id) or 0
		ascButtons[perk.Id].Text = perk.Name .. " +" .. (n * perk.Per) .. "%"
	end
end
player.AttributeChanged:Connect(function(attr)
	local prefix = attr:sub(1, 3)
	if prefix == "Her" or prefix == "Sta" or prefix == "Reb" or prefix == "Asc" then
		refresh()
	end
end)
refresh()
Ui.Gamepad.OnChanged(function()
	refresh() -- (the ability lines name keys or ability names)
end)

local function toggle()
	panel.Visible = not panel.Visible
	if panel.Visible then
		Ui.pop(panel, 0.85)
		refresh()
	end
end
heroButton.Activated:Connect(toggle)
heroButton.Press.Event:Connect(toggle)
Remotes.OpenPanel.OnClientEvent:Connect(function(name)
	if Ui.anyPanelOpen() then
		return -- (a station never opens over another screen)
	end
	if name == "Heroes" and not panel.Visible then
		toggle()
	end
end)
closeButton.Activated:Connect(function()
	panel.Visible = false
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.H then
		toggle()
	elseif input.KeyCode == Enum.KeyCode.Q then
		panel.Visible = false
	end
end)

-- controllers: the highlight jumps into the panel when it opens, B closes it
Ui.Gamepad.Panel(panel, { closeButton = closeButton })
-- on touch, Roblox's thumbstick and jump button hide while it is open (its rows reach both bottom corners)
Ui.hideTouchControlsWhileOpen(panel)
