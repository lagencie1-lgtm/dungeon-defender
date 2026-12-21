-- Archer shot film (test/archershot.project.json, with test/film's server rig): one Ranger placed in a run, a wave
-- started, the camera close on one archer from his bow side and from the front while he shoots, at each level.
-- Checks the shooting pose: the bow hand stays on the bow's middle grip, the string comes back to the string hand.
-- Marks "[FILM] <unix ms> archer L<level> side|front" (scripts/film.ps1 -Project test/archershot.project.json).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local cue = ReplicatedStorage.FilmCue
local player = Players.LocalPlayer

local function mark(name)
	print("[FILM]", DateTime.now().UnixTimestampMillis, name)
end
Remotes.CombatFx.OnClientEvent:Connect(function(name, _, _, kind)
	if name == "TowerShot" and kind == "Ranger" then
		mark("shot Ranger")
	end
end)
local waiting = {}
cue.OnClientEvent:Connect(function(step)
	waiting[step] = true
end)
local function ask(step, arg)
	cue:FireServer(step, arg)
end
local function await(step, limit)
	local deadline = os.clock() + (limit or 60)
	while not waiting[step] and os.clock() < deadline do
		task.wait(0.1)
	end
	waiting[step] = nil
end

player.CharacterAdded:Wait()
workspace:WaitForChild("Outpost")
task.wait(10)
mark("film start")
ask("StartRun", "CursedForest")
await("RunReady", 60)
task.wait(6)
ask("Mana")
task.wait(0.5)
local ok, spot = false, nil
for r = 6, 30, 6 do
	for k = 0, 7 do
		if not ok then
			local a = math.rad(k * 45)
			spot = Config.SpawnPoint + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			ok = Remotes.PlaceTower:InvokeServer("Ranger", spot)
		end
	end
end
mark("placed " .. tostring(ok))
task.wait(3)
local ranger
for _, t in workspace.Towers:GetChildren() do
	ranger = t
end
mark("ranger " .. tostring(ranger and ranger:GetFullName()))

local cam = workspace.CurrentCamera
local shot = nil   -- function returning the camera CFrame, every frame
RunService:BindToRenderStep("ArcherShot", Enum.RenderPriority.Last.Value + 5, function()
	if shot then
		cam.CameraType = Enum.CameraType.Scriptable
		local cf = shot()
		if cf then
			cam.CFrame = cf
		end
	end
end)

local function archerOf()
	if not ranger then
		return nil
	end
	for _, d in ranger:GetDescendants() do
		if d.Name == "Archer" and d:IsA("Model") and d:FindFirstChild("Head") then
			return d
		end
	end
	return nil
end

local function film(level)
	task.wait(2.5)
	local archer = archerOf()
	if not archer then
		mark("archer L" .. level .. " none")
		return
	end
	local _, size = archer:GetBoundingBox()
	cam.FieldOfView = 30
	-- from his bow side (his left, the target ahead), then from the front a little to the side
	for _, view in { { "side", -90 }, { "front", -25 } } do
		shot = function()
			if not archer.Parent then
				return nil
			end
			local head = archer:FindFirstChild("Head")
			if not head then
				return nil
			end
			local centre = head.Position - Vector3.new(0, size.Y * 0.2, 0)
			local face = head.CFrame.LookVector * Vector3.new(1, 0, 1)
			local dir = (CFrame.lookAt(Vector3.zero, face.Magnitude > 0 and face.Unit or Vector3.zAxis)
				* CFrame.Angles(0, math.rad(view[2]), 0)).LookVector
			return CFrame.lookAt(centre + dir * size.Y * 3.2 + Vector3.new(0, size.Y * 0.25, 0), centre)
		end
		mark("archer L" .. level .. " " .. view[1])
		task.wait(6)
	end
	shot = nil
	cam.FieldOfView = 70
end

Remotes.StartWave:FireServer()
mark("wave")
film(1)
Remotes.UpgradeTower:InvokeServer(ranger, "Volley")
film(2)
Remotes.UpgradeTower:InvokeServer(ranger, "Volley")
film(3)
RunService:UnbindFromRenderStep("ArcherShot")
cam.CameraType = Enum.CameraType.Custom
mark("film end")
