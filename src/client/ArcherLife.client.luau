-- The Ranger's archers come alive (coordinator 2026-11-23: "it turns toward the target, draws and releases on each
-- shot, idle breathing; level 3's two archers do not mirror each other"). The server places each archer (its own
-- painted model "ranger_archer": Head, Body, ArmL, ArmR, Bow, Quiver) and, on every shot, sets AimX/AimZ and counts
-- Shots up. Here, on the client only: the archer turns (spring) to face the target, raises the bow arm and draws with
-- the other arm, lets go (a small kick back), and lowers the bow again a while after the last shot; between shots he
-- breathes. Springs, no linear tweens (6A). Nothing here changes the game; it is how it looks.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
-- (2026-11-27, shot polish round 3: he lets go at the shot's wind-up, Config.TowerShots.Ranger.WindUp, when TowerLife's
-- arrow leaves: the bow is drawn within about 0.1 s and the drawn pose is held until then)
local RELEASE = Config.TowerShots.Ranger.WindUp

local archers = {} -- [model] = state

-- (Lemp 2026-12-13: "ranger is holding the bow on the curvey wood, this need to be fixed") The Tripo archer in parts
-- (art/tripo/ranger_archer/bow_grip.py) carries a bow that is the same above and below its straight grip, and small
-- hidden marker parts: Grip (the middle of the bow fist), TipTop/TipBottom (where the string ties on) and HandR (the
-- string fist). With them the bow turns about the grip, so the hand stays on the grip, and the string is drawn back to
-- the string hand (two strands) until the release. Its drawn pose (Roblox degrees, at d = 1) was fitted to his
-- proportions in bow_grip.py (grip_pose.json); an archer without the markers keeps the earlier pose.
local MARKERS = { Grip = true, TipTop = true, TipBottom = true, HandR = true }
local GRIP_POSE = {
	ArmL = { 83, -3, 30 },    -- the bow arm up to shoulder height, ahead and a little inwards
	Bow = { -84, -24, 0 },    -- the bow upright across the shot, string towards him
	ArmR = { 102, 11, -45 },  -- the string hand up beside his face
}
local strings = Instance.new("Folder")
strings.Name = "ArcherStrings"
strings.Parent = workspace

local function strand()
	local p = Instance.new("Part")
	p.Name = "Strand"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = strings
	return p
end

local function stretch(p, a, b, thick)
	local len = (b - a).Magnitude
	p.Size = Vector3.new(thick, thick, math.max(len, 0.01))
	p.CFrame = CFrame.lookAt((a + b) / 2, b + Vector3.new(1e-4, 0, 0))
end

local function setup(archer)
	if not archer:IsA("Model") then
		return
	end
	local old = archers[archer]
	if old and old.count >= #archer:GetChildren() then
		return
	end
	local pivot = archer:GetPivot()
	local box, size = archer:GetBoundingBox()
	local feet = pivot:PointToObjectSpace(box.Position - Vector3.new(0, size.Y / 2, 0))
	local parts = {}
	for _, p in archer:GetChildren() do
		if p:IsA("BasePart") then
			parts[p.Name] = { part = p, rel = pivot:ToObjectSpace(p.CFrame), size = p.Size }
		end
	end
	local function shoulder(name)
		local info = parts[name]
		if not info then
			return Vector3.zero
		end
		-- the top of the arm, a little inside it: where it turns
		return info.rel.Position + Vector3.new(0, info.size.Y * 0.42, 0)
	end
	if old and old.strands then
		for _, p in old.strands do
			p:Destroy()
		end
	end
	local grip, strands = nil, nil
	if parts.Grip and parts.TipTop and parts.TipBottom and parts.HandR and parts.String then
		grip = {
			at = parts.Grip.rel.Position,
			top = parts.TipTop.rel.Position,
			bottom = parts.TipBottom.rel.Position,
			hand = parts.HandR.rel.Position,
		}
		for name in MARKERS do
			parts[name].part.Transparency = 1
		end
		-- the bow's own straight string stays for still pictures; here two strands take its place
		parts.String.part.Transparency = 1
		strands = { strand(), strand() }
		for _, p in strands do
			p.Color = parts.String.part.Color
		end
	end
	archers[archer] = {
		grip = grip,
		strands = strands,
		model = archer,
		count = #archer:GetChildren(),
		pivot = pivot,
		feet = feet,
		height = size.Y,
		parts = parts,
		shoulderL = shoulder("ArmL"),
		shoulderR = shoulder("ArmR"),
		yaw = 0, yawVel = 0,
		draw = 0, drawVel = 0,
		kick = 0, kickVel = 0,
		shots = archer:GetAttribute("Shots") or 0,
		lastShot = -10,
		phase = archer:GetAttribute("Phase") or math.random() * 6,
		baseYaw = math.rad(archer:GetAttribute("Yaw") or 0),
	}
end

local function watch(folder)
	for _, d in folder:GetDescendants() do
		if d.Name == "Archer" then
			setup(d)
		end
	end
	folder.DescendantAdded:Connect(function(d)
		if d.Name == "Archer" then
			task.defer(setup, d)
		elseif d.Parent and d.Parent.Name == "Archer" and d:IsA("BasePart") then
			task.defer(setup, d.Parent)   -- a part that arrived late: capture the archer again
		end
	end)
end

-- (the Towers folder is made again for every map and run: watch each new one)
local watched = {}
local function maybeWatch(child)
	if child.Name == "Towers" and not watched[child] then
		watched[child] = true
		watch(child)
	end
end
for _, child in workspace:GetChildren() do
	maybeWatch(child)
end
workspace.ChildAdded:Connect(maybeWatch)

-- a damped spring step (stiffness k, damping c) toward `goal`
local function spring(x, v, goal, k, c, dt)
	local a = (goal - x) * k - v * c
	v += a * dt
	return x + v * dt, v
end

local function angleDiff(a, b)
	return (a - b + math.pi) % (2 * math.pi) - math.pi
end

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 1 / 20)
	local now = os.clock()
	for archer, st in archers do
		if not archer.Parent then
			if st.strands then
				for _, p in st.strands do
					p:Destroy()
				end
			end
			archers[archer] = nil
			continue
		end
		-- a new shot: draw again, and let go a moment later
		local shots = archer:GetAttribute("Shots") or 0
		if shots ~= st.shots then
			st.shots = shots
			st.lastShot = now
		end
		local since = now - st.lastShot
		-- face the target: the yaw that turns his front (-Z) toward it, relative to how he was placed
		local goalYaw = 0
		local ax, az = archer:GetAttribute("AimX"), archer:GetAttribute("AimZ")
		if ax and since < 2.5 then
			local feetWorld = st.pivot:PointToWorldSpace(st.feet)
			local dx, dz = ax - feetWorld.X, az - feetWorld.Z
			if dx * dx + dz * dz > 0.25 then
				goalYaw = angleDiff(math.atan2(-dx, -dz), st.baseYaw)
			end
		end
		st.yaw, st.yawVel = spring(st.yaw, st.yawVel, st.yaw + angleDiff(goalYaw, st.yaw), 90, 15, dt)
		-- the bow comes up for a shot (drawn within 0.12 s), stays up between quick shots, goes down after a while
		local goalDraw = since < 1.4 and 1 or 0
		st.draw, st.drawVel = spring(st.draw, st.drawVel, goalDraw, 160, 22, dt)
		-- the release: the string hand flies back a little 0.15 s after each shot, then settles (overshoot)
		if since > RELEASE and since < RELEASE + 0.02 and st.kick < 0.5 then
			st.kickVel = 9
		end
		st.kick, st.kickVel = spring(st.kick, st.kickVel, 0, 220, 14, dt)
		local breathe = math.sin(now * 1.7 + st.phase) * 0.012 * st.height

		-- lean into the shot while drawn, and a small kick back at the release (readable at phone size)
		local frame = st.pivot * CFrame.new(st.feet) * CFrame.Angles(0, st.yaw, 0)
			* CFrame.Angles(math.rad(-10) * math.clamp(st.draw, 0, 1) + math.rad(9) * st.kick, 0, 0) * CFrame.new(-st.feet)
		-- (round 6: the lean 7 -> 10 degrees and the kick back 5 -> 9: the judge scored the archers' anticipation and
		-- recoil 2/10 in every round; still a body movement, no effect added)
		local d = math.clamp(st.draw, -0.2, 1.2)
		local g = st.grip
		if g then
			local function turn(a, k)
				return CFrame.Angles(math.rad(a[1]) * k, math.rad(a[2]) * k, math.rad(a[3]) * k)
			end
			local sl, sr = st.shoulderL, st.shoulderR
			local arm = frame * CFrame.new(sl) * turn(GRIP_POSE.ArmL, d) * CFrame.new(-sl)
			local bow = arm * CFrame.new(g.at) * turn(GRIP_POSE.Bow, d) * CFrame.new(-g.at)
			local armR = frame * CFrame.new(sr) * turn(GRIP_POSE.ArmR, d) * CFrame.Angles(-math.rad(18) * st.kick, 0, 0)
				* CFrame.new(-sr)
			for name, info in st.parts do
				if MARKERS[name] then
					continue
				end
				local cf
				if name == "ArmL" then
					cf = arm * info.rel
				elseif name == "Bow" or name == "String" then
					cf = bow * info.rel
				elseif name == "ArmR" then
					cf = armR * info.rel
				elseif name == "Head" then
					cf = frame * CFrame.new(0, breathe * 1.3, 0) * info.rel
				else
					cf = frame * CFrame.new(0, breathe, 0) * info.rel
				end
				info.part.CFrame = cf
			end
			-- the string: from each tip to the string hand while he holds it drawn, straight again from the release
			local top, bottom = bow * g.top, bow * g.bottom
			local held = d > 0.15 and since < RELEASE
			local nock = held and armR * g.hand or (top + bottom) / 2
			local thick = st.height * 0.009   -- (option B: thick enough to read on a phone)
			stretch(st.strands[1], top, nock, thick)
			stretch(st.strands[2], nock, bottom, thick)
			continue
		end
		for name, info in st.parts do
			local cf
			if name == "ArmL" or name == "Bow" then
				-- the bow arm swings forward and up to point at the target
				local s = st.shoulderL
				local arm = CFrame.new(s) * CFrame.Angles(math.rad(96) * d, 0, math.rad(-8) * d) * CFrame.new(-s)
				cf = frame * arm * info.rel
				if name == "Bow" then
					-- the bow stands upright across the line of the shot
					cf = cf * CFrame.Angles(math.rad(-84) * d, math.rad(90) * d, 0)
				end
			elseif name == "ArmR" then
				-- the string arm comes up and in to the cheek; the release kicks it back
				local s = st.shoulderR
				local arm = CFrame.new(s)
					* CFrame.Angles(math.rad(78) * d - math.rad(18) * st.kick, math.rad(-38) * d, math.rad(10) * d)
					* CFrame.new(-s)
				cf = frame * arm * info.rel
			elseif name == "Head" then
				cf = frame * CFrame.new(0, breathe * 1.3, 0) * info.rel
			else
				cf = frame * CFrame.new(0, breathe, 0) * info.rel
			end
			info.part.CFrame = cf
		end
	end
end)
