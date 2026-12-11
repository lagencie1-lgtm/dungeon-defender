-- A short first-minute guide for new players. It never covers the game (Lemp 2026-11-28: "doesn't block the
-- view and is still perfectly visible next to the actual play"):
--   * the words go in the "Next:" line at the top of the screen, one short line at a time (Hud reads the
--     player's TutorialHint attribute); no box in the middle, nothing dimmed, nothing to close
--   * the real button to press gets a slow gold glow around it (Roblox's own advice: point at the real thing)
--   * in the world, a gold arrow over the place to go
-- It only reacts to what the player does, never forces anything, and ends after the first wave.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local make, corner = Ui.make, Ui.corner

local player = Players.LocalPlayer
local GameState = ReplicatedStorage:WaitForChild("GameState")
local isTouch = Ui.isTouch

-- wait until we know if this player is new
local waited = 0
while player:GetAttribute("TutorialDone") == nil and waited < 20 do
	task.wait(0.5)
	waited += 0.5
end
if player:GetAttribute("TutorialDone") ~= false or ReplicatedStorage:GetAttribute("IsPlaza") == true then
	return -- (the Trading Plaza has no runs: the first run's steps wait for the Outpost)
end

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

-- the gold glow around a real button: a frame just outside the button with a gold outline that breathes slowly
-- (one at a time; it follows the button wherever the HUD moves it)
local glow = make("Frame", { Name = "TutorialGlow", BackgroundTransparency = 1, Size = UDim2.new(1, 10, 1, 10),
	Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 50, Active = false },
	{ corner(12) })
local glowStroke = make("UIStroke", { Color = Color3.fromRGB(255, 214, 110), Thickness = 5, -- (3 read as the buttons' own gold border on the phone)
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = glow })
local hud = player:WaitForChild("PlayerGui"):WaitForChild("RealmGuardiansHud", 30)
local function findButton(name)
	local b = hud and hud:FindFirstChild(name, true)
	return b and b:IsA("GuiObject") and b or nil
end
-- shown on screen: the button and every frame around it are visible
local function shown(object)
	while object and object:IsA("GuiObject") do
		if not object.Visible then
			return false
		end
		object = object.Parent
	end
	return object ~= nil
end
local function glowOn(button)
	local target = button and shown(button) and button or nil
	if glow.Parent ~= target then
		glow.Parent = target
	end
end
-- the arrow floating over the place to go: a painted-gold arrow pointing down (a shaft and a triangle tip,
-- built from two mirrored wedges), always turned flat to the camera. The old single wedge was turned with
-- its flat side to the camera, so on the phone it read as a floating gold square (Lemp, 2026-11-28).
local ARROW_W, ARROW_TIP_H, ARROW_SHAFT_H, ARROW_DEPTH = 6.4, 4.8, 4.4, 1
local ARROW_GOLD = Color3.fromRGB(232, 160, 40) -- (deeper: 240,190,80 washed out to pale butter in daylight on the phone)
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

local function show(text, target, button)
	if player:GetAttribute("TutorialHint") ~= text then
		player:SetAttribute("TutorialHint", text) -- (shown by Hud in the "Next:" line)
	end
	glowOn(button)
	arrowTarget = target
	for _, piece in arrow:GetChildren() do
		piece.Transparency = target and 0 or 1
	end
end

local animateArrow = RunService.RenderStepped:Connect(function()
	if glow.Parent then
		glowStroke.Transparency = 0.05 + 0.3 * (0.5 + 0.5 * math.sin(os.clock() * 3))
	end
	if arrowTarget then
		local t = os.clock()
		-- a slow bob, pointing down, its flat side turned to the camera (no spin); the tip floats 1.5 studs over the spot, below the map signs
		local camera = workspace.CurrentCamera
		local toCam = camera and (camera.CFrame.Position - arrowTarget) * Vector3.new(1, 0, 1) or Vector3.zAxis
		local yaw = math.atan2(toCam.X, toCam.Z)
		local base = CFrame.new(arrowTarget + Vector3.new(0, 1.5 + ARROW_TIP_H / 2 + math.sin(t * 2.4) * 0.6, 0))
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
		-- (phones had no words here and only the arrow, which a new player missed: Lemp, 2026-11-28)
		local pad = workspace:FindFirstChild("Outpost") and workspace.Outpost:FindFirstChild("StartPad")
		show(pick("walk onto the glowing circle", "walk onto the glowing circle, or tap Start run",
			"walk onto the glowing circle"), pad and pad.Position, isTouch and findButton("StartRun") or nil)
	elseif s == "Break" and wave == 0 and myTowers() == 0 then
		local confirm = findButton("ConfirmBuild")
		if confirm and shown(confirm) then
			show(pick("press " .. key(Enum.KeyCode.ButtonA) .. " to build it here", "tap Build here", "click to build it here"),
				goodSpot(), confirm)
		else
			show(pick("press " .. key(Enum.KeyCode.ButtonX) .. " for a Ranger, build it by the arrow",
				"tap Ranger, then tap by the arrow", "press 1 for a Ranger, click by the arrow"),
				goodSpot(), findButton("Tower_Ranger"))
		end
	elseif s == "Break" and wave == 0 then
		show(pick("press " .. key(Enum.KeyCode.ButtonL2) .. " to start the wave", "tap Start wave", "start the wave"),
			nil, findButton("StartWave"))
	elseif s == "Wave" and wave == 1 then
		show(pick("hit goblins: " .. key(Enum.KeyCode.ButtonR2), "run to goblins, tap Sword", "hit goblins: press F"),
			nil, isTouch and findButton("PrimaryAttack") or nil)
	elseif (s == "Break" and wave >= 1) or s == "Won" or s == "Lost" then
		show("keep the goblins away from the portal", nil, nil)
		task.wait(5)
		finished = true
	end
	task.wait(0.3)
end
Remotes.FinishTutorial:FireServer()
player:SetAttribute("TutorialHint", nil)
animateArrow:Disconnect()
arrow:Destroy()
glow:Destroy()
