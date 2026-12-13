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
-- (2026-12-13, helm fit) the headwear measured on the head, as numbers: a test, not only a picture.
-- helm/hood: at least as wide as the head; crown: its bottom in the hair (at or below the hair's top) and at least
-- 60 % of its height above the hair, so the band shows whole
local function hairTopOf(character, top)
	local best = 0
	for _, a in character:GetChildren() do
		local h = a:IsA("Accessory") and a:FindFirstChild("Handle")
		if h and (a.AccessoryType == Enum.AccessoryType.Hair or h:FindFirstChild("HairAttachment")) and h.Transparency < 1 then
			local rel = top:ToObjectSpace(h.CFrame)
			local s = h.Size
			best = math.max(best, rel.Y + (math.abs(rel.RightVector.Y) * s.X + math.abs(rel.UpVector.Y) * s.Y
				+ math.abs(rel.LookVector.Y) * s.Z) / 2)
		end
	end
	return best
end
local failures = 0
local function measure(character, set, avatar)
	local head = character:FindFirstChild("Head")
	if not head then
		return
	end
	local att = head:FindFirstChild("HatAttachment")
	local top = att and att.WorldCFrame or head.CFrame * CFrame.new(0, head.Size.Y / 2, 0)
	local lo, hi = Vector3.one * 1e9, -Vector3.one * 1e9
	local any = false
	for _, p in character:GetChildren() do
		if p.Name == "HeroWeapon" and p:IsA("BasePart") then
			local rel = top:PointToObjectSpace(p.Position)
			-- (pieces on the head only: near its axis and above its middle)
			if math.abs(rel.X) < head.Size.X * 1.5 and math.abs(rel.Z) < head.Size.Z * 1.5 and rel.Y > -head.Size.Y * 0.6 then
				local cf = top:ToObjectSpace(p.CFrame)
				local s = p.Size / 2
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							local q = cf * Vector3.new(sx * s.X, sy * s.Y, sz * s.Z)
							lo = lo:Min(q)
							hi = hi:Max(q)
							any = true
						end
					end
				end
			end
		end
	end
	if not any then
		mark(string.format("fit %s %s no headwear FAIL", set.Id, avatar))
		failures += 1
		return
	end
	local w, ht = math.max(hi.X - lo.X, hi.Z - lo.Z), hi.Y - lo.Y
	local hair = hairTopOf(character, top)
	local ok
	if set.Helm == "Crown" then
		ok = lo.Y <= hair + 0.02 and (hi.Y - hair) >= 0.6 * ht
	else
		ok = w >= head.Size.X * 0.98
	end
	if not ok then
		failures += 1
	end
	mark(string.format("fit %s %s %s head %.2fx%.2f piece %.2fx%.2f bottom %.2f top %.2f hair %.2f %s", set.Id, avatar,
		set.Helm, head.Size.X, head.Size.Y, w, ht, lo.Y, hi.Y, hair, ok and "PASS" or "FAIL"))
end

for _, avatar in { "own", "bighead", "longhair", "bald" } do
ask("Avatar", avatar)
await("AvatarReady", 30)
task.wait(2)
for _, set in GearLooks.Sets do
	ask("Showcase", set.Id)
	await("ShowcaseReady", 15)
	task.wait(2.5) -- (the set's models stream in)
	local character = player.Character or player.CharacterAdded:Wait()
	local root = character:WaitForChild("HumanoidRootPart")
	local head = character:WaitForChild("Head")
	measure(character, set, avatar)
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
	mark("set " .. set.Id .. " " .. avatar .. " full")
	hold(CFrame.lookAt(root.Position + dir * 8 + Vector3.new(0, 2, 0), root.Position + Vector3.new(0, 0.6, 0)), 1.5)
	mark("set " .. set.Id .. " " .. avatar .. " close")
	local h = head.Position
	-- (framed on the top of the head, so a crown on tall hair stays in the picture; the same camera distance for every
	-- avatar, so the 1.4x head shows bigger on the sheet: PR 33 review, the scaled distance made it look the same)
	local s = head.Size.Y / 1.2
	hold(CFrame.lookAt(h + (dir + side * 0.45).Unit * 5.6 + Vector3.new(0, 1.1, 0), h + Vector3.new(0, 0.35 * s, 0)), 1.5)
end
end
mark(string.format("helm fit %d failures %s", failures, failures == 0 and "PASS" or "FAIL"))
cam.CameraType = Enum.CameraType.Custom
mark("film end")
task.wait(1)
ask("Done")
