-- A boss with two jobs (research report 2026-11-24, priority two): while the boss's escort presses the portal,
-- the boss winds up a charge at one defender. Everyone sees which one: a marker over that defender, a line of beads
-- on the ground from the boss to it, and one line of text naming it. Heroes who hit the boss during the wind-up
-- break the charge: it staggers back and takes more damage for a moment. Nobody answers: the charge lands and
-- jams that defender for a few seconds (it is never destroyed). The numbers are the boss's own Charge in
-- Config.Enemies; EnemyService runs the wind-up, this module draws it and answers it.
--
-- The other two bosses get their own two jobs (2026-11-30), each with a second phase from half health:
--   Molten Golem: the telegraphed opening. He stops and heats up (a ring at his feet), then his core opens for a
--     few seconds: no armor and more damage from everyone, so heroes rush in while the defenders hold the lane.
--     Phase two: he also throws magma rocks at defenders. A ring of beads shows where each lands; a hero standing in
--     it blocks the rock, otherwise that defender is jammed.
--   Shadow Queen: the jam you clear somewhere else. She chains a defender; the chain is held by a Shadow Anchor that
--     stands between her and it. Heroes break the anchor (defenders can't hit it) and she staggers. Phase two: two
--     chains at once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Ground = require(ReplicatedStorage.Shared.Ground)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local EnemyService = require(script.Parent.EnemyService)
local TowerService = require(script.Parent.TowerService)
local Effects = require(script.Parent.Effects)
local Sound = require(script.Parent.Sound)
local Clock = require(script.Parent.Clock)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local BossService = {}
BossService.ExtraJobs = {} -- functions (boss, now) -> walk share, run every frame for every boss
BossService.OnClear = {} -- functions called when a run ends or restarts

local TELL = Color3.fromRGB(255, 90, 60)
local HEAT = Color3.fromRGB(255, 150, 50)
local SHADOW = Color3.fromRGB(170, 90, 255)
local GOOD = Color3.fromRGB(140, 255, 160)
local tells = {} -- [enemy] = { parts to remove }
local jobs = {} -- [boss] = true while it has a Golem or Queen job running (cleaned up when it falls)
local said = {} -- [kind] = true once the long first-time line was shown this run
local runToken = 0 -- goes up when a run ends (rocks still in the air then don't land)

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function towerName(model)
	local info = Config.Towers[model:GetAttribute("TowerType") or ""]
	return info and (info.DisplayName or model:GetAttribute("TowerType")) or "defender"
end

-- the defenders within reach, nearest first (up to `count`)
local function pickTargets(enemy, range, count)
	local folder = workspace:FindFirstChild("Towers")
	local found = {}
	for _, model in folder and folder:GetChildren() or {} do
		if model:IsA("Model") and model:GetAttribute("TowerType") and not model:GetAttribute("Jammed") then
			local d = (flat(model:GetPivot().Position) - flat(enemy.position)).Magnitude
			if d <= range then
				table.insert(found, { model = model, d = d })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.d < b.d
	end)
	local list = {}
	for i = 1, math.min(count, #found) do
		list[i] = found[i].model
	end
	return list
end

-- the defender nearest to the boss, within reach
local function pickTarget(enemy, range)
	return pickTargets(enemy, range, 1)[1]
end

-- a glowing bead on the ground (the tells are drawn with these: lines and rings, readable from the high camera)
local function bead(list, p, color, size)
	local b = Instance.new("Part")
	b.Name = "ChargeLine"
	b.Shape = Enum.PartType.Ball
	b.Size = Vector3.one * (size or 0.6)
	b.Material = Enum.Material.Neon
	b.Color = color
	b.Transparency = 0.25
	b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch = true, false, false, false
	b.CastShadow = false
	b.Position = Vector3.new(p.X, (Ground.At(p.X, p.Z)) + 0.35, p.Z)
	b.Parent = workspace:FindFirstChild("Effects") or workspace
	table.insert(list, b)
	return b
end

local function beadLine(list, from, to, color)
	from, to = flat(from), flat(to)
	local steps = math.clamp(math.floor((to - from).Magnitude / 3), 4, 16)
	for i = 1, steps - 1 do
		bead(list, from:Lerp(to, i / steps), color)
	end
end

local function beadRing(list, center, radius, color)
	local n = math.clamp(math.floor(radius * 3), 12, 20)
	for i = 1, n do
		local a = i / n * math.pi * 2
		bead(list, Vector3.new(center.X + math.cos(a) * radius, 0, center.Z + math.sin(a) * radius), color, 0.7)
	end
end

-- a small diamond on a model's body, always on top (the charge's marker, in a colour)
local function diamond(list, model, color, name)
	local _, size = model:GetBoundingBox()
	local gui = Instance.new("BillboardGui")
	gui.Name = name or "ChargeTarget"
	gui.Size = UDim2.fromOffset(34, 34)
	gui.StudsOffset = Vector3.new(0, size.Y * 0.1, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 400
	local d = Instance.new("Frame")
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Position = UDim2.fromScale(0.5, 0.5)
	d.Size = UDim2.fromScale(0.72, 0.72)
	d.Rotation = 45
	d.BackgroundColor3 = color
	d.BorderSizePixel = 0
	local outline = Instance.new("UIStroke")
	outline.Color = color:Lerp(Color3.new(0, 0, 0), 0.75)
	outline.Thickness = 2
	outline.Parent = d
	d.Parent = gui
	gui.Adornee = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	gui.Parent = model
	table.insert(list, gui)
	return gui
end

local function clearList(list)
	for _, thing in list or {} do
		thing:Destroy()
	end
end

-- the tell drawings, for other boss jobs (RaidService): rings and lines of beads on the ground, a diamond marker
BossService.Draw = { Bead = bead, BeadLine = beadLine, BeadRing = beadRing, Diamond = diamond, Clear = clearList }

-- one line to everyone: the long version the first time in a run, then the short one
local function say(kind, long, short, color)
	Remotes.Notify:FireAllClients(said[kind] and short or long, color)
	said[kind] = true
end

local function clearTell(enemy)
	for _, thing in tells[enemy] or {} do
		thing:Destroy()
	end
	tells[enemy] = nil
end

-- the tell: a marker over the defender, a dotted line on the ground to it, one line of text
local function showTell(enemy, target, seconds)
	clearTell(enemy)
	local list = {}
	local top = target:GetPivot().Position
	-- (on the defender's body, not over its roof: from the battle camera on a phone the roof sits under the wave
	-- panel at the top of the screen, and the first film showed the marker hidden there)
	diamond(list, target, TELL)
	-- beads on the ground from the boss to the defender
	beadLine(list, enemy.position, top, TELL)
	-- and a ring of the same beads on the ground round the defender's feet: readable from the high camera even when
	-- the boss stands in front of it
	beadRing(list, top, 5, TELL)
	tells[enemy] = list
	Remotes.Notify:FireAllClients(string.format("The %s is charging your %s! Hit him to stop it", enemy.stats.DisplayName,
		towerName(target)), TELL)
	Sound.Play("PortalHit", enemy.position)
	task.delay(seconds + 1, function()
		if tells[enemy] == list then
			clearTell(enemy)
		end
	end)
end

-- the wind-up is over: broken by heroes, or it lands on the defender
local function endCharge(enemy, target, broken, by)
	clearTell(enemy)
	local charge = enemy.stats.Charge
	if broken then
		Remotes.Notify:FireAllClients((by and by.DisplayName or "Heroes") .. " broke the charge! Hit him while he staggers",
			Color3.fromRGB(140, 255, 160))
		Effects.Text(enemy.position + Vector3.new(0, enemy.stats.Size * 1.5, 0), "Staggered", Color3.fromRGB(255, 230, 140), 1.2)
		return
	end
	if not target or not target.Parent then
		return
	end
	local at = target:GetPivot().Position
	Effects.Projectile(EnemyService.Aim(enemy, 0.6), at + Vector3.new(0, 2, 0), TELL, 2, 0.35)
	task.delay(0.35, function()
		if not target.Parent then
			return
		end
		Effects.Shockwave(at, 6, TELL)
		Sound.Play("Explosion", at)
		TowerService.Stun(at, 3, charge.Stun)
		Remotes.Notify:FireAllClients(string.format("Your %s is jammed for %d seconds", towerName(target), charge.Stun),
			Color3.fromRGB(255, 160, 120))
	end)
end

-------------------------------------------------------------------------------
-- the Molten Golem: the vent (an opening for the heroes) and, from half health, magma rocks heroes can block
-------------------------------------------------------------------------------
local function heroesNear(position, radius)
	local found = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 and (flat(root.Position) - flat(position)).Magnitude <= radius then
			table.insert(found, { player = player, humanoid = humanoid })
		end
	end
	return found
end

local function endVent(e)
	clearList(e.vent and e.vent.list)
	if e.vent and e.vent.light then
		e.vent.light:Destroy()
	end
	e.vent = nil
	e.busy = false
end

local function runVent(e, now)
	local vent = e.stats.Vent
	e.nextVent = e.nextVent or (now + vent.First)
	if e.vent then
		if e.vent.phase == "heat" then
			if now < e.vent.endsAt then
				return 0 -- it stands and heats up
			end
			-- the core opens: no armor, more damage from everyone, a marker on him that says "hit here"
			e.vent.phase = "open"
			e.vent.endsAt = now + vent.Open
			e.openUntil = e.vent.endsAt
			e.weakUntil = e.vent.endsAt
			e.weakMult = vent.Weak
			e.tellJob = nil
			diamond(e.vent.list, e.model, HEAT, "CoreOpen")
			local body = e.model.PrimaryPart or e.model:FindFirstChildWhichIsA("BasePart")
			if body then
				local light = Instance.new("PointLight")
				light.Name = "CoreLight"
				light.Color = HEAT
				light.Range = e.stats.Size * 2
				light.Brightness = 2
				light.Parent = body
				e.vent.light = light
			end
			Effects.Text(e.position + Vector3.new(0, e.stats.Size * 1.4, 0), "Core open", HEAT, 1)
			Sound.Play("Land", e.position)
			say("ventOpen", "His core is open! Hit him now: no armor, extra damage", "Core open: hit him!", HEAT)
			return vent.Walk
		end
		if now < e.vent.endsAt then
			return vent.Walk
		end
		-- the core closes again
		endVent(e)
		e.nextVent = now + vent.Every
		Effects.Text(e.position + Vector3.new(0, e.stats.Size * 1.4, 0), "Core closed", Color3.fromRGB(200, 170, 150), 0.8)
		return 1
	end
	if now >= e.nextVent and not e.busy and not e.slamming then
		e.busy = true
		e.tellJob = "vent"
		e.vent = { phase = "heat", endsAt = now + vent.Heat, list = {} }
		Effects.Ring(e.position + Vector3.new(0, 0.3, 0), e.stats.Size * 1.2, HEAT, vent.Heat)
		say("ventHeat", "The Molten Golem is heating up: his core opens in a moment. Get close!",
			"The Golem is heating up!", HEAT)
		return 0
	end
	return 1
end

local function landRock(e, target, at, list)
	clearList(list)
	local throw = e.stats.Throw
	local blockers = heroesNear(at, throw.Radius)
	if #blockers > 0 then
		local who = blockers[1]
		who.humanoid:TakeDamage(throw.BlockDamage)
		Effects.Shockwave(at, throw.Radius * 0.6, throw.Color or HEAT)
		Effects.Text(at + Vector3.new(0, 7, 0), "Blocked", GOOD, 1)
		Sound.Play("Land", at)
		return true
	end
	Effects.Shockwave(at, throw.Radius, throw.Color or HEAT)
	Sound.Play("Explosion", at)
	if target.Parent then
		TowerService.Jam(target, throw.Stun)
		Effects.Text(at + Vector3.new(0, 9, 0), "Jammed", Color3.fromRGB(255, 160, 120), 1)
		task.delay(throw.Stun, function()
			TowerService.Unjam(target)
		end)
	end
	return false
end

local function runThrow(e, now)
	local throw = e.stats.Throw
	if e.health >= e.maxHealth * throw.Below then
		return 1
	end
	e.nextThrow = e.nextThrow or (now + throw.First)
	if e.throw then
		if now < e.throw.releaseAt then
			return 0 -- it winds up the throw
		end
		-- release: the rocks fly in an arc and land after Fly seconds
		local t = e.throw
		e.throw = nil
		e.busy = false
		e.tellJob = nil
		e.nextThrow = now + throw.Every
		for i, target in t.targets do
			local at = target:GetPivot().Position
			Effects.Projectile(EnemyService.Aim(e, 0.9), at + Vector3.new(0, 1, 0), throw.Color or HEAT, 1.6, throw.Fly)
			local run = runToken
			task.delay(throw.Fly, function()
				-- (a rock already in the air still lands if the Golem falls, but not after the run is over)
				if run == runToken then
					landRock(e, target, at, t.lists[i])
				else
					clearList(t.lists[i])
				end
			end)
		end
		return 1
	end
	if now >= e.nextThrow and not e.busy and not e.slamming then
		local targets = pickTargets(e, throw.Range, throw.Rocks)
		if #targets == 0 then
			e.nextThrow = now + 2
			return 1
		end
		e.busy = true
		e.tellJob = "throw"
		local lists = {}
		local names = {}
		for i, target in targets do
			local list = {}
			local at = target:GetPivot().Position
			beadRing(list, at, throw.Radius, throw.Color or HEAT)
			diamond(list, target, throw.Color or HEAT)
			lists[i] = list
			table.insert(names, towerName(target))
			-- (the ring stays until the rock lands)
		end
		e.throw = { releaseAt = now + throw.Windup, targets = targets, lists = lists }
		-- (the Storm Roc's lightning uses the same job with its own words and colour: Throw.Say / Short / Color)
		say("throw", string.format(throw.Say or "The Golem throws magma at your %s! Stand in the circle to block it",
			table.concat(names, " and ")), throw.Short or "Magma incoming: stand in the circle!", throw.Color or HEAT)
		return 0
	end
	return 1
end

-------------------------------------------------------------------------------
-- the Shadow Queen: a chain on a defender, held by an anchor the heroes break
-------------------------------------------------------------------------------
local function freeLink(link)
	if link.freed then
		return
	end
	link.freed = true
	clearList(link.list)
	TowerService.Unjam(link.target)
end

local function endBind(e, now, broken, by)
	local bind = e.stats.Bind
	local b = e.binding
	e.binding = nil
	for _, link in b and b.links or {} do
		freeLink(link)
		if not link.ward.dead then
			-- (unbroken: the anchor sinks away)
			link.ward.dead = true
		end
	end
	e.nextBind = now + ((e.health < e.maxHealth * bind.Below) and bind.Phase2Every or bind.Every)
	if broken then
		e.weakUntil = Clock.now + bind.WeakTime
		e.weakMult = bind.Weak
		e.knockLeft = (e.knockLeft or 0) + bind.Knock
		e.hitStopUntil = math.max(e.hitStopUntil or 0, Clock.now + 0.6)
		e.nextSlam = math.max(e.nextSlam or 0, e.weakUntil + 1) -- the opening stays safe
		Remotes.Notify:FireAllClients((by and by.DisplayName or "Heroes") .. " broke her chains! Hit her while she staggers", GOOD)
		Effects.Text(e.position + Vector3.new(0, e.stats.Size * 1.5, 0), "Staggered", Color3.fromRGB(255, 230, 140), 1.2)
	end
end

local function runBind(e, now)
	local bind = e.stats.Bind
	local phase2 = e.health < e.maxHealth * bind.Below
	e.nextBind = e.nextBind or (now + bind.First)
	local b = e.binding
	if b then
		local open, lastBy = 0, nil
		for _, link in b.links do
			if link.ward.dead and not link.freed then
				freeLink(link)
				lastBy = link.ward.brokenBy
				Effects.Text(link.target:GetPivot().Position + Vector3.new(0, 9, 0), "Freed", GOOD, 1)
			end
			if not link.freed then
				open += 1
			end
		end
		if open == 0 then
			endBind(e, now, true, lastBy)
		elseif now >= b.endsAt then
			endBind(e, now, false)
		end
		return 1 -- she keeps walking: the escort and the chain are two jobs at once
	end
	if now >= e.nextBind and not e.busy then
		local targets = pickTargets(e, bind.Range, phase2 and bind.Phase2Binds or 1)
		if #targets == 0 then
			e.nextBind = now + 2
			return 1
		end
		local links, names = {}, {}
		for _, target in targets do
			local at = target:GetPivot().Position
			-- the anchor stands between her and the defender, a little closer to the defender (away from her slam)
			local spot = flat(e.position):Lerp(flat(at), 0.6)
			spot = Vector3.new(spot.X, (Ground.At(spot.X, spot.Z)), spot.Z)
			local ward = EnemyService.SpawnAt("ShadowAnchor", spot, flat(at) - flat(spot))
			ward.health, ward.maxHealth = bind.Hits, bind.Hits
			ward.distance = e.distance -- (heroes aim at the monster furthest along: the anchor ranks with the Queen)
			ward.route = e.route
			ward.model:SetAttribute("Health", bind.Hits)
			ward.model:SetAttribute("MaxHealth", bind.Hits)
			local list = {}
			beadLine(list, spot, at, SHADOW)
			beadRing(list, at, 5, SHADOW)
			diamond(list, target, SHADOW)
			TowerService.Jam(target, bind.Hold)
			table.insert(links, { ward = ward, target = target, list = list })
			table.insert(names, towerName(target))
		end
		e.binding = { endsAt = now + bind.Hold, links = links }
		if e.rigged then
			e.model:SetAttribute("SummonAt", workspace:GetServerTimeNow()) -- MonsterAnim: her casting pose
		end
		Sound.Play("Zap", e.position)
		say("bind", string.format("The Shadow Queen chained your %s! Break the Shadow Anchor to free it",
			table.concat(names, " and ")), #links > 1 and "Two chains! Break both anchors" or "Chained! Break the anchor", SHADOW)
		return 1
	end
	return 1
end

-------------------------------------------------------------------------------
-- every frame, for every boss alive (EnemyService.BossJobs): returns how fast it walks now
-------------------------------------------------------------------------------
local function bossJobs(e, now)
	local stats = e.stats
	if stats.Phase2 and e.enraged and not e.phase2Said then
		e.phase2Said = true
		Remotes.Notify:FireAllClients(stats.Phase2, Color3.fromRGB(255, 120, 120))
	end
	local walk = 1
	if stats.Vent or stats.Throw or stats.Bind then
		jobs[e] = true
	end
	if stats.Vent then
		walk = math.min(walk, runVent(e, now))
	end
	if stats.Throw then
		walk = math.min(walk, runThrow(e, now))
	end
	if stats.Bind then
		walk = math.min(walk, runBind(e, now))
	end
	-- jobs other modules add to a boss (the raid boss's Seals, RaidService): each returns how fast it walks
	for _, job in BossService.ExtraJobs do
		walk = math.min(walk, job(e, now))
	end
	return walk
end

-- a boss with a job fell (or the run ended): take its tells, anchors and jams away
local function cleanUp(e)
	jobs[e] = nil
	if e.vent then
		endVent(e)
	end
	if e.throw then
		for _, list in e.throw.lists do
			clearList(list)
		end
		for _, target in e.throw.targets do
			TowerService.Unjam(target)
		end
		e.throw = nil
	end
	if e.binding then
		endBind(e, Clock.now, false)
	end
end

function BossService.Start()
	EnemyService.PickChargeTarget = pickTarget
	EnemyService.OnChargeTell = showTell
	EnemyService.OnChargeEnd = endCharge
	EnemyService.BossJobs = bossJobs
	EnemyService.OnWardBroken = function(ward, by)
		ward.brokenBy = by
	end
	RunService.Heartbeat:Connect(function()
		for e in jobs do
			if e.dead then
				cleanUp(e)
			end
		end
	end)
end

-- a run ends or restarts
function BossService.Clear()
	for enemy in tells do
		clearTell(enemy)
	end
	for e in jobs do
		cleanUp(e)
	end
	table.clear(said)
	runToken += 1
	for _, fn in BossService.OnClear do
		fn()
	end
end

return BossService
