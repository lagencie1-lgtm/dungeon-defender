-- Film rig client for the log traps (local, untracked)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local cue = ReplicatedStorage.FilmCue
local player = Players.LocalPlayer

local function mark(name)
	print("[FILM]", DateTime.now().UnixTimestampMillis, name)
end
local waiting = {}
cue.OnClientEvent:Connect(function(step)
	waiting[step] = true
end)
local function await(step, limit)
	local deadline = os.clock() + (limit or 60)
	while not waiting[step] and os.clock() < deadline do
		task.wait(0.1)
	end
	waiting[step] = nil
end

local character = player.Character or player.CharacterAdded:Wait()
character:WaitForChild("HumanoidRootPart")
workspace:WaitForChild("Outpost")
task.wait(12)
mark("film start")
cue:FireServer("StartRun")
await("RunReady", 60)
task.wait(6) -- the map's art streams in
local cam = workspace.CurrentCamera
local RunService = game:GetService("RunService")
local pinned = nil
RunService:BindToRenderStep("LogFilmCam", Enum.RenderPriority.Last.Value + 10, function()
	if pinned then
		workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
		workspace.CurrentCamera.CFrame = pinned
	end
end)
-- 1 the start view: the player's own follow camera, then a framed look at the keep hill with both logs
mark("start player view")
task.wait(3)
local hill = Vector3.new(-6, 4, -17)
pinned = CFrame.lookAt(hill + Vector3.new(0, 26, 30), hill)
task.wait(1)
mark("shot start view")
task.wait(2)
-- 2 goblins on the road west of the hill, the hero cuts the west rope
cue:FireServer("Goblins")
await("GoblinsReady", 20)
local road = Vector3.new(-22, 1, -17)
pinned = CFrame.lookAt(road + Vector3.new(8, 22, 26), road)
task.wait(2)
mark("roll begin")
cue:FireServer("Cut")
for i = 1, 30 do
	task.wait(0.1)
	mark("roll t" .. i)
end
-- 3 the empty rack before the reload
pinned = CFrame.lookAt(hill + Vector3.new(-4, 14, 18), Vector3.new(-12.6, 4, -17))
task.wait(1.5)
mark("shot empty rack")
task.wait(2)
mark("film end")
cue:FireServer("Done")
