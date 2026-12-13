-- Sets film (test/setsfilm.project.json, with test/film's server rig): the hero in each of the 8 faction sets, a
-- whole-body front shot and a phone close-up of the head and shoulders, so helm size and set looks can be judged.
-- Marks "[FILM] <unix ms> set <Id> full|close" cut the clip (scripts/film.ps1 -Project test/setsfilm.project.json).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GearLooks = require(ReplicatedStorage.Shared.GearLooks)
local cue = ReplicatedStorage.FilmCue
local player = Players.LocalPlayer

local function mark(name)
	print("[FILM]", DateTime.now().UnixTimestampMillis, name)
end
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

local _ = player.Character or player.CharacterAdded:Wait()
workspace:WaitForChild("Outpost")
task.wait(12) -- art streams in; ffmpeg starts on the "film start" mark
mark("film start")
local cam = workspace.CurrentCamera
local function hold(cf, seconds)
	local untilT = os.clock() + seconds
	while os.clock() < untilT do   -- (held every frame: a respawn can take the camera back)
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = cf
		RunService.RenderStepped:Wait()
	end
end
for _, set in GearLooks.Sets do
	ask("Showcase", set.Id)
	await("ShowcaseReady", 15)
	task.wait(3) -- (the set's models stream in)
	local character = player.Character or player.CharacterAdded:Wait()
	local root = character:WaitForChild("HumanoidRootPart")
	local head = character:WaitForChild("Head")
	-- (from the open side: the first of 8 directions with nothing in the way for 10 studs, turning the hero to it)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	local dir = root.CFrame.LookVector
	for i = 0, 7 do
		local d = (root.CFrame * CFrame.Angles(0, i * math.pi / 4, 0)).LookVector
		if not workspace:Raycast(root.Position + Vector3.new(0, 2, 0), d * 10, params) then
			dir = d
			break
		end
	end
	root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)
	task.wait(0.5)
	local side = Vector3.new(-dir.Z, 0, dir.X)
	mark("set " .. set.Id .. " full")
	hold(CFrame.lookAt(root.Position + dir * 8 + Vector3.new(0, 2, 0), root.Position + Vector3.new(0, 0.6, 0)), 2)
	mark("set " .. set.Id .. " close")
	local h = head.Position
	hold(CFrame.lookAt(h + (dir + side * 0.45).Unit * 4.2 + Vector3.new(0, 0.6, 0), h - Vector3.new(0, 0.5, 0)), 2)
end
cam.CameraType = Enum.CameraType.Custom
mark("film end")
task.wait(1)
ask("Done")
