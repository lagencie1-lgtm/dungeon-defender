-- A short first-minute guide for new players. It never covers the game (Lemp 2026-11-28: "doesn't block the
-- view and is still perfectly visible next to the actual play"):
--   * the words go in the "Next:" line at the top of the screen, one short line at a time (Hud reads the
--     player's TutorialHint attribute); no box in the middle, nothing dimmed, nothing to close
--   * the real button to press gets a slow gold glow around it (Roblox's own advice: point at the real thing)
--   * in the world, a gold arrow over the place to go
-- It only reacts to what the player does, never forces anything. After the first wave it teaches the upgrade (blind
-- check 2026-12-18: the guide stopped after wave 1 and never showed upgrading): tap your defender, then Upgrade. It
-- ends once a defender is upgraded, or after wave UPGRADE_UNTIL_WAVE starts without one (no nagging).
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
-- (full check 2026-12-21: at 6.4 wide and 9 tall, plain flat gold, it read as "a big flat untextured block" beside
-- the hero and lay on the map signs in the Outpost. Now about two thirds of that, with a dark ink rim behind it like
-- the painted icons' rim, so it reads as a drawn marker)
local ARROW_W, ARROW_TIP_H, ARROW_SHAFT_H, ARROW_DEPTH = 4.4, 3.3, 3, 0.6
local RIM = 0.32 -- the ink rim's width around the gold, studs
local ARROW_GOLD = Color3.fromRGB(232, 160, 40) -- (deeper: 240,190,80 washed out to pale butter in daylight on the phone)
local ARROW_INK = Color3.fromRGB(70, 40, 18)
local arrow = make("Model", { Name = "TutorialArrow", Parent = workspace })
local function arrowPart(class, size, color)
	return make(class, { Size = size, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		CastShadow = false, Material = Enum.Material.SmoothPlastic, Color = color or ARROW_GOLD, Transparency = 1, Parent = arrow })
end
-- a wedge's triangle faces are its left and right sides; its tall edge is at the back (+Z)
local tipRight = arrowPart("WedgePart", Vector3.new(ARROW_DEPTH, ARROW_TIP_H, ARROW_W / 2))
local tipLeft = arrowPart("WedgePart", Vector3.new(ARROW_DEPTH, ARROW_TIP_H, ARROW_W / 2))
local shaft = arrowPart("Part", Vector3.new(ARROW_DEPTH, ARROW_SHAFT_H, ARROW_W * 0.38))
-- the rim: the same three pieces a little bigger, in ink, just behind the gold (seen from the camera)
local rimRight = arrowPart("WedgePart", Vector3.new(ARROW_DEPTH, ARROW_TIP_H + RIM * 2.4, ARROW_W / 2 + RIM * 1.2), ARROW_INK)
local rimLeft = arrowPart("WedgePart", Vector3.new(ARROW_DEPTH, ARROW_TIP_H + RIM * 2.4, ARROW_W / 2 + RIM * 1.2), ARROW_INK)
local rimShaft = arrowPart("Part", Vector3.new(ARROW_DEPTH, ARROW_SHAFT_H + RIM * 2, ARROW_W * 0.38 + RIM * 2), ARROW_INK)
-- flipped upside down, a wedge's tall edge sits at the front and its point at the bottom front: two of them,
-- each with that edge on the middle line, make one triangle pointing down
local TIP_RIGHT = CFrame.new(0, 0, ARROW_W / 4) * CFrame.Angles(math.pi, 0, 0)
local TIP_LEFT = CFrame.new(0, 0, -ARROW_W / 4) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.pi, 0, 0)
local SHAFT = CFrame.new(0, (ARROW_TIP_H + ARROW_SHAFT_H) / 2 - 0.05, 0)
-- (local X points at the camera: the rim sits 0.25 behind the gold, its tip a little lower so the ink shows under the point)
local RIM_RIGHT = CFrame.new(-0.25, -RIM * 0.5, ARROW_W / 4 + RIM * 0.6) * CFrame.Angles(math.pi, 0, 0)
local RIM_LEFT = CFrame.new(-0.25, -RIM * 0.5, -ARROW_W / 4 - RIM * 0.6) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.pi, 0, 0)
local RIM_SHAFT = CFrame.new(-0.25, (ARROW_TIP_H + ARROW_SHAFT_H) / 2 - 0.05, 0)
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
		rimRight.CFrame = base * RIM_RIGHT
		rimLeft.CFrame = base * RIM_LEFT
		rimShaft.CFrame = base * RIM_SHAFT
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

-- the upgrade lesson: how long it waits for the player's first upgrade (waves), and the player's defenders
local UPGRADE_UNTIL_WAVE = 4
local function myTowerList()
	local list = {}
	local towers = workspace:FindFirstChild("Towers")
	if towers then
		for _, t in towers:GetChildren() do
			if t:GetAttribute("Owner") == player.UserId then
				table.insert(list, t)
			end
		end
	end
	return list
end
-- a defender of the player's that can still go up a level (the first one built), its next level's cost, and if
-- any of the player's defenders is already upgraded
local function upgradeTarget()
	local upgraded, target, cost = false, nil, nil
	for _, t in myTowerList() do
		local level = t:GetAttribute("Level") or 1
		if level >= 2 then
			upgraded = true
		end
		local info = Config.Towers[t:GetAttribute("TowerType") or t.Name]
		local nextLevel = info and info.Levels and info.Levels[level + 1]
		if nextLevel and not target and not t:GetAttribute("Broken") then
			target, cost = t, nextLevel.Cost
		end
	end
	return target, cost, upgraded
end
-- just over the defender's head (the arrow's tip floats 1.5 studs above this)
local function towerSpot(t)
	local ok, box, size = pcall(t.GetBoundingBox, t)
	return ok and box.Position + Vector3.new(0, size.Y / 2, 0) or nil
end

local finished = false
local upgradeStep = false -- (from the first break after wave 1 until a defender is upgraded)
while not finished do
	local s = GameState:GetAttribute("State")
	local wave = GameState:GetAttribute("Wave") or 0
	if s == "Lobby" and not upgradeStep then
		-- (phones had no words here and only the arrow, which a new player missed: Lemp, 2026-11-28)
		local pad = workspace:FindFirstChild("Outpost") and workspace.Outpost:FindFirstChild("StartPad")
		show(pick("walk onto the glowing circle", "walk onto the glowing circle, or tap Start run",
			"walk onto the glowing circle"), pad and pad.Position, isTouch and findButton("StartRun") or nil)
	elseif s == "Break" and wave == 0 and myTowers() == 0 then
		local confirm = findButton("ConfirmBuild")
		if confirm and shown(confirm) and confirm:GetAttribute("Blocked") then
			-- (the preview stands on a spot that is not free, a controller's first one is wherever the hero looks:
			-- the line said "build it here" under a red "A wall is in the way", blind re-check 2026-12-22)
			show(pick("walk to the arrow", "tap by the arrow", "move it to the arrow"), goodSpot(), nil)
		elseif confirm and shown(confirm) then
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
	elseif s == "Won" or s == "Lost" or s == "Lobby" then
		finished = true
	elseif (s == "Break" and wave >= 1) or (upgradeStep and s == "Wave") then
		upgradeStep = true
		local target, cost, upgraded = upgradeTarget()
		if upgraded or not target or wave >= UPGRADE_UNTIL_WAVE then
			show(upgraded and "upgraded! Keep the goblins away from the portal" or "keep the goblins away from the portal", nil, nil)
			task.wait(5)
			finished = true
		else
			local upgradeButton = findButton("Upgrade")
			local mana = GameState:GetAttribute("Gold") or 0
			if upgradeButton and shown(upgradeButton) then
				if mana >= cost then
					show(pick("press " .. key(Enum.KeyCode.ButtonA) .. " on Upgrade: it hits harder", "tap Upgrade: it hits harder",
						"click Upgrade: it hits harder"), nil, upgradeButton)
				else
					show("Upgrade costs " .. cost .. " mana: beat goblins for more", nil, nil)
				end
			elseif mana >= cost then
				show(pick("walk to your defender, press " .. key(Enum.KeyCode.ButtonY) .. " to upgrade it",
					"tap your defender to upgrade it", "click your defender to upgrade it"), towerSpot(target), nil)
			else
				show("upgrade a defender at " .. cost .. " mana", nil, nil)
			end
		end
	end
	task.wait(0.3)
end
Remotes.FinishTutorial:FireServer()
player:SetAttribute("TutorialHint", nil)
animateArrow:Disconnect()
arrow:Destroy()
glow:Destroy()
