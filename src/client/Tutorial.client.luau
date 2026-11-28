-- A short first-minute guide for new players: one hint at a time and a
-- bouncing arrow showing where to go. Ends after the first wave.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local make, corner, stroke, label = Ui.make, Ui.corner, Ui.stroke, Ui.label

local player = Players.LocalPlayer
local GameState = ReplicatedStorage:WaitForChild("GameState")
local isTouch = Ui.isTouch

-- wait until we know if this player is new
local waited = 0
while player:GetAttribute("TutorialDone") == nil and waited < 20 do
	task.wait(0.5)
	waited += 0.5
end
if player:GetAttribute("TutorialDone") ~= false then
	return
end

local gui = make("ScreenGui", { Name = "TutorialHud", ResetOnSpawn = false, DisplayOrder = 5,
	ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, Parent = player:WaitForChild("PlayerGui") })
local Gamepad = Ui.Gamepad
-- the hint in the words of the device in use: a controller, a phone, or a keyboard and mouse
local function pick(pad, touch, pc)
	if Gamepad.active then
		return pad
	end
	return isTouch and touch or pc
end
local function key(keyCode)
	return Gamepad.Name(keyCode)
end
local box = make("Frame", { Size = UDim2.new(isTouch and 0.2 or 0.6, 0, 0, isTouch and 50 or 56),
	Position = isTouch and UDim2.new(0, 8, 0.42, 0) or UDim2.new(0.5, 0, 1, -150),
	AnchorPoint = isTouch and Vector2.zero or Vector2.new(0.5, 1),
	BackgroundColor3 = Ui.DARK, BackgroundTransparency = 0.1, Parent = gui }, { corner(14), stroke(Ui.GOLD, 3) })
local hint = label({ Size = UDim2.new(1, -24, 1, -12), Position = UDim2.fromOffset(12, 6), Text = "", TextWrapped = true, Parent = box })
-- with a controller the box sits higher: the HUD keeps to the TV-safe middle 90% then, so the defender cards
-- reach further up (the box lay on their tops, scripts/device_pass.py 2026-11-25)
local function placeBox()
	if not isTouch then
		box.Position = Gamepad.active and UDim2.new(0.5, 0, 0.75, 0) or UDim2.new(0.5, 0, 1, -150) -- (over the hero panel too)
	end
end
Gamepad.OnChanged(placeBox)
placeBox()
-- an open screen (Shop, Pets, Backpack...) hides the hint: it lay across the middle of the panel
-- (scripts/device_pass.py sheets, every device, 2026-11-25); it comes back when the screen closes
task.spawn(function()
	while gui.Parent do
		gui.Enabled = Gamepad.TopPanel() == nil
		task.wait(0.25)
	end
end)

-- the arrow floating over the place to go: a painted-gold arrow pointing down (a shaft and a triangle tip,
-- built from two mirrored wedges), always turned flat to the camera. The old single wedge was turned with
-- its flat side to the camera, so on the phone it read as a floating gold square (Lemp, 2026-11-28).
local ARROW_W, ARROW_TIP_H, ARROW_SHAFT_H, ARROW_DEPTH = 4.6, 3.2, 3, 0.7 -- (twice the old block each way: readable from the spawn on a phone)
local ARROW_GOLD = Color3.fromRGB(240, 190, 80)
local arrow = make("Model", { Name = "TutorialArrow", Parent = workspace })
local function arrowPart(class, size)
	return make(class, { Size = size, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		CastShadow = false, Material = Enum.Material.SmoothPlastic, Color = ARROW_GOLD, Transparency = 1, Parent = arrow })
end
-- a wedge's triangle faces are its left and right sides; its tall edge is at the back (+Z)
local tipRight = arrowPart("WedgePart", Vector3.new(ARROW_DEPTH, ARROW_TIP_H, ARROW_W / 2))
local tipLeft = arrowPart("WedgePart", Vector3.new(ARROW_DEPTH, ARROW_TIP_H, ARROW_W / 2))
local shaft = arrowPart("Part", Vector3.new(ARROW_DEPTH, ARROW_SHAFT_H, ARROW_W * 0.38))
-- flipped upside down, a wedge's tall edge sits at the front and its point at the bottom front: two of them,
-- each with that edge on the middle line, make one triangle pointing down
local TIP_RIGHT = CFrame.new(0, 0, ARROW_W / 4) * CFrame.Angles(math.pi, 0, 0)
local TIP_LEFT = CFrame.new(0, 0, -ARROW_W / 4) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.pi, 0, 0)
local SHAFT = CFrame.new(0, (ARROW_TIP_H + ARROW_SHAFT_H) / 2 - 0.05, 0)
local arrowTarget = nil

local function show(text, target)
	box.Visible = text ~= ""
	if hint.Text ~= text then
		hint.Text = text
		Ui.pop(box, 1.1)
	end
	arrowTarget = target
	for _, piece in arrow:GetChildren() do
		piece.Transparency = target and 0 or 1
	end
end

local animateArrow = RunService.RenderStepped:Connect(function()
	if arrowTarget then
		local t = os.clock()
		-- a slow bob, pointing down, its flat side turned to the camera (no spin); the tip floats 1.5 studs
		-- over the pad: low, in front of the map sign (5 studs up it sat on the sign from the spawn, phone pass 2026-11-28)
		local camera = workspace.CurrentCamera
		local toCam = camera and (camera.CFrame.Position - arrowTarget) * Vector3.new(1, 0, 1) or Vector3.zAxis
		local yaw = math.atan2(toCam.X, toCam.Z)
		local base = CFrame.new(arrowTarget + Vector3.new(0, 1.5 + ARROW_TIP_H / 2 + math.sin(t * 2.4) * 0.5, 0))
			* CFrame.Angles(0, yaw - math.pi / 2, 0) -- (local X towards the camera: the triangle faces show)
		tipRight.CFrame = base * TIP_RIGHT
		tipLeft.CFrame = base * TIP_LEFT
		shaft.CFrame = base * SHAFT
	end
end)

-- a good first spot for a Ranger: the map's designed one (MapOutline.Start: on clearly free ground beside the
-- landmark, in the first view), else next to the first bend of the path
local MapOutline = require(game:GetService("ReplicatedStorage").Shared.MapOutline)
local function goodSpot()
	local map = Config.Maps[Config.CurrentMap]
	local start = map and MapOutline.Start[map.Theme]
	if start and start.FirstSpot then
		return start.FirstSpot
	end
	local a, b = Config.Path[2], Config.Path[3]
	local dir = (b - a).Unit
	return a:Lerp(b, 0.3) + Vector3.new(-dir.Z, 0, dir.X) * 11
end

local function myTowers()
	local n = 0
	local towers = workspace:FindFirstChild("Towers")
	if towers then
		for _, t in towers:GetChildren() do
			if t:GetAttribute("Owner") == player.UserId then
				n += 1
			end
		end
	end
	return n
end

local finished = false
while not finished do
	local s = GameState:GetAttribute("State")
	local wave = GameState:GetAttribute("Wave") or 0
	if s == "Lobby" then
		local pad = workspace:FindFirstChild("Outpost") and workspace.Outpost:FindFirstChild("StartPad")
		-- (phones had no words here and only the arrow, which a new player missed: Lemp, 2026-11-28)
		local first = Config.Maps[Config.MapOrder[1]]
		local circle = first and (first.Name .. " circle") or "glowing circle"
		show(pick("Welcome, hero! Walk onto the " .. circle .. " to start a run",
			"Walk onto the " .. circle .. ", or tap Start run",
			"Welcome, hero! Walk onto the " .. circle .. " and press E to start a run"), pad and pad.Position)
	elseif s == "Break" and wave == 0 and myTowers() == 0 then
		show(pick("Press " .. key(Enum.KeyCode.ButtonX) .. " for a Ranger, walk to the arrow, then press " .. key(Enum.KeyCode.ButtonA),
			"Tap Ranger, tap by the arrow, then tap Build here",
			"Press 1 (or click Ranger), then click near the arrow to build"), goodSpot())
	elseif s == "Break" and wave == 0 then
		show(pick("Nice! Build a few more if you like, then press " .. key(Enum.KeyCode.ButtonL2) .. " to start the wave",
			"Tap Start wave when ready", "Nice! Build a few more if you like, then press Start wave now"), nil)
	elseif s == "Wave" and wave == 1 then
		show(pick("Goblins! Run to them and press " .. key(Enum.KeyCode.ButtonR2) .. " to hit them ("
			.. key(Enum.KeyCode.ButtonR1) .. " and " .. key(Enum.KeyCode.ButtonL1) .. " are big attacks)",
			"Goblins! Run to them and tap Sword to hit them",
			"Goblins! Run to them and press F to hit them (E and R are big attacks)"), nil)
	elseif (s == "Break" and wave >= 1) or s == "Won" or s == "Lost" then
		show("You've got it! Kill goblins, grab loot, upgrade gear at the Blacksmith. Have fun!", nil)
		task.wait(6)
		finished = true
	end
	task.wait(0.3)
end
Remotes.FinishTutorial:FireServer()
animateArrow:Disconnect()
arrow:Destroy()
gui:Destroy()
