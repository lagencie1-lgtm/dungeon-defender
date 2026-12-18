-- Raid boss film client: front, side and back of each raid boss at phone size, then one of its Seals with the shield.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local cue = ReplicatedStorage:WaitForChild("RaidFilmCue")
local camera = workspace.CurrentCamera
local BOSSES = { "GoblinWarlord", "ForgeColossus", "PrismMatriarch", "TempestWyrm", "BoneTyrant" }

local function mark(name)
	print("[FILM]", DateTime.now().UnixTimestampMillis, name)
end
local got = {}
cue.OnClientEvent:Connect(function(step, a, b)
	got[step] = { a, b }
end)
local function await(step, limit)
	local deadline = os.clock() + (limit or 90)
	while not got[step] and os.clock() < deadline do
		task.wait(0.1)
	end
	local r = got[step]
	got[step] = nil
	return r and r[1], r and r[2]
end

Players.LocalPlayer.CharacterAdded:Wait()
task.wait(8) -- (the hub, and the art loading in)
cue:FireServer("StartRaid")
await("RaidReady", 120)
task.wait(4)
mark("film start")
task.wait(1)

local function hold(model, offsetOf, seconds, label)
	mark(label)
	local t0 = os.clock()
	while os.clock() - t0 < seconds and model.Parent do
		local look = model:FindFirstChild("Look") or model
		local cf, size = look:GetBoundingBox()
		local pivot = model:GetPivot()
		local flatLook = Vector3.new(pivot.LookVector.X, 0, pivot.LookVector.Z)
		flatLook = flatLook.Magnitude > 0.01 and flatLook.Unit or Vector3.new(0, 0, -1)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(cf.Position + offsetOf(flatLook, size), cf.Position)
		task.wait()
	end
end

for _, name in BOSSES do
	cue:FireServer("Boss", name)
	local boss = await("BossPlain", 40)
	if boss then
		task.wait(2.5) -- (the boss's own model and paint arrive)
		local function at(turn)
			return function(look, size)
				local d = math.max(size.X, size.Y, size.Z) * 1.7
				local dir = (CFrame.fromAxisAngle(Vector3.yAxis, math.rad(turn)) * look)
				return dir * d + Vector3.new(0, d * 0.4, 0)
			end
		end
		hold(boss, at(0), 3, name .. " front")
		hold(boss, at(90), 3, name .. " side")
		hold(boss, at(180), 3, name .. " back")
		cue:FireServer("Shield")
		local _, seal = await("BossReady", 40)
		if seal then
			hold(seal, function(look, size)
				local d = math.max(size.X, size.Y, size.Z) * 2.6
				return look * d + Vector3.new(0, d * 0.45, 0)
			end, 2.5, name .. " seal")
		end
		-- the shielded boss from above, nearer the run camera's angle
		hold(boss, function(look, size)
			local d = math.max(size.X, size.Y, size.Z) * 3
			return look * d * 0.7 + Vector3.new(0, d, 0)
		end, 3, name .. " wide")
	else
		mark(name .. " no boss")
	end
end
mark("film done")
cue:FireServer("Done")
