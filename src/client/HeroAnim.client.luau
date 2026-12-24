-- Hero animation, all in code (no animation assets), played on every player's computer for every hero.
-- On top of Roblox's own walk and idle it adds:
--   * moves: each ability press (the "...ReadyAt" attributes every computer can see) plays a full-body move from
--     src/shared/HeroMoves.luau: wind-up, lunge, contact, a short freeze on impact (hit-stop) with an arm shudder,
--     follow-through and a recovery that overshoots and settles. Sword presses chain into a three-hit combo.
--   * a ready stance after fighting, a flinch when hurt, and a knock-out fall when the hero dies
--   * life that is always on: lean into running and turns (springs), shoulders turning against the stride,
--     breathing, and the head and free arm trailing the body a little (overlap)
-- The legs bend whenever the body crouches or lunges, so the feet stay on the ground.
-- Every number lives in HeroMoves; this file only plays them. Nothing here changes the game, only the look.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local HeroMoves = require(ReplicatedStorage.Shared.HeroMoves)
local Life = HeroMoves.Life

local JOINTS = {
	-- our name = { part, joint }
	Root = { "LowerTorso", "Root" },
	Waist = { "UpperTorso", "Waist" },
	Neck = { "Head", "Neck" },
	RShoulder = { "RightUpperArm", "RightShoulder" },
	RElbow = { "RightLowerArm", "RightElbow" },
	LShoulder = { "LeftUpperArm", "LeftShoulder" },
	LElbow = { "LeftLowerArm", "LeftElbow" },
	RWrist = { "RightHand", "RightWrist" },
	LWrist = { "LeftHand", "LeftWrist" },
	RHip = { "RightUpperLeg", "RightHip" },
	RKnee = { "RightLowerLeg", "RightKnee" },
	RAnkle = { "RightFoot", "RightAnkle" },
	LHip = { "LeftUpperLeg", "LeftHip" },
	LKnee = { "LeftLowerLeg", "LeftKnee" },
	LAnkle = { "LeftFoot", "LeftAnkle" },
}
local POSE_JOINTS = { "Root", "Waist", "Neck", "RShoulder", "RElbow", "RWrist", "LShoulder", "LElbow", "LWrist", "RHip", "RKnee",
	"LHip", "LKnee" }
local ZERO = Vector3.zero
local RAD = math.pi / 180
-- the animation clock: the sum of every frame's time. Tests (test/heropose) can step it by hand with the workspace
-- attribute HeroAnimClock, so each frame of a move can be photographed; the game never sets it.
local clockNow = 0

-------------------------------------------------------------------------------
-- poses: { [joint] = Vector3 degrees, Drop = studs, Push = studs }
-------------------------------------------------------------------------------
local function emptyPose()
	local p = { Drop = 0, Push = 0, Shift = 0, Fall = 0 }
	for _, name in POSE_JOINTS do
		p[name] = ZERO
	end
	return p
end

local function poseFromKey(key)
	local p = emptyPose()
	p.Drop = key.Drop or 0
	p.Push = key.Push or 0
	p.Shift = key.Shift or 0
	p.Fall = key.Fall or 0
	for _, name in POSE_JOINTS do
		local v = key[name]
		if v then
			p[name] = Vector3.new(v[1] or 0, v[2] or 0, v[3] or 0)
		end
	end
	return p
end

local function lerpPose(a, b, w)
	local p = { Drop = a.Drop + (b.Drop - a.Drop) * w, Push = a.Push + (b.Push - a.Push) * w,
		Shift = a.Shift + (b.Shift - a.Shift) * w,
		Fall = a.Fall + (b.Fall - a.Fall) * w }
	for _, name in POSE_JOINTS do
		p[name] = a[name]:Lerp(b[name], w)
	end
	return p
end

-- out += p * w
local function addPose(out, p, w)
	out.Drop += p.Drop * w
	out.Push += p.Push * w
	out.Shift += p.Shift * w
	out.Fall += p.Fall * w
	for _, name in POSE_JOINTS do
		out[name] += p[name] * w
	end
end

local EASE = {
	out = function(k)
		return 1 - (1 - k) ^ 3
	end,
	inout = function(k)
		return k * k * (3 - 2 * k)
	end,
	["in"] = function(k)
		return k * k * k
	end,
	back = function(k)
		local c = 1.7
		return 1 + (c + 1) * (k - 1) ^ 3 + c * (k - 1) ^ 2
	end,
}

-- keyframed clips (Tracks): every joint keyed on its own times, so joints can lead and trail one another (hips first,
-- then chest, shoulder, elbow, wrist), with smooth curves through the keys. Built once into sorted points per field.
local SCALARS = { "Drop", "Push", "Shift" }
-- a foot's step (LStep / RStep: { t, forward, right, up } studs from where it was planted, along the hero's facing
-- when it planted) and its pivot (LPivot / RPivot: { t, degrees } turned on the spot): kept apart from the pose
local STEPS = { LStep = "L", RStep = "R", LPivot = "LPivot", RPivot = "RPivot" }
local function buildTracks(clip)
	local tracks, length = {}, 0
	local steps = {}
	local stance = clip.EndsIn and HeroMoves.Stance[clip.EndsIn]
	for field, keys in clip.Tracks do
		local pts = {}
		local scalar = table.find(SCALARS, field) or field == "LPivot" or field == "RPivot"
		for _, key in keys do
			-- ({ t, value } for Drop / Push / Shift, { t, x, y, z } degrees for a joint: { t, 45 } = 45 on x)
			local v = scalar and key[2] or Vector3.new(key[2] or 0, key[3] or 0, key[4] or 0)
			table.insert(pts, { t = key[1], v = v, flat = key.flat })
			length = math.max(length, key[1])
		end
		table.sort(pts, function(x, y)
			return x.t < y.t
		end)
		if STEPS[field] then
			steps[STEPS[field]] = pts
		else
			tracks[field] = pts
		end
	end
	length = clip.Length or length
	-- (a step ends back home: the clip keys the step back in with a lift; this last key only closes the curve)
	for _, pts in steps do
		if pts[#pts].t < length - 1e-6 then
			table.insert(pts, { t = length, v = typeof(pts[1].v) == "number" and 0 or ZERO, flat = true })
		end
	end
	-- every field ends at the stance (or at rest) when the clip ends
	local function final(field)
		local v = stance and stance[field]
		if table.find(SCALARS, field) then
			return v or 0
		end
		return v and Vector3.new(v[1] or 0, v[2] or 0, v[3] or 0) or ZERO
	end
	for _, field in POSE_JOINTS do
		tracks[field] = tracks[field] or { { t = 0.06, v = ZERO } }
		local pts = tracks[field]
		if pts[#pts].t < length - 1e-6 then
			table.insert(pts, { t = length, v = final(field), flat = true })
		end
	end
	for _, field in SCALARS do
		tracks[field] = tracks[field] or { { t = 0.06, v = 0 } }
		local pts = tracks[field]
		if pts[#pts].t < length - 1e-6 then
			table.insert(pts, { t = length, v = final(field), flat = true })
		end
	end
	return tracks, length, next(steps) and steps or nil
end

-- a track's value at `t`, starting from `start` at t = 0: a cubic curve through the keys (each key's slope from its
-- neighbours; flat keys and the first and last stop there: the moment of an extreme)
local function sampleTrack(pts, start, t)
	local n = #pts
	if t >= pts[n].t then
		return pts[n].v
	end
	local prevT, prevV, i = 0, start, 1
	while pts[i].t <= t do
		prevT, prevV = pts[i].t, pts[i].v
		i += 1
	end
	local nextT, nextV = pts[i].t, pts[i].v
	local function slope(k)
		-- the slope at point k (0 = the start point)
		local p = pts[k]
		if k == 0 or k >= n or p.flat then
			return prevV * 0
		end
		local aT, aV = 0, start
		if k > 1 then
			aT, aV = pts[k - 1].t, pts[k - 1].v
		end
		local b = pts[k + 1]
		return (b.v - aV) / math.max(1e-3, b.t - aT)
	end
	local h = math.max(1e-3, nextT - prevT)
	local u = math.clamp((t - prevT) / h, 0, 1)
	local m0, m1 = slope(i - 1) * h, slope(i) * h
	local u2, u3 = u * u, u * u * u
	return prevV * (2 * u3 - 3 * u2 + 1) + m0 * (u3 - 2 * u2 + u) + nextV * (-2 * u3 + 3 * u2) + m1 * (u3 - u2)
end

-- each clip's keys turned into full poses once ("hold" copies the pose before it)
local clips = {}
for name, clip in HeroMoves.Clips do
	if clip.Tracks then
		local tracks, length, steps = buildTracks(clip)
		clips[name] = { tracks = tracks, length = length, steps = steps, shudder = clip.Shudder, noPlant = clip.NoPlant,
			twoHand = clip.TwoHand, aim = clip.Aim, draw = clip.Draw, endsInStance = clip.EndsIn ~= nil }
		continue
	end
	local keys = {}
	local last = emptyPose()
	for i, key in clip.Keys do
		local pose = key.hold and last or poseFromKey(key)
		if i == #clip.Keys and clip.EndsIn and HeroMoves.Stance[clip.EndsIn] then
			pose = poseFromKey(HeroMoves.Stance[clip.EndsIn]) -- (ends in the ready stance)
		end
		table.insert(keys, { t = key.t, ease = EASE[key.ease or "inout"] or EASE.inout, pose = pose })
		last = pose
	end
	clips[name] = { keys = keys, length = keys[#keys].t, shudder = clip.Shudder, noPlant = clip.NoPlant, twoHand = clip.TwoHand,
		aim = clip.Aim, draw = clip.Draw,
		endsInStance = clip.EndsIn ~= nil }
end

-- the pose of a clip `t` seconds after it started from pose `from`; second value true once it has ended
local function sample(clip, from, t)
	if clip.tracks then
		local p = emptyPose()
		for field, pts in clip.tracks do
			p[field] = sampleTrack(pts, from[field], t)
		end
		return p, t >= clip.length
	end
	local prevT, prevPose = 0, from
	for _, key in clip.keys do
		if t < key.t then
			local w = (t - prevT) / math.max(1e-3, key.t - prevT)
			return lerpPose(prevPose, key.pose, key.ease(math.clamp(w, 0, 1))), false
		end
		prevT, prevPose = key.t, key.pose
	end
	return prevPose, true
end

-- a pose to start a new clip from: a turn already made (a spin ends at -360) counts as no turn
local function wrapped(pose)
	local p = table.clone(pose)
	local r = p.Root
	p.Root = Vector3.new(r.X, (r.Y + 180) % 360 - 180, r.Z)
	return p
end

-------------------------------------------------------------------------------
-- springs, stepped in small slices so 30 fps moves like 240 fps
-------------------------------------------------------------------------------
local function springStep(x, v, goal, hz, damping, dt)
	local w = 2 * math.pi * hz
	local steps = math.max(1, math.ceil(dt / (1 / 240)))
	local h = dt / steps
	for _ = 1, steps do
		v += ((goal - x) * w * w - v * 2 * damping * w) * h
		x += v * h
	end
	return x, v
end

-------------------------------------------------------------------------------
-- per-character state
-------------------------------------------------------------------------------
local states = {} -- [character] = state
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function findJoints(character)
	local found = {}
	for name, spec in JOINTS do
		local part = character:FindFirstChild(spec[1])
		local joint = part and part:FindFirstChild(spec[2])
		-- Motor6D on classic bodies, AnimationConstraint on bodies with Roblox's upgraded joints (new places use
		-- them by default: with Motor6D only, the hero did not move at all, 2026-11-25). Both have a Transform.
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
			found[name] = joint
		end
	end
	return found
end

-- where a joint sits on its parent part (C0) and on its own part (C1): Motor6D has them, an AnimationConstraint
-- has them as its two attachments
local function c0(joint)
	if joint:IsA("Motor6D") then
		return joint.C0
	end
	return joint.Attachment0 and joint.Attachment0.CFrame or CFrame.identity
end
local function c1(joint)
	if joint:IsA("Motor6D") then
		return joint.C1
	end
	return joint.Attachment1 and joint.Attachment1.CFrame or CFrame.identity
end

-- leg lengths from the joints themselves: thigh (hip to knee) and shin (knee to ankle)
local function legLength(j, hip, knee, ankle)
	local h, k, a = j[hip], j[knee], j[ankle]
	if not (h and k and a) then
		return { 1, 1 }
	end
	return { (c0(k).Position - c1(h).Position).Magnitude, (c0(a).Position - c1(k).Position).Magnitude }
end

local function stateOf(character)
	local st = states[character]
	if st then
		return st
	end
	st = {
		character = character,
		joints = {},
		nextLook = 0,
		written = {}, -- [joint] = { value, delta }: what we wrote last frame, to undo it if nothing reset it
		action = nil, -- { clip, start, from, name }
		actionPose = emptyPose(),
		react = nil,
		reactPose = emptyPose(),
		stance = 0,
		stanceVel = 0,
		lastMove = -100,
		combo = 0,
		lean = 0, leanVel = 0,
		bank = 0, bankVel = 0,
		speed = 0,
		yaw = nil,
		follow = {}, -- [joint] = { x, v }
		dead = false,
		plant = nil, -- [side] = { pos, foot }: the planted feet
		stepOff = {}, -- [L / R / LPivot / RPivot] = the step each foot has made from its plant now (see stepNow)
		stepFrom = {}, stepFromAt = 0,
		ik = 0, ikVel = 0,
		phase = math.random() * 10,
	}
	states[character] = st
	return st
end

-- how far into the move it is: a move plays faster when its cooldown is shorter than usual (2x speed, Quick Hands),
-- so the next press doesn't cut it off halfway (rate, from the watch below; 1 otherwise)
local function moveTime(a, now)
	return (now - a.start) * (a.rate or 1)
end

local function play(st, name, layer, rate)
	-- (a hero may have its own version of a shared move: "RuneMage:raise" before "raise")
	local heroId = st.player and st.player:GetAttribute("HeroId")
	local clip = heroId and clips[heroId .. ":" .. name] or clips[name]
	if not clip then
		return
	end
	if layer == "react" then
		st.react = { clip = clip, start = clockNow, from = wrapped(st.reactPose), name = name }
	else
		st.action = { clip = clip, start = clockNow, from = wrapped(st.actionPose), name = name, rate = rate }
		st.lastMove = clockNow
		st.stepFrom, st.stepFromAt = table.clone(st.stepOff), clockNow
	end
end

local function watchCharacter(player, character)
	local st = stateOf(character)
	st.player = player
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or states[character] ~= st then
		return
	end
	local health = humanoid.Health
	humanoid.HealthChanged:Connect(function(new)
		if new < health - 0.5 and new > 0 and not st.dead then
			play(st, "hurt", "react")
		end
		health = new
	end)
	humanoid.Died:Connect(function()
		st.dead = true
		st.react = nil
		-- pin the body where it stands at once (the server does too, but its pin arrives a moment later: in between
		-- the dead body tipped over as one piece and sank into the ground, 2026-11-25)
		local r = character:FindFirstChild("HumanoidRootPart")
		if r then
			r.Anchored = true
		end
		-- upgraded joints go limp on death: keep them driven so the fall below plays (the server does the same)
		for _, joint in character:GetDescendants() do
			if joint:IsA("AnimationConstraint") then
				joint.IsKinematic = true
				joint.Enabled = true
			end
		end
		play(st, "death", "action")
	end)
end

-- each move's usual cooldown, as the server writes it (HeroService)
local USUAL = { AttackReadyAt = "AttackCooldown", WhirlwindReadyAt = "CooldownE", LeapReadyAt = "CooldownR" }

local function watch(player)
	for _, attr in { "AttackReadyAt", "WhirlwindReadyAt", "LeapReadyAt" } do
		player:GetAttributeChangedSignal(attr):Connect(function()
			local ready = player:GetAttribute(attr) or 0
			if ready <= workspace:GetServerTimeNow() then
				return -- a reset, not a new move
			end
			local character = player.Character
			if not character then
				return
			end
			local st = stateOf(character)
			if st.dead then
				return
			end
			local moves = HeroMoves.Moves[player:GetAttribute("HeroId") or "Swordmaster"] or HeroMoves.Moves.Swordmaster
			local move = moves[attr]
			if type(move) == "table" then
				-- a combo: the next one if pressed soon after the last, otherwise the first again
				local now = clockNow
				if st.lastCombo and now - st.lastCombo < HeroMoves.ComboWindow then
					st.combo = st.combo % #move + 1
				else
					st.combo = 1
				end
				st.lastCombo = now
				move = move[st.combo]
			end
			-- a shot or a spell at a target: our own hero turns to face it first (the server sets AimAt together
			-- with the press), so the bow or staff points where the arrow or bolt flies
			local heroId = player:GetAttribute("HeroId") or "Swordmaster"
			local clip = HeroMoves.Clips[heroId .. ":" .. move] or HeroMoves.Clips[move]
			local at = player:GetAttribute("AimAt")
			local root = character:FindFirstChild("HumanoidRootPart")
			if player == Players.LocalPlayer and clip and clip.Aim and typeof(at) == "Vector3" and root and not root.Anchored then
				local flat = Vector3.new(at.X - root.Position.X, 0, at.Z - root.Position.Z)
				if flat.Magnitude > 0.5 then
					root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
				end
			end
			-- (the usual length of this cooldown over this one's: 2 at 2x speed; at most 2, never slower than written)
			local usual = player:GetAttribute(USUAL[attr]) or 0
			local span = player:GetAttribute(attr .. "Span") or usual
			local rate = (usual > 0 and span > 0) and math.clamp(usual / span, 1, 2) or 1
			play(st, move, "action", rate)
		end)
	end
	if player.Character then
		task.spawn(watchCharacter, player, player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		watchCharacter(player, character)
	end)
end
for _, player in Players:GetPlayers() do
	watch(player)
end
Players.PlayerAdded:Connect(watch)

-------------------------------------------------------------------------------
-- writing to the joints, on top of whatever Roblox's animator put there this frame
-------------------------------------------------------------------------------
-- the joint's pose before our own change: if nothing reset it since last frame, take our change back out first
local function baseOf(st, joint)
	local rec = st.written[joint]
	local t = joint.Transform
	if rec and t:FuzzyEq(rec.value, 1e-5) then
		return t * rec.delta:Inverse()
	end
	return t
end

local function write(st, joint, delta)
	local base = baseOf(st, joint)
	local value = base * delta
	joint.Transform = value
	local rec = st.written[joint]
	if rec then
		rec.value, rec.delta = value, delta
	else
		st.written[joint] = { value = value, delta = delta }
	end
end

local function turn(v) -- degrees → rotation
	return CFrame.fromEulerAnglesYXZ(v.X * RAD, v.Y * RAD, v.Z * RAD)
end

local plantFeet, plantedLeg, twoHandGrip, stringOf
-- where each foot stands now: the ankle joint and the foot's turn, in the world
function plantFeet(j, stepFrom, scale)
	local feet = {}
	for _, side in { "R", "L" } do
		local ankle = j[side .. "Ankle"]
		local foot = ankle and ankle:IsA("Motor6D") and ankle.Part1 or (ankle and ankle.Parent)
		if foot and foot:IsA("BasePart") then
			local at = foot.CFrame * c1(ankle)
			local step = Vector3.zero
			local s = HeroMoves.PlantStep[side]
			if stepFrom and s then
				step = (stepFrom.LookVector * s[1] + stepFrom.RightVector * s[2]) * scale
			end
			-- (bottom: the sole under the foot's middle, the point a heel turns about)
			feet[side] = { pos = at.Position, foot = foot.CFrame, step = step,
				bottom = foot.CFrame * Vector3.new(0, -foot.Size.Y / 2, 0) }
		end
	end
	return feet
end

-- the planted foot now: on its way out into the stance (a short step, lifted in an arc), then still
local function plantedNow(plant, since)
	if plant.step.Magnitude < 1e-3 then
		return plant
	end
	local k = math.clamp(since / HeroMoves.PlantStep.Time, 0, 1)
	local e = k * k * (3 - 2 * k)
	local off = plant.step * e + Vector3.new(0, math.sin(math.pi * k) * HeroMoves.PlantStep.Lift, 0)
	return { pos = plant.pos + off, foot = CFrame.new(off) * plant.foot, bottom = plant.bottom and plant.bottom + off }
end

-- a foot's step now: the move's keyed step (from where the foot was when the move began), or, for a move without
-- one, a short lifted step back home (a foot left out in front when the next move cut in)
local STEP_HOME = 0.14
local function stepNow(st, key, now)
	local a = st.action
	local from = st.stepFrom[key]
	local pts = a and a.clip.steps and a.clip.steps[key]
	if pts then
		return sampleTrack(pts, from or (typeof(pts[1].v) == "number" and 0 or ZERO), moveTime(a, now))
	end
	if not from then
		return nil
	end
	local k = math.clamp((now - st.stepFromAt) / STEP_HOME, 0, 1)
	local e = k * k * (3 - 2 * k)
	if typeof(from) == "number" then
		return from * (1 - e)
	end
	-- (X forward, Y right, Z up)
	local far = Vector2.new(from.X, from.Y).Magnitude
	return Vector3.new(from.X * (1 - e), from.Y * (1 - e), from.Z * (1 - e) + math.min(0.2, far * 0.5) * math.sin(math.pi * k))
end

-- the planted foot moved by its step (studs along the facing at the plant) and turned by its pivot (about the sole
-- under its middle, so the foot turns on the spot and does not slide)
local function steppedFoot(plant, off, pivot, facing, scale)
	if not off and not pivot then
		return plant
	end
	off = off or ZERO
	local move = (facing.LookVector * off.X + facing.RightVector * off.Y + Vector3.yAxis * off.Z) * scale
	local about = (plant.bottom or plant.foot.Position) + move
	local turnAt = CFrame.new(about) * CFrame.Angles(0, math.rad(pivot or 0), 0) * CFrame.new(-about)
	return { pos = turnAt * (plant.pos + move), foot = turnAt * (CFrame.new(move) * plant.foot),
		bottom = plant.bottom and about }
end

-- a two-bone leg reaching a planted ankle: the knee bends in its own plane (solved by halving), the hip turns
-- the leg the shortest way onto the target, the ankle keeps the foot as it stood. Returns hip, knee and ankle
-- changes on top of what the animator put there this frame.
function plantedLeg(st, root, rootJoint, rootT, hip, knee, ankle, plant)
	local lowerTorso = root.CFrame * c0(rootJoint) * rootT * c1(rootJoint):Inverse()
	local hipPivot = lowerTorso * c0(hip)
	local p = hipPivot:PointToObjectSpace(plant.pos)
	local c1h, c0k, c1k, c0a = c1(hip):Inverse(), c0(knee), c1(knee):Inverse(), c0(ankle)
	local function ankleAt(bend)
		return (c1h * c0k * CFrame.Angles(bend, 0, 0) * c1k * c0a).Position
	end
	local want = p.Magnitude
	local lo, hi = -2.6, 0 -- the knee bends backwards (negative X)
	if ankleAt(0).Magnitude <= want then
		lo = 0
	else
		for _ = 1, 18 do
			local mid = (lo + hi) / 2
			if ankleAt(mid).Magnitude < want then
				lo = mid
			else
				hi = mid
			end
		end
	end
	local bend = (lo + hi) / 2
	local v = ankleAt(bend)
	local axis = v:Cross(p)
	local hipT = CFrame.identity
	if axis.Magnitude > 1e-6 then
		local angle = math.acos(math.clamp(v.Unit:Dot(p.Unit), -1, 1))
		hipT = CFrame.fromAxisAngle(axis.Unit, angle)
	end
	local kneeT = CFrame.Angles(bend, 0, 0)
	local lowerLeg = hipPivot * hipT * c1h * c0k * kneeT * c1k
	local anklePivot = lowerLeg * c0a
	local ankleT = (anklePivot:Inverse() * plant.foot * c1(ankle)).Rotation
	return baseOf(st, hip):Inverse() * hipT, baseOf(st, knee):Inverse() * kneeT, baseOf(st, ankle):Inverse() * ankleT
end

local function seg(parent, joint)
	return parent * c0(joint) * joint.Transform * c1(joint):Inverse()
end

-- an arm (side "L" or "R") solved so the hand's grip point reaches `target` (world): the elbow bends in its own plane
-- (halving), the shoulder turns the arm the shortest way onto it; the hand turns to `handRot` (world) when given.
-- Returns the shoulder, elbow and wrist changes on top of the animator's pose.
local function solveArm(st, root, j, side, target, handRot)
	local sh, el, wr = j[side .. "Shoulder"], j[side .. "Elbow"], j[side .. "Wrist"]
	local upper = seg(seg(root.CFrame, j.Root), j.Waist)
	local pivot = upper * c0(sh)
	local p = pivot:PointToObjectSpace(target)
	local c1s, c0e, c1e, c0w, c1w = c1(sh):Inverse(), c0(el), c1(el):Inverse(), c0(wr), c1(wr):Inverse()
	local grip = CFrame.new(HeroMoves.Grip(wr.Parent))
	local function gripAt(bend)
		return (c1s * c0e * CFrame.Angles(bend, 0, 0) * c1e * c0w * c1w * grip).Position
	end
	local lo, hi = 0, 2.6 -- the elbow bends forwards (positive X)
	if gripAt(0).Magnitude <= p.Magnitude then
		hi = 0
	else
		for _ = 1, 18 do
			local mid = (lo + hi) / 2
			if gripAt(mid).Magnitude > p.Magnitude then
				lo = mid
			else
				hi = mid
			end
		end
	end
	local bend = (lo + hi) / 2
	local v = gripAt(bend)
	local shoulderT = CFrame.identity
	local axis = v:Cross(p)
	if axis.Magnitude > 1e-6 then
		shoulderT = CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(v.Unit:Dot(p.Unit), -1, 1)))
	end
	local elbowT = CFrame.Angles(bend, 0, 0)
	local wristT = CFrame.identity
	if handRot then
		local wristPivot = pivot * shoulderT * c1s * c0e * elbowT * c1e * c0w
		wristT = (wristPivot:Inverse() * handRot * c1(wr)).Rotation
	end
	return baseOf(st, sh):Inverse() * shoulderT, baseOf(st, el):Inverse() * elbowT,
		handRot and baseOf(st, wr):Inverse() * wristT or nil
end

-- the left hand on the sword's handle: the right hand's grip point moved TwoHandGap studs towards the pommel,
-- the left fist turned like the right one
function twoHandGrip(st, root, j)
	local upper = seg(seg(root.CFrame, j.Root), j.Waist)
	local rightHand = seg(seg(seg(upper, j.RShoulder), j.RElbow), j.RWrist)
	local target = rightHand * (HeroMoves.Grip(j.RWrist.Parent) + Vector3.new(0, 0, HeroMoves.TwoHandGap))
	return solveArm(st, root, j, "L", target, rightHand.Rotation)
end

-- a hand that points its weapon along `aim` (a flat world direction): the arm reaches Reach of its length towards
-- the aim at shoulder height (Lift studs up), the fist turned so the weapon held across it (its -Z) points along
-- the aim turned up by Up degrees (a staff at the target, a bow upright: Up = 90)
-- the aim's Reach / Up / Lift at `t`: fixed, or from its Keys ({ t, Reach, Up, Lift }, eased in between) when the
-- weapon moves during the move (a staff raised over the head, then driven down)
local function aimAt(spec, t)
	local keys = spec.Keys
	if not keys then
		return spec
	end
	local prev = keys[1]
	for _, key in keys do
		if t < key.t then
			local k = math.clamp((t - prev.t) / math.max(1e-3, key.t - prev.t), 0, 1)
			k = k * k * (3 - 2 * k)
			local function mix(f)
				return (prev[f] or 0) + ((key[f] or 0) - (prev[f] or 0)) * k
			end
			return { Reach = mix("Reach"), Up = mix("Up"), Lift = mix("Lift") }
		end
		prev = key
	end
	return prev
end

local function aimHand(st, root, j, side, aim, spec)
	local upper = seg(seg(root.CFrame, j.Root), j.Waist)
	local shoulder = (upper * c0(j[side .. "Shoulder"])).Position
	local reach = (spec.Reach or 0.9) * (st.armLength or 2)
	local target = shoulder + aim * reach + Vector3.new(0, spec.Lift or 0, 0)
	local up = math.rad(spec.Up or 0)
	local weaponDir = (aim * math.cos(up) + Vector3.yAxis * math.sin(up)).Unit
	-- (the hand's -Y runs along the arm out of the fist, its -Z is the weapon)
	local along = (target - shoulder).Unit
	local z = -weaponDir
	local y = -(along - z * along:Dot(z))
	if y.Magnitude < 1e-3 then
		y = Vector3.yAxis
	end
	y = y.Unit
	local x = y:Cross(z)
	return solveArm(st, root, j, side, target, CFrame.fromMatrix(Vector3.zero, x, y, z))
end

-- the drawn bow string (two thin lines from the bow's tips to the drawing hand) and the nocked arrow, shown only
-- while the string is drawn; this computer's view only
local STRING_COLOR = Color3.fromRGB(236, 226, 196)
local function line(st, key, a, b, width, color)
	st.lines = st.lines or {}
	local p = st.lines[key]
	if not p then
		p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = color
		p.Name = "HeroString"
		st.lines[key] = p
	end
	local len = (b - a).Magnitude
	p.Size = Vector3.new(width, width, math.max(len, 0.01))
	p.CFrame = CFrame.lookAt((a + b) / 2, b)
	p.Parent = workspace
end
function stringOf(st)
	local d = st.drawn
	if not d then
		if st.lines then
			for _, p in st.lines do
				p.Parent = nil
			end
		end
		return
	end
	local half = HeroMoves.BowHalf
	local top, bottom = d.grip + d.up.Unit * half - d.aim * HeroMoves.BowString, d.grip - d.up.Unit * half - d.aim * HeroMoves.BowString
	line(st, "top", top, d.hand, 0.05, STRING_COLOR)
	line(st, "bottom", bottom, d.hand, 0.05, STRING_COLOR)
	line(st, "arrow", d.hand, d.grip + d.aim * 0.6, 0.09, Color3.fromRGB(150, 105, 60))
end

local function animate(st, dt, now)
	local character = st.character
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	if now >= st.nextLook then
		st.nextLook = now + 1
		st.joints = findJoints(character)
		st.legR = legLength(st.joints, "RHip", "RKnee", "RAnkle")
		st.legL = legLength(st.joints, "LHip", "LKnee", "LAnkle")
		local arm = legLength(st.joints, "RShoulder", "RElbow", "RWrist")
		st.armLength = arm[1] + arm[2]
	end
	local j = st.joints
	if not j.Root then
		return
	end
	local scale = character:GetScale()

	-- the move and the flinch
	if st.action then
		local pose, done = sample(st.action.clip, st.action.from, moveTime(st.action, now))
		st.actionPose = pose
		if done and not st.dead then
			if st.action.clip.endsInStance then
				-- (the clip ended in the stance pose: the stance takes over at full strength, no dip)
				st.stance, st.stanceVel = 1, 0
			end
			st.action = nil
			st.actionPose = emptyPose()
			st.stepFrom, st.stepFromAt = table.clone(st.stepOff), now
		end
	else
		st.actionPose = emptyPose()
	end
	if st.react then
		local pose, done = sample(st.react.clip, st.react.from, now - st.react.start)
		st.reactPose = pose
		if done then
			st.react = nil
		end
	else
		st.reactPose = emptyPose()
	end
	local pose = emptyPose()
	addPose(pose, st.actionPose, 1)
	addPose(pose, st.reactPose, 1)

	-- running: speed, lean and bank (springs), the ready stance after a fight
	local v = root.AssemblyLinearVelocity
	local look = root.CFrame.LookVector
	local flat = Vector3.new(v.X, 0, v.Z)
	local forward = flat:Dot(Vector3.new(look.X, 0, look.Z).Unit)
	local accel = (forward - st.speed) / math.max(dt, 1 / 240)
	st.speed = forward
	local yaw = math.atan2(-look.X, -look.Z)
	local yawRate = 0
	if st.yaw then
		yawRate = ((yaw - st.yaw + math.pi) % (2 * math.pi) - math.pi) / math.max(dt, 1 / 240)
	end
	st.yaw = yaw
	local leanGoal = -math.clamp(forward * Life.LeanPerSpeed + math.clamp(accel, -60, 60) * Life.LeanPerAccel,
		-Life.LeanMax * 0.5, Life.LeanMax)
	local bankGoal = math.clamp(yawRate / RAD * Life.BankPerTurn, -Life.BankMax, Life.BankMax) * math.clamp(flat.Magnitude / 12, 0, 1)
	if st.dead then
		leanGoal, bankGoal = 0, 0
	end
	st.lean, st.leanVel = springStep(st.lean, st.leanVel, leanGoal, Life.LeanSpring.Hz, Life.LeanSpring.Damping, dt)
	st.bank, st.bankVel = springStep(st.bank, st.bankVel, bankGoal, Life.LeanSpring.Hz, Life.LeanSpring.Damping, dt)
	pose.Root += Vector3.new(st.lean, 0, st.bank)

	local heroId = st.player and st.player:GetAttribute("HeroId") or "Swordmaster"
	-- how the hero always holds its weapon (a staff or a bow held across the fist stands upright)
	local hold = HeroMoves.Hold[heroId]
	if hold and not st.dead then
		addPose(pose, poseFromKey(hold), 1)
	end
	local stance = HeroMoves.Stance[heroId]
	local moving = flat.Magnitude > 2
	local fighting = now - st.lastMove < HeroMoves.CombatStance
	local stanceGoal = (fighting and not st.action and not st.dead) and (moving and HeroMoves.StanceWhileWalking or 1) or 0
	st.stance, st.stanceVel = springStep(st.stance, st.stanceVel, stanceGoal, 4, 0.8, dt)
	if stance and math.abs(st.stance) > 1e-3 then
		addPose(pose, poseFromKey(stance), st.stance)
	end

	-- shoulders against the stride (read from the walk's own hip swing), breathing when standing
	if j.RHip and not st.dead then
		local hipX = baseOf(st, j.RHip):ToEulerAnglesXYZ()
		local counter = math.clamp(-hipX / RAD * Life.ShoulderCounter, -Life.ShoulderCounterMax, Life.ShoulderCounterMax)
		pose.Waist += Vector3.new(0, counter, 0)
	end
	if not moving and not st.dead then
		local breath = math.sin(now * 2 * math.pi * Life.BreathHz + st.phase) * Life.BreathDeg
		pose.Waist += Vector3.new(breath, 0, 0)
		pose.Neck += Vector3.new(-breath * 0.5, 0, 0)
	end

	-- the shudder on impact
	local action = st.action
	local shudder = action and action.clip.shudder
	if shudder then
		local t = moveTime(action, now)
		if t >= shudder.From and t <= shudder.To then
			local s = math.sin(t * HeroMoves.ShudderHz * 2 * math.pi) * shudder.Deg
			pose[shudder.Joint] += Vector3.new(s, 0, s * 0.5)
		end
	end

	-- overlap: the head and free arm follow what is asked of them on a loose spring
	for _, name in Life.Follow.Joints do
		local f = st.follow[name]
		if not f then
			f = { x = pose[name], v = ZERO }
			st.follow[name] = f
		end
		f.x, f.v = springStep(f.x, f.v, pose[name], Life.Follow.Hz, Life.Follow.Damping, dt)
		pose[name] = f.x
	end

	-- the body: crouch and lunge move the hips; the legs bend so the feet stay where they were
	local drop = pose.Drop * scale
	local push = pose.Push * scale

	-- planted feet (IK): on while a move or the ready stance plays and the hero stands on the ground; the feet are
	-- pinned where they stood when it began. Off (eased) when the hero walks, jumps or falls.
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local grounded = humanoid and humanoid.FloorMaterial ~= Enum.Material.Air
	local wantPlant = (st.action ~= nil or st.stance > 0.05) and not moving and grounded and not st.dead
		and not (st.action and st.action.clip.noPlant)
	local yawNow = math.atan2(-look.X, -look.Z)
	if wantPlant and (not st.plant or (root.Position - st.plantAt).Magnitude > 1.5 * scale
		or math.abs((yawNow - st.plantYaw + math.pi) % (2 * math.pi) - math.pi) > math.rad(25)) then
		-- (new plant: at the start, or after the hero was pushed or turned to a new target)
		-- (the front foot steps out into a wide fighting stance only when the feet were free before)
		st.plant = plantFeet(j, st.ik < 0.05 and root.CFrame or nil, scale)
		st.plantAt, st.plantYaw, st.plantStart = root.Position, yawNow, now
		st.plantFacing = CFrame.fromEulerAnglesYXZ(0, yawNow, 0)
		-- (the feet were read where their step had put them: home is that much back)
		for side, plant in st.plant do
			local off = st.stepOff[side]
			if off and off.Magnitude > 1e-3 then
				local back = steppedFoot(plant, -off, nil, st.plantFacing, scale)
				plant.pos, plant.foot, plant.bottom = back.pos, back.foot, back.bottom
			end
		end
	elseif st.plant and not wantPlant and st.ik < 0.02 then
		st.plant = nil
	end
	st.ik, st.ikVel = springStep(st.ik, st.ikVel, (st.plant and wantPlant) and 1 or 0, 9, 1, dt)
	if not st.plant or moving then
		st.ik, st.ikVel = 0, 0 -- (walking: the walk animation owns the feet at once)
		st.plant = nil
	end
	for _, key in { "L", "R", "LPivot", "RPivot" } do
		st.stepOff[key] = st.plant and stepNow(st, key, now) or nil
	end
	if st.ik > 0 then
		-- (the hips stay low enough for the planted legs to reach their feet)
		local floor = HeroMoves.PlantStep.MinDrop * scale * math.min(st.ik, 1)
		drop = math.max(drop, floor)
	end

	-- the knock-out fall: the whole body tips over backwards on the (anchored) root part, about a line under the
	-- hips at the height of half the body's depth, so it lies on its back on the ground. Turning the Root joint
	-- instead did not tip the body once the hero was dead (upgraded joints, 2026-11-25). Only this computer's view.
	if st.dead and root.Anchored then
		if not st.fallBase then
			params.FilterDescendantsInstances = { character }
			local hit = workspace:Raycast(root.Position, Vector3.new(0, -12, 0), params)
			st.fallBase = root.CFrame
			st.fallGround = hit and hit.Position.Y or (root.Position.Y - 3 * scale)
			-- the ground behind can rise (a bank, a step) or drop: tip over only as far as it allows, so the head
			-- and back rest on it instead of in it (a fall into a grass bank buried the head, 2026-11-25)
			local back = -Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
			local slope = -math.huge
			for d = 1, 5 do
				local at = root.Position + back * d * scale
				local g = workspace:Raycast(at + Vector3.new(0, 4 * scale, 0), Vector3.new(0, -14 * scale, 0), params)
				if g then
					slope = math.max(slope, math.atan2(g.Position.Y - st.fallGround, d * scale))
				end
			end
			st.fallScale = slope > -math.huge and math.clamp((90 - math.deg(slope)) / 90, 0.5, 1.15) or 1
		end
		local base = st.fallBase
		local pivot = Vector3.new(base.Position.X, st.fallGround + HeroMoves.FallPivot * scale, base.Position.Z)
		root.CFrame = CFrame.new(pivot) * CFrame.fromAxisAngle(base.RightVector, pose.Fall * st.fallScale * RAD)
			* CFrame.new(-pivot) * base
	end
	-- (Shift moves the hips sideways towards the hero's left: the weight goes over the front foot)
	local rootDelta = CFrame.new(-pose.Shift * scale, -drop, -push) * turn(pose.Root)
	local rootT = baseOf(st, j.Root) * rootDelta
	write(st, j.Root, rootDelta)
	for _, name in { "Waist", "Neck", "RShoulder", "RElbow", "RWrist", "LShoulder", "LElbow", "LWrist" } do
		if j[name] then
			write(st, j[name], turn(pose[name]))
		end
	end
	-- a weapon pointed at the target (Aim: a staff, a bow) and a bow string drawn to the cheek (Draw)
	local clip = st.action and st.action.clip
	if clip and (clip.aim or clip.draw) and j.Waist then
		local t = moveTime(st.action, now)
		local look = root.CFrame.LookVector
		local aim = Vector3.new(look.X, 0, look.Z).Unit
		local function window(spec)
			-- (In / Out: how long the arm takes to reach the aim and to let it go; a quick let-go swung the staff out
			-- sideways, 2026-12-13)
			return math.clamp((t - spec.From) / (spec.In or 0.04) + (spec.From == 0 and not spec.In and 1 or 0), 0, 1)
				* math.clamp((spec.To - t) / (spec.Out or 0.06), 0, 1)
		end
		local a = clip.aim
		if a and j[a.Hand .. "Wrist"] then
			local w = window(a)
			if w > 0.001 then
				local s1, e1, w1 = aimHand(st, root, j, a.Hand, aim, aimAt(a, t))
				write(st, j[a.Hand .. "Shoulder"], turn(pose[a.Hand .. "Shoulder"]):Lerp(s1, w))
				write(st, j[a.Hand .. "Elbow"], turn(pose[a.Hand .. "Elbow"]):Lerp(e1, w))
				write(st, j[a.Hand .. "Wrist"], turn(pose[a.Hand .. "Wrist"]):Lerp(w1, w))
			end
		end
		local d = clip.draw
		st.drawn = nil
		if d and a and j[d.Hand .. "Wrist"] and j.Neck then
			local w = window(d)
			if w > 0.001 then
				local upper = seg(seg(root.CFrame, j.Root), j.Waist)
				local bowSide = a.Hand
				local bowHand = seg(seg(seg(upper, j[bowSide .. "Shoulder"]), j[bowSide .. "Elbow"]), j[bowSide .. "Wrist"])
				local bowGrip = bowHand * HeroMoves.Grip(j[bowSide .. "Wrist"].Parent)
				local head = seg(upper, j.Neck)
				local right = aim:Cross(Vector3.yAxis)
				local nock = bowGrip - aim * d.Nocked
				local anchor = head.Position + right * d.Cheek[1] + Vector3.new(0, d.Cheek[2], 0) + aim * d.Cheek[3]
				local k = math.clamp((t - d.Nock) / math.max(1e-3, d.Full - d.Nock), 0, 1)
				local target = nock:Lerp(anchor, k * k * (3 - 2 * k))
				local s1, e1 = solveArm(st, root, j, d.Hand, target, nil)
				write(st, j[d.Hand .. "Shoulder"], turn(pose[d.Hand .. "Shoulder"]):Lerp(s1, w))
				write(st, j[d.Hand .. "Elbow"], turn(pose[d.Hand .. "Elbow"]):Lerp(e1, w))
				if t >= d.Nock and t < d.Release then
					-- (the string runs to where the hand really is: across the body at the start of the draw the arm
					-- cannot reach the bow, and a string to the target point hung in the air, 2026-12-13)
					local hand = seg(seg(seg(upper, j[d.Hand .. "Shoulder"]), j[d.Hand .. "Elbow"]), j[d.Hand .. "Wrist"])
					local grip = hand * HeroMoves.Grip(j[d.Hand .. "Wrist"].Parent)
					st.drawn = { grip = bowGrip, hand = grip, target = target, full = t >= d.Full, aim = aim,
						up = (bowHand * CFrame.new(0, 0, -1)).Position - bowHand.Position }
				end
			end
		end
	end
	-- two hands on the hilt (clips with TwoHand): the left arm reaches the handle just below the right fist (after the
	-- aim, so the left hand follows a staff that is pointed)
	if st.action and st.action.clip.twoHand and j.LShoulder and j.LElbow and j.LWrist and j.RWrist and j.Waist then
		local t = moveTime(st.action, now)
		local w = math.clamp(t / 0.04, 0, 1) * math.clamp((st.action.clip.length - t) / 0.18, 0, 1)
		if w > 0.001 then
			local ls, le, lw = twoHandGrip(st, root, j)
			write(st, j.LShoulder, turn(pose.LShoulder):Lerp(ls, w))
			write(st, j.LElbow, turn(pose.LElbow):Lerp(le, w))
			write(st, j.LWrist, turn(pose.LWrist):Lerp(lw, w))
		end
	end
	stringOf(st)
	for _, side in { "R", "L" } do
		local hip, knee, ankle = j[side .. "Hip"], j[side .. "Knee"], j[side .. "Ankle"]
		if hip and knee then
			local leg = side == "R" and st.legR or st.legL
			local l1, l2 = leg[1] * scale, leg[2] * scale
			local len = l1 + l2
			local hipTurn = pose[side .. "Hip"] * RAD
			local kneeTurn = pose[side .. "Knee"] * RAD
			-- the legs lean back against the body's lean and lunge, so the feet do not swing forward with it
			local lunge = math.atan2(push, len)
			local back = -pose.Root.X * RAD - lunge
			-- a crouch of `drop`: thigh forward by a, shin back by 2a, foot level again. a is solved on the leg as
			-- the walk and idle already bent it (about 30 degrees at the knee): assuming a straight leg lifted the
			-- feet off the ground in the ready stance, 2026-11-25
			local thigh0 = baseOf(st, hip):ToEulerAnglesYXZ() + hipTurn.X
			local bend0 = baseOf(st, knee):ToEulerAnglesYXZ() + kneeTurn.X
			local function reach(add)
				local th = thigh0 + add - lunge
				return l1 * math.cos(th) + l2 * math.cos(th + bend0 - 2 * add)
			end
			local goal = l1 * math.cos(thigh0) + l2 * math.cos(thigh0 + bend0) - math.max(drop, 0)
			local lo, hi = 0, 1.4
			for _ = 1, 16 do
				local mid = (lo + hi) / 2
				if reach(mid) > goal then
					lo = mid
				else
					hi = mid
				end
			end
			local a = (lo + hi) / 2
			local hipD = CFrame.fromEulerAnglesYXZ(hipTurn.X + a + back, hipTurn.Y, hipTurn.Z - pose.Root.Z * RAD)
			local kneeD = CFrame.fromEulerAnglesYXZ(kneeTurn.X - 2 * a, kneeTurn.Y, kneeTurn.Z)
			local ankleD = CFrame.Angles(a + lunge, 0, 0)
			-- planted feet: while a move or the ready stance plays standing still, each foot stays where it stood
			local plant = st.plant and st.plant[side]
			if plant and ankle and st.ik > 0.001 then
				local ih, ik, ia = plantedLeg(st, root, j.Root, rootT, hip, knee, ankle, steppedFoot(plantedNow(plant, now - st.plantStart),
					st.stepOff[side], st.stepOff[side .. "Pivot"], st.plantFacing or root.CFrame, scale))
				local w = math.min(st.ik, 1)
				hipD, kneeD, ankleD = hipD:Lerp(ih, w), kneeD:Lerp(ik, w), ankleD:Lerp(ia, w)
			end
			write(st, hip, hipD)
			write(st, knee, kneeD)
			if ankle then
				write(st, ankle, ankleD)
			end
		end
	end
end

-- after Roblox's animator has posed the body each frame, add ours on top
local FAR = 180 -- beyond this a hero is not animated (too small to see on a phone)
RunService.Stepped:Connect(function(_, dt)
	local manual = workspace:GetAttribute("HeroAnimClock")
	if type(manual) == "number" then
		-- (tests only: the clock stands still between steps, the pose is held, the springs do not move)
		dt = math.clamp(manual - clockNow, 0, 1 / 15)
		clockNow = math.max(clockNow, manual)
	else
		dt = math.clamp(dt, 1 / 240, 1 / 15)
		clockNow += dt
	end
	local now = clockNow
	local camera = workspace.CurrentCamera
	local eye = camera and camera.CFrame.Position
	for character, st in states do
		if not character.Parent then
			st.drawn = nil
			stringOf(st)
			states[character] = nil
			continue
		end
		local root = character.PrimaryPart
		if eye and root and (root.Position - eye).Magnitude > FAR then
			continue
		end
		animate(st, dt, now)
	end
end)

-- tests only (test/heropose): the clock, and a move played on a character without a server round trip
_G.HeroAnimTest = {
	clock = function()
		return clockNow
	end,
	state = function(character)
		return states[character]
	end,
	play = function(character, name)
		play(stateOf(character), name, "action")
	end,
}
