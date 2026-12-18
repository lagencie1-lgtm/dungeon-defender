-- The boon pick (BoonService): after this hero helped beat a wave's Goblin Captain, two cards show in the next break,
-- tap one (controller: the highlight jumps onto the cards, A takes one, B puts them away until the next break).
-- The cards wait for the break: during a wave nothing covers the fight.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local make, corner, stroke, label, button = Ui.make, Ui.corner, Ui.stroke, Ui.label, Ui.button

local player = Players.LocalPlayer
local GameState = ReplicatedStorage:WaitForChild("GameState")
local isTouch = Ui.isTouch

local gui = make("ScreenGui", { Name = "BoonPick", ResetOnSpawn = false, DisplayOrder = 2,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui })
-- (the HUD's own layout size, so a card is as big as the HUD's buttons: Hud.client.luau)
Ui.fitRoot(gui, root, 930, 480)

local CARD_W, CARD_H = isTouch and 190 or 230, isTouch and 112 or 104
local GAP, PAD, TITLE = 10, 8, 26
local panel = make("Frame", {
	Name = "Boons",
	Size = UDim2.fromOffset(CARD_W * 2 + GAP + PAD * 2, TITLE + CARD_H + PAD * 2 + 4),
	-- phones: under the run bar, left of the Start wave / Speed stack; PC and controller: under the top-right run bar
	-- and wave buttons, above the hero (nothing over the hero, 6A)
	Position = isTouch and UDim2.new(0.5, -70, 0, 64) or UDim2.new(0.5, 0, 0, 150),
	AnchorPoint = Vector2.new(0.5, 0),
	BackgroundColor3 = Ui.DARK,
	BackgroundTransparency = 0.1,
	Visible = false,
	Parent = root,
}, { corner(12), stroke(Config.Captain.Color, 2) })
local title = label({ Size = UDim2.new(1, -PAD * 2, 0, TITLE - 4), Position = UDim2.fromOffset(PAD, 4), Text = "Pick a boon",
	TextColor3 = Config.Captain.Color, TextXAlignment = Enum.TextXAlignment.Left, Parent = panel })

local cards = {}
for i = 1, 2 do
	local b = button({ Name = "Boon" .. i, Size = UDim2.fromOffset(CARD_W, CARD_H),
		Position = UDim2.fromOffset(PAD + (i - 1) * (CARD_W + GAP), TITLE + PAD), Text = "",
		BackgroundColor3 = Color3.fromRGB(90, 70, 40), Parent = panel })
	local name = label({ Size = UDim2.new(1, -12, 0, 26), Position = UDim2.fromOffset(6, 6), Text = "",
		TextColor3 = Ui.GOLD, ZIndex = 2, Parent = b })
	local text = label({ Size = UDim2.new(1, -12, 0, isTouch and 44 or 40), Position = UDim2.fromOffset(6, 34), Text = "",
		Font = Enum.Font.GothamMedium, TextWrapped = true, ZIndex = 2, Parent = b })
	local level = label({ Size = UDim2.new(1, -12, 0, 18), Position = UDim2.new(0, 6, 1, -24), Text = "",
		Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, ZIndex = 2, Parent = b })
	cards[i] = { button = b, name = name, text = text, level = level, id = nil }
	b.Activated:Connect(function()
		local id = cards[i].id
		if id then
			panel.Visible = false -- (the server's answer brings the next pick, if one is owed)
			Remotes.PickBoon:FireServer(id)
		end
	end)
end

local putAway = false -- B (or the next wave) put the cards away until the next break

local function refresh()
	local offer = player:GetAttribute("BoonOffer")
	local inBreak = GameState:GetAttribute("State") == "Break"
	local ids = type(offer) == "string" and string.split(offer, ",") or {}
	for i, card in cards do
		local boon = ids[i] and Config.FindById(Config.Boons, ids[i])
		card.id = boon and boon.Id or nil
		card.button.Visible = boon ~= nil
		if boon then
			local have = player:GetAttribute("Boon_" .. boon.Id) or 0
			card.name.Text = boon.Name
			card.text.Text = boon.Text
			card.level.Text = "Level " .. have .. " to " .. (have + 1) .. " of " .. boon.Max
		end
	end
	local owed = player:GetAttribute("BoonPicks") or 0
	title.Text = owed > 0 and ("Pick a boon (" .. owed .. " more after this)") or "Pick a boon"
	local show = #ids > 0 and inBreak and not putAway
	if show and not panel.Visible then
		panel.Visible = true
		Ui.pop(panel, 0.9)
	elseif not show and panel.Visible then
		panel.Visible = false
	end
end

player.AttributeChanged:Connect(function(attr)
	if attr == "BoonOffer" or attr == "BoonPicks" or attr:sub(1, 5) == "Boon_" then
		refresh()
	end
end)
GameState:GetAttributeChangedSignal("State"):Connect(function()
	if GameState:GetAttribute("State") == "Break" then
		putAway = false -- a new break: the cards come back
	end
	refresh()
end)
refresh()

-- controllers: the highlight jumps onto the first card when the cards show; B puts them away until the next break
Ui.Gamepad.Panel(panel, { close = function()
	putAway = true
	panel.Visible = false
end })
