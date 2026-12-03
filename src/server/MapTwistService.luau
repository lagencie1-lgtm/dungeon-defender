-- Map twists: one thing per map that changes how it plays (research report build order step 4; Config.MapTwists).
-- The hero uses it with the normal attack, so it works the same with a finger, a mouse and a controller.
--
-- Cursed Forest, the keep's log traps. Two logs lie on the rims of the keep hill, each tied by a rope to a stake.
-- A hero who attacks beside a stake, facing it, while monsters are on the field cuts the rope: the log tips off the
-- wall, drops onto the road and rolls across it. Every monster it rolls over is hurt, knocked back down the road and
-- stunned for a moment (bosses only take a little of it). On the far verge the log slows, stops and sinks, and a
-- new log is back on the rack ReloadTime game seconds later.
--
-- Motion (6A: springs and 1 - exp(-k*dt), never linear tweens): the tip-over accelerates, the fall is gravity, the
-- roll loses speed by exp(-Drag*dt) and turns by distance / radius, so it never slides; the stop eases with
-- 1 - exp(-10*dt); the new log drops a short way onto the rack and settles on a spring.
--
-- Looks: a painted model (ArtService: "twist_log" and "twist_stake") when it is uploaded; until then a plain
-- stand-in of the same size, so the mechanic can be played first. The label "Hit the rope" shows only near a ready
-- log while monsters are on the field.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Ground = require(ReplicatedStorage.Shared.Ground)
local Clock = require(script.Parent.Clock)
local EnemyService = require(script.Parent.EnemyService)
local Effects = require(script.Parent.Effects)
local Sound = require(script.Parent.Sound)
local ArtService = require(script.Parent.ArtService)
local Telemetry = require(script.Parent.Telemetry)

local MapTwistService = {}

local WOOD = Color3.fromRGB(116, 80, 48)
local WOOD_END = Color3.fromRGB(196, 158, 108)
local ROPE = Color3.fromRGB(176, 150, 104)
local DUST = Color3.fromRGB(150, 128, 96)
local LABEL_INK = Color3.fromRGB(46, 30, 18)
local LABEL_PAPER = Color3.fromRGB(243, 230, 200)

local twist = nil -- the running map's Config.MapTwists entry
local traps = {} -- one per log: { def, rest (CFrame), along, out, log (Model), rope, stake, label, ready, readyAt, rolling }
local folder = nil
local heartbeat = nil
local runToken = 0

MapTwistService.Stats = { Cuts = 0, Hits = 0 } -- for the autotest

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function part(props, parent)
	local p = Instance.new(props.ClassName or "Part")
	props.ClassName = nil
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	p.Parent = parent
	return p
end

-- the log as a model whose pivot is its middle and whose X axis is its long side. A painted model when there is
-- one, else a wooden stand-in with lighter cut ends.
local function makeLog(def)
	local r = twist.LogRadius
	local model = Instance.new("Model")
	model.Name = def.Name
	local painted = ArtService.Model("twist_log")
	if painted then
		local look = painted:Clone()
		local _, size = look:GetBoundingBox()
		look:ScaleTo(look:GetScale() * def.Length / math.max(size.X, size.Y, size.Z))
		look:PivotTo(CFrame.new())
		for _, p in look:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
			end
		end
		look.Parent = model
	else
		part({ Name = "Trunk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(def.Length, r * 2, r * 2),
			Color = WOOD, Material = Enum.Material.Wood }, model)
		for _, side in { -1, 1 } do
			part({ Name = "End", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, r * 1.8, r * 1.8),
				CFrame = CFrame.new(side * def.Length / 2, 0, 0), Color = WOOD_END, Material = Enum.Material.Wood }, model)
		end
	end
	local pivot = part({ Name = "Pivot", Size = Vector3.one * 0.2, Transparency = 1 }, model)
	model.PrimaryPart = pivot
	return model
end

-- the rest pose: the log's long side along the rim, its middle on the hill, resting on the ground
local function restCFrame(trap)
	local def = trap.def
	local y = (Ground.At(def.Rest.X, def.Rest.Z))
	local at = Vector3.new(def.Rest.X, y + twist.LogRadius, def.Rest.Z)
	return CFrame.fromMatrix(at, trap.along, Vector3.yAxis)
end

local function label(trap)
	local gui = Instance.new("BillboardGui")
	gui.Name = "TwistLabel"
	gui.Size = UDim2.fromOffset(118, 30)
	gui.StudsOffset = Vector3.new(0, 3.2, 0)
	gui.MaxDistance = 40
	gui.AlwaysOnTop = false
	gui.Enabled = false
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundColor3 = LABEL_PAPER
	text.BackgroundTransparency = 0.08
	text.TextColor3 = LABEL_INK
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.Text = "Hit the rope"
	text.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.35, 0)
	corner.Parent = text
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(110, 74, 44)
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = text
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 3)
	pad.PaddingBottom = UDim.new(0, 3)
	pad.Parent = text
	gui.Adornee = trap.stake
	gui.Parent = trap.stake
	return gui
end

-- the stake behind the log (on the hill side) and the rope from it to the log's middle
local function makeStake(trap)
	local rest = trap.rest.Position
	local at = flat(rest) - trap.out * 3
	local y = (Ground.At(at.X, at.Z))
	local stake
	local painted = ArtService.Model("twist_stake")
	if painted then
		stake = painted:Clone()
		local _, size = stake:GetBoundingBox()
		stake:ScaleTo(stake:GetScale() * 2.4 / size.Y)
		stake:PivotTo(CFrame.new(at.X, y + 1.2, at.Z))
		for _, p in stake:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
			end
		end
		stake.Parent = folder
		stake = stake.PrimaryPart or stake:FindFirstChildWhichIsA("BasePart")
	else
		stake = part({ Name = "Stake", Size = Vector3.new(0.5, 2.4, 0.5), CFrame = CFrame.new(at.X, y + 1.2, at.Z) * CFrame.Angles(0, 0, 0.12),
			Color = WOOD, Material = Enum.Material.Wood }, folder)
	end
	trap.stake = stake
	trap.stakeAt = Vector3.new(at.X, y + 1.2, at.Z)
end

local function makeRope(trap)
	if trap.rope then
		trap.rope:Destroy()
	end
	local from = trap.stakeAt + Vector3.new(0, 0.8, 0)
	local to = trap.rest.Position + Vector3.new(0, twist.LogRadius * 0.6, 0)
	local length = (to - from).Magnitude
	trap.rope = part({ Name = "Rope", Shape = Enum.PartType.Cylinder, Size = Vector3.new(length, 0.18, 0.18),
		CFrame = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0), Color = ROPE,
		Material = Enum.Material.Fabric }, folder)
end

-- a new log on the rack: it drops a short way onto it and settles on a spring
local function placeLog(trap, animate)
	if trap.log then
		trap.log:Destroy()
	end
	local log = makeLog(trap.def)
	log.Parent = folder
	trap.log = log
	trap.ready = true
	trap.rolling = false
	if not animate then
		log:PivotTo(trap.rest)
		makeRope(trap)
		return
	end
	local token = runToken
	task.spawn(function()
		-- a critically damped spring from 2.5 studs up (about 0.35 s to settle)
		local y, v, k = 2.5, 0, 180
		local damping = 2 * math.sqrt(k)
		while math.abs(y) > 0.01 or math.abs(v) > 0.05 do
			local dt = RunService.Heartbeat:Wait()
			if token ~= runToken or not log.Parent then
				return
			end
			v += (-k * y - damping * v) * dt
			y += v * dt
			log:PivotTo(trap.rest + Vector3.new(0, math.max(y, 0), 0))
		end
		log:PivotTo(trap.rest)
		if token == runToken then
			makeRope(trap)
			Sound.Play("Build", trap.rest.Position)
		end
	end)
end

-- the hits along the roll: every monster the log passes over (once per roll)
local function sweep(trap, center, height, player, hit)
	local halfLength = trap.def.Length / 2
	for _, e in EnemyService.GetActive() do
		if not hit[e] and not e.dead and not e.stats.Dummy then
			local rel = flat(e.position) - flat(center)
			local size = e.stats.Size or 2
			if math.abs(rel:Dot(trap.along)) <= halfLength + size * 0.5
				and math.abs(rel:Dot(trap.out)) <= twist.LogRadius + size * 0.6
				and height < 3 + size then
				hit[e] = true
				local amount = e.stats.Boss and e.maxHealth * twist.BossShare or math.max(twist.MinDamage, e.maxHealth * twist.Share)
				EnemyService.Damage(e, amount, player, true, false, center)
				EnemyService.HitStop(e, 0.08)
				EnemyService.Knockback(e, twist.Knock)
				if not e.stats.Boss then
					EnemyService.Freeze(e, twist.Stun)
				end
				Effects.Particles(e.position + Vector3.new(0, 0.6, 0), { Texture = "Smoke", Color = DUST, Count = 5, Size = 1.4,
					EndSize = 2.2, Speed = 6, Life = 0.45, Spread = 70, LightEmission = 0 })
				MapTwistService.Stats.Hits += 1
			end
		end
	end
end

local function roll(trap, player)
	trap.ready = false
	trap.rolling = true
	trap.readyAt = math.huge
	if trap.label then
		trap.label.Enabled = false
	end
	MapTwistService.Stats.Cuts += 1
	if trap.rope then
		-- the rope snaps: a few fibres off the cut, then it is gone
		Effects.Particles(trap.stakeAt + Vector3.new(0, 0.8, 0), { Color = ROPE, Count = 6, Size = 0.35, Speed = 9, Life = 0.3,
			Spread = 60, LightEmission = 0 })
		trap.rope:Destroy()
		trap.rope = nil
	end
	Sound.Play("Swing", trap.rest.Position)
	local token = runToken
	local log = trap.log
	task.spawn(function()
		local def = trap.def
		local r = twist.LogRadius
		local start = trap.rest.Position
		local travelled, speed, y = 0, 0, start.Y
		local vy = 0
		local spin = 0
		local airborne, landed = false, false
		local hit = {}
		-- where the hill's edge is: the first point out along the roll where the ground is a stud below the rack
		local rimAt = nil
		for d = 0, def.Stop, 0.5 do
			local p = start + trap.out * d
			if (Ground.At(p.X, p.Z)) < start.Y - r - 1 then
				rimAt = d
				break
			end
		end
		rimAt = rimAt or 2
		while travelled < def.Stop do
			local dt = RunService.Heartbeat:Wait() * Clock.scale
			if token ~= runToken or not log.Parent then
				return
			end
			if not airborne and not landed then
				-- tipping over the rim: speeds up as it goes
				speed = math.min(twist.Speed * 0.55, speed + 30 * dt)
				if travelled >= rimAt then
					airborne = true
				end
			elseif airborne then
				vy -= twist.Gravity * dt
				y += vy * dt
				local p = start + trap.out * travelled
				local floor = (Ground.At(p.X, p.Z)) + r
				if y <= floor then
					y = floor
					airborne, landed = false, true
					speed = twist.Speed
					Sound.Play("Land", p)
					Effects.Particles(p - Vector3.new(0, r - 0.3, 0), { Texture = "Smoke", Color = DUST, Count = 10, Size = 2,
						EndSize = 3.2, Speed = 9, Life = 0.6, Spread = 85, LightEmission = 0 })
				end
			else
				-- rolling on the road: loses speed, never below a slow trundle until it stops
				speed = math.max(4, speed * math.exp(-twist.Drag * dt))
				local p = start + trap.out * travelled
				y = (Ground.At(p.X, p.Z)) + r
			end
			travelled = math.min(def.Stop, travelled + speed * dt)
			spin += speed * dt / r
			local center = Vector3.new(start.X, 0, start.Z) + trap.out * travelled
			center = Vector3.new(center.X, y, center.Z)
			-- turning about its long side, the top moving the way it rolls (local Z is -out, so the angle is negative)
			log:PivotTo(CFrame.fromMatrix(center, trap.along, Vector3.yAxis) * CFrame.Angles(-spin * trap.turn, 0, 0))
			if landed or (airborne and y - (Ground.At(center.X, center.Z)) < 3) then
				sweep(trap, center, y - r - (Ground.At(center.X, center.Z)), player, hit)
			end
		end
		-- the far verge: it eases to a stop, then sinks into the ground and fades
		local last = log:GetPivot()
		local sink, fade = 0, 0
		while fade < 1 do
			local dt = RunService.Heartbeat:Wait()
			if token ~= runToken or not log.Parent then
				return
			end
			sink += (2 * r + 0.4 - sink) * (1 - math.exp(-3.5 * dt))
			fade = math.min(1, fade + dt / 0.9)
			log:PivotTo(last - Vector3.new(0, sink, 0))
			for _, p in log:GetDescendants() do
				if p:IsA("BasePart") and p.Name ~= "Pivot" then
					p.Transparency = math.max(p.Transparency, fade * fade)
				end
			end
		end
		log:Destroy()
		if token ~= runToken then
			return
		end
		trap.rolling = false
		trap.log = nil
		trap.readyAt = Clock.now + twist.ReloadTime
	end)
	if player then
		Telemetry.First(player, "FirstLogTrap")
	end
end

-- distance from the hero to the stake, and whether the hero faces it
local function inReach(trap, root)
	local to = flat(trap.stakeAt) - flat(root.Position)
	if math.abs(root.Position.Y - trap.stakeAt.Y) > 5 then
		return false -- (on the road below the wall, the hero can't reach the rope)
	end
	if to.Magnitude > twist.Reach then
		return false
	end
	if to.Magnitude < 1.5 then
		return true
	end
	local look = flat(root.CFrame.LookVector)
	return look.Magnitude > 0.01 and look.Unit:Dot(to.Unit) >= twist.FaceDot
end

-- the hero's normal attack (HeroService): cuts the rope of a ready log in reach. Only while monsters are on the
-- field, so a log is never wasted on an empty road (and the first swings of a new player can't spend it).
function MapTwistService.HeroStruck(player, root)
	if not twist or not root or EnemyService.Count() == 0 then
		return false
	end
	for _, trap in traps do
		if trap.ready and trap.log and not trap.rolling and inReach(trap, root) then
			roll(trap, player)
			return true
		end
	end
	return false
end

-- for the autotest: cut a log by its index, as if a hero had hit its rope
function MapTwistService.Cut(index, player)
	local trap = traps[index]
	if trap and trap.ready and not trap.rolling then
		roll(trap, player)
		return true
	end
	return false
end

function MapTwistService.Traps()
	return traps
end

function MapTwistService.Clear()
	runToken += 1
	if heartbeat then
		heartbeat:Disconnect()
		heartbeat = nil
	end
	if folder then
		folder:Destroy()
		folder = nil
	end
	table.clear(traps)
	twist = nil
end

-- a new run: build the twist of this map (nothing on maps without one)
function MapTwistService.Setup(mapId)
	MapTwistService.Clear()
	local info = Config.MapTwists and Config.MapTwists[mapId]
	local map = workspace:FindFirstChild("Map")
	if not info or not map then
		return
	end
	-- 6A, all or nothing: a twist with painted models waiting (NeedsArt) stays off in the real game until they are
	-- uploaded; test builds turn Config.TwistStandIns on to play it with the stand-ins
	if info.NeedsArt and not Config.TwistStandIns then
		for _, name in info.NeedsArt do
			if not ArtService.Model(name) then
				return
			end
		end
	end
	twist = info
	folder = Instance.new("Folder")
	folder.Name = "Twist"
	folder.Parent = map
	local decor = map:FindFirstChild("Decor")
	for _, def in info.Logs or {} do
		local out = flat(def.Out).Unit
		local along = Vector3.new(-out.Z, 0, out.X) -- the log's long side (its local X); local Z is then -out
		local trap = { def = def, out = out, along = along, turn = 1 }
		trap.rest = restCFrame(trap)
		makeStake(trap)
		placeLog(trap, false)
		trap.label = label(trap)
		trap.readyAt = 0
		-- nothing is built on the rack or the stake (TowerService.CanPlace and the build ghost read BlockRadius)
		if decor then
			for _, off in { -def.Length / 3, 0, def.Length / 3 } do
				local at = trap.rest.Position + along * off
				local mark = part({ Name = "Blocked", Size = Vector3.one, Position = Vector3.new(at.X, 0, at.Z), Transparency = 1 }, decor)
				mark:SetAttribute("BlockRadius", 2)
				mark:SetAttribute("BlockWhy", "The log trap is in the way")
			end
		end
		table.insert(traps, trap)
	end
	-- the reload, and the label: only near a ready log, only while monsters are on the field
	local nextLabel = 0
	heartbeat = RunService.Heartbeat:Connect(function()
		for _, trap in traps do
			if not trap.ready and not trap.rolling and Clock.now >= trap.readyAt then
				placeLog(trap, true)
			end
		end
		if os.clock() < nextLabel then
			return
		end
		nextLabel = os.clock() + 0.25
		local busy = EnemyService.Count() > 0
		for _, trap in traps do
			if trap.label then
				trap.label.Enabled = busy and trap.ready and trap.rope ~= nil
			end
		end
	end)
end

return MapTwistService
