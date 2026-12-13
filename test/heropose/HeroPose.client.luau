-- Hero pose capture (test/heropose, driven by scripts/hero_pose.py): a real run as the Swordmaster, the animation
-- clock stepped by hand (HeroAnim's HeroAnimClock), so every 1/30 s of the sword combo is held still for a
-- screenshot. Prints "[HEROPOSE] SHOT <name> <box>" when a frame is ready (the hero's screen box, 0-1 of the view)
-- and "[HEROPOSE] MEASURE ..." lines: foot slide, contact time, joint angles.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local HeroMoves = require(ReplicatedStorage.Shared.HeroMoves)
local cue = ReplicatedStorage.AnimCue
local marker = ReplicatedStorage:WaitForChild("HeroPoseTest")
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local HOLD = marker:GetAttribute("Hold") or 1.6 -- seconds each frame is held for its screenshot
local FPS = 30
local function say(...)
	print("[HEROPOSE]", ...)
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
character:WaitForChild("Humanoid")
workspace:WaitForChild("Outpost")
task.wait(10)
say("start")
local heroId = marker:GetAttribute("Hero")
if heroId and heroId ~= "" then
	cue:FireServer("Hero", heroId) -- (the server opens the hero: gives the wins)
	task.wait(2)
	-- (picked the way the hero menu does it: the test server cannot call the remote's own handler, 2026-12-13)
	local Remotes = require(game:GetService("ReplicatedStorage").Shared.Remotes)
	local ok, why = Remotes.SelectHero:InvokeServer(heroId)
	say("HERO " .. heroId .. " " .. tostring(ok) .. " " .. tostring(why) .. " now " .. tostring(player:GetAttribute("HeroId")))
	task.wait(3)
end
cue:FireServer("StartRun", "CursedForest", "nowaves")
await("RunReady", 60)
character = player.Character
task.wait(8) -- the sword and the look load
local root = character:WaitForChild("HumanoidRootPart")
-- face along the path on open ground
local pts = Config.Path
local dir = pts[#pts - 1] - pts[#pts]
root.CFrame = CFrame.lookAt(root.Position, root.Position + Vector3.new(dir.X, 0, dir.Z))
task.wait(1)
root.Anchored = true -- the hero stands still: the camera does not drift between frames

-- the rig as numbers (scripts/hero_rig.py builds the same body in Blender to key clips on): every joint's parts and
-- frames, every part's size and colour, the weapon's parts relative to their hand. RigOnly: stop after that.
do
	local Http = game:GetService("HttpService")
	local function cf(c)
		return { c:GetComponents() }
	end
	for _, d in character:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			say("RIG " .. Http:JSONEncode({ kind = "joint", name = d.Name, p0 = d.Part0.Name, p1 = d.Part1.Name,
				c0 = cf(d.C0), c1 = cf(d.C1) }))
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			say("RIG " .. Http:JSONEncode({ kind = "joint", name = d.Name, p0 = d.Attachment0.Parent.Name,
				p1 = d.Attachment1.Parent.Name, c0 = cf(d.Attachment0.CFrame), c1 = cf(d.Attachment1.CFrame) }))
		end
	end
	for _, d in character:GetChildren() do
		if d:IsA("BasePart") then
			local c = d.Color
			local entry = { kind = "part", name = d.Name, size = { d.Size.X, d.Size.Y, d.Size.Z },
				color = { c.R, c.G, c.B }, cf = cf(root.CFrame:ToObjectSpace(d.CFrame)),
				shape = d:IsA("Part") and d.Shape.Name or d.ClassName }
			say("RIG " .. Http:JSONEncode(entry))
		end
	end
	if marker:GetAttribute("RigOnly") then
		say("DONE")
		cue:FireServer("Done")
		return
	end
end

local H
while not H do
	H = _G.HeroAnimTest
	task.wait(0.1)
end

local function hideHud(on)
	-- (the tutorial's guide arrow stands over the hero)
	local arrow = workspace:FindFirstChild("TutorialArrow")
	if arrow then
		arrow:Destroy()
	end
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") then
			if on then
				if g.Enabled then
					g:SetAttribute("HeroPoseHidden", true)
					g.Enabled = false
				end
			elseif g:GetAttribute("HeroPoseHidden") then
				g.Enabled = true
				g:SetAttribute("HeroPoseHidden", nil)
			end
		end
	end
end

-- the hero on screen: the corners of every part (sword included), as 0-1 of the view
local function box()
	local vs = camera.ViewportSize
	local x0, y0, x1, y1 = 1, 1, 0, 0
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and d.Name ~= "HumanoidRootPart" then
			local cf, s = d.CFrame, d.Size / 2
			for _, x in { -1, 1 } do
				for _, y in { -1, 1 } do
					for _, z in { -1, 1 } do
						local p = camera:WorldToViewportPoint(cf * Vector3.new(s.X * x, s.Y * y, s.Z * z))
						x0, y0 = math.min(x0, p.X / vs.X), math.min(y0, p.Y / vs.Y)
						x1, y1 = math.max(x1, p.X / vs.X), math.max(y1, p.Y / vs.Y)
					end
				end
			end
		end
	end
	return string.format("%.4f %.4f %.4f %.4f", x0, y0, x1, y1)
end

-- calibration: a magenta screen for a moment, so the capture script finds the game view inside the Studio window
do
	local g = Instance.new("ScreenGui")
	g.IgnoreGuiInset = true
	g.DisplayOrder = 1000
	g.Name = "HeroPoseCalib"
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.fromRGB(255, 0, 255)
	f.BorderSizePixel = 0
	f.Parent = g
	g.Parent = player.PlayerGui
	task.wait(0.5)
	say("CALIB", camera.ViewportSize.X, camera.ViewportSize.Y)
	task.wait(HOLD + 5) -- (the capture script maximises the Studio window first)
	g:Destroy()
end

-- camera views
local view = nil
RunService:BindToRenderStep("HeroPoseCam", Enum.RenderPriority.Camera.Value + 1, function()
	if view then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = view(root.CFrame)
	end
end)
local VIEWS = {
	-- the game's own camera, as the player sees it
	{ name = "game", fn = nil },
	-- from the front right at 45 degrees, chest high (a pure side view hides the cuts across the body)
	{ name = "front", fn = function(cf)
		local at = cf.Position + Vector3.new(0, 0.4, 0)
		return CFrame.lookAt(at + (cf.LookVector + cf.RightVector).Unit * 8.5 + Vector3.new(0, 1, 0), at)
	end },
}

-- the combo as a player mashes it: a press every 16 frames (0.53 s; the attack cooldown is 0.5 s)
-- the moves and when each is pressed (frames at 30 fps): marker attribute Moves = "name:frame,name:frame,..."
-- (default: the Swordmaster's combo as a player mashes it, a press every 16 frames = 0.53 s; the cooldown is 0.5 s)
local COMBO, START = {}, {}
for item in string.gmatch(marker:GetAttribute("Moves") or "slashRight:0,slashLeft:16,chop:32", "[^,]+") do
	local name, frame = string.match(item, "(%w+):(%d+)")
	table.insert(COMBO, name)
	table.insert(START, tonumber(frame))
end
local TAIL = 26 -- frames after the last press (the last move's recovery)

local function stepTo(t)
	workspace:SetAttribute("HeroAnimClock", t)
	RunService.Stepped:Wait()
	RunService.Stepped:Wait()
	RunService.RenderStepped:Wait()
end

local function part(name)
	return character:FindFirstChild(name)
end
local function footBottom(foot)
	local p = part(foot)
	return p and (p.CFrame * Vector3.new(0, -p.Size.Y / 2, 0))
end
-- the sword's tip: the corner of the weapon's parts farthest from the right hand
local function swordTip()
	local hand = part("RightHand")
	if not hand then
		return nil
	end
	local best, far = nil, -1
	-- (HeroService names every part of the held weapon "HeroWeapon", welded to the hand)
	for _, d in character:GetChildren() do
		if d:IsA("BasePart") and d.Name == "HeroWeapon" then
			local cf, s = d.CFrame, d.Size / 2
			for _, x in { -1, 1 } do
				for _, y in { -1, 1 } do
					for _, z in { -1, 1 } do
						local p = cf * Vector3.new(s.X * x, s.Y * y, s.Z * z)
						local dist = (p - hand.Position).Magnitude
						if dist > far then
							best, far = p, dist
						end
					end
				end
			end
		end
	end
	return best
end

-- one pass of the combo; shoot = take screenshots (else measure at fine steps)
local function combo(viewName, shoot, fps)
	stepTo(H.clock())
	local t0 = H.clock() + 0.001
	local total = (START[#START] + TAIL) * fps / FPS
	local track = {}
	for k = 0, math.floor(total) do
		local t = t0 + k / fps
		stepTo(t)
		local move = 1
		for m, f in START do
			if k == f * fps / FPS then
				H.play(character, COMBO[m])
				stepTo(t)
			end
			if k >= f * fps / FPS then
				move = m
			end
		end
		local local_ = k / fps - START[move] / FPS
		local st = H.state and H.state(character)
		if not shoot and k % 8 == 0 and st then
			local lf, rf = footBottom("LeftFoot"), footBottom("RightFoot")
			say("FEET", string.format("%.3f ik %.2f plant %s L %.3f %.3f %.3f R %.3f %.3f %.3f", k / fps, st.ik or -1,
				tostring(st.plant ~= nil), lf.X, lf.Y, lf.Z, rf.X, rf.Y, rf.Z))
		end
		table.insert(track, { t = k / fps, move = move, lt = local_, lf = footBottom("LeftFoot"), rf = footBottom("RightFoot"),
			tip = swordTip(), hand = part("RightHand") and part("RightHand").Position,
			lgrip = part("LeftHand") and part("LeftHand").CFrame * Vector3.new(0, -part("LeftHand").Size.Y / 2, 0),
			-- the string hand's grip point against the point HeroAnim pulls the string to (0 = the hand holds the string)
			-- (only at full draw: early in the draw the arm cannot reach across to the bow)
			draw = st and st.drawn and st.drawn.full and part("RightHand")
				and ((part("RightHand").CFrame * Vector3.new(0, -part("RightHand").Size.Y / 2, 0)) - st.drawn.target).Magnitude })
		if shoot then
			hideHud(true)
			say("SHOT", string.format("%s_f%02d_%s_%.3f", viewName, k, COMBO[move], local_), box())
			task.wait(HOLD)
		end
	end
	return track
end

local function measure(track)
	for m, name in COMBO do
		local first
		local slide, lift, peak, peakAt, contact = 0, 0, 0, 0, nil
		local slideAt = "-"
		local last
		-- a foot may move only while it is in the air (a keyed step): it slides when it moves on the ground. Each
		-- foot's ground is its lowest point in the move; a run on the ground is measured from where it touched down.
		local function inMove(f)
			-- (the first move's first 0.12 s are the step out into the stance: a lifted step, not a slide)
			return f.move == m and (m > 1 or f.lt >= (HeroMoves.PlantStep and HeroMoves.PlantStep.Time or 0.1) + 0.02)
		end
		local ground, down = {}, {}
		for _, f in track do
			if inMove(f) then
				for _, side in { "lf", "rf" } do
					if f[side] then
						ground[side] = math.min(ground[side] or math.huge, f[side].Y)
					end
				end
			end
		end
		for _, f in track do
			if inMove(f) then
				first = first or f
				for _, side in { "lf", "rf" } do
					if f[side] and first[side] then
						lift = math.max(lift, math.abs(f[side].Y - first[side].Y))
						if f[side].Y - ground[side] < 0.03 then
							down[side] = down[side] or f[side]
							local d = f[side] - down[side]
							local h = Vector3.new(d.X, 0, d.Z).Magnitude
							if h > slide then
								slide, slideAt = h, string.format("%s %.3f", side, f.lt)
							end
						else
							down[side] = nil
						end
					end
				end
				if last and f.tip and last.tip then
					local v = (f.tip - last.tip).Magnitude / (f.t - last.t)
					if v > peak then
						peak, peakAt = v, f.lt
					elseif not contact and peak > 0 and v < peak * 0.25 and f.lt > peakAt then
						contact = last.lt
					end
				end
				last = f
			end
		end
		say("MEASURE", name, string.format("footslide %.3f footlift %.3f tipspeedpeak %.1f at %.3f contact %.3f slideat %s",
			slide, lift, peak, peakAt, contact or -1, slideAt))
	end
end

for _, v in VIEWS do
	view = v.fn
	if not view then
		camera.CameraType = Enum.CameraType.Custom
	end
	workspace:SetAttribute("HeroAnimClock", nil)
	task.wait(4.5) -- the ready stance from the last take eases out
	combo(v.name, true, FPS)
end
-- the measured pass: fine steps, no screenshots
view = VIEWS[2].fn
workspace:SetAttribute("HeroAnimClock", nil)
task.wait(4.5)
local track = combo("measure", false, 240)
measure(track)
-- the tip's path for the arc picture and the contact time: every 1/120 s, side view coordinates (forward, up) relative to the root
for i = 1, #track, 2 do
	local f = track[i]
	if f.tip then
		local rel = root.CFrame:PointToObjectSpace(f.tip)
		say("TIP", string.format("%.4f %d %.3f %.3f %.3f", f.t, f.move, -rel.Z, rel.Y, rel.X))
	end
	-- the bow hand and the string hand (forward, up, right of the root), for the arrow's start point
	if f.lgrip then
		local l = root.CFrame:PointToObjectSpace(f.lgrip)
		say("GEAR", string.format("%.4f %d %.3f %.3f %.3f %s", f.t, f.move, -l.Z, l.Y, l.X,
			f.draw and string.format("%.3f", f.draw) or "-"))
	end
end
workspace:SetAttribute("HeroAnimClock", nil)
hideHud(false)
say("DONE")
cue:FireServer("Done")
