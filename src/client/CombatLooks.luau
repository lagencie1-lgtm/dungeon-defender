-- Short visual effects: arrows, explosions, frost rings, sword swings.
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Effects = {}
local tier = 0

function Effects.SetTier(value)
	tier = value
end

-- 6A restraint: effects are smaller and lighter than the first instinct
Effects.SizeScale = 0.6
Effects.CountScale = 0.5

local function folder()
	return workspace:FindFirstChild("LocalCombatEffects") or workspace
end

local function fxPart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	for k, v in props do
		p[k] = v
	end
	p.Parent = folder()
	return p
end

-- a small glowing bolt flying from one point to another
function Effects.Bolt(from, to, color, size, time)
	time = time or 0.15
	local p = fxPart({
		Size = Vector3.new(size or 0.4, size or 0.4, math.max((to - from).Magnitude * 0.3, 1)),
		CFrame = CFrame.lookAt(from, to),
		Color = color,
	})
	TweenService:Create(p, TweenInfo.new(time, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(to, to + (to - from)) }):Play()
	Debris:AddItem(p, time)
end

-- a ball that grows and fades (explosions, whirlwind, frost)
function Effects.Burst(position, radius, color, time, transparency)
	time = time or 0.35
	-- 6A: never a wall of colour; capped and see-through
	radius = math.min(radius * Effects.SizeScale, 6)
	local p = fxPart({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one,
		Position = position,
		Color = color,
		Transparency = math.max(transparency or 0.3, 0.55),
	})
	TweenService:Create(p, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * radius * 2,
		Transparency = 1,
	}):Play()
	Debris:AddItem(p, time)
end

-- floating text, like damage numbers or "+15 gold"
function Effects.Text(position, text, color, scale)
	scale = scale or 1
	local anchor = fxPart({ Size = Vector3.one * 0.1, Position = position, Transparency = 1 })
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(120 * scale, 30 * scale)
	gui.MaxDistance = 160
	gui.AlwaysOnTop = true
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = gui
	TweenService:Create(anchor, TweenInfo.new(0.9), { Position = position + Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(0.9), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, 0.9)
end

-------------------------------------------------------------------------------
-- particles (textures that come with Roblox)
-------------------------------------------------------------------------------
Effects.Textures = {
	Sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	Fire = "rbxasset://textures/particles/fire_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Sparks = "rbxasset://textures/particles/fire_sparks_main.dds",
	Shockwave = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	Glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
}

-- a one-time puff of particles at a spot
-- opts: Texture, Color, Count, Size, Speed, Life, Spread (degrees), Drag, Gravity
function Effects.Particles(position, opts)
	local holder = fxPart({ Size = Vector3.one * 0.2, Position = position, Transparency = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Texture = Effects.Textures[opts.Texture or "Sparkle"] or opts.Texture
	e.Color = ColorSequence.new(opts.Color or Color3.new(1, 1, 1), opts.Color2 or opts.Color or Color3.new(1, 1, 1))
	e.LightEmission = opts.LightEmission or 1
	local size = (opts.Size or 1) * Effects.SizeScale
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * (opts.EndSize or 0.2)) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	local life = opts.Life or 0.6
	e.Lifetime = NumberRange.new(life * 0.6, life)
	local speed = opts.Speed or 12
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(opts.Spread or 180, opts.Spread or 180)
	e.Drag = opts.Drag or 2
	e.Acceleration = Vector3.new(0, opts.Gravity or 0, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-180, 180)
	e.Rate = 0
	e.Parent = holder
	e:Emit(math.max(1, math.floor((opts.Count or 20) * Effects.CountScale / (tier + 1))))
	Debris:AddItem(holder, life + 0.5)
end

-- a glowing ball that flies with a trail, then pops with sparks
function Effects.Projectile(from, to, color, size, time)
	time = time or 0.25
	size = size or 1
	local ball = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * size, Position = from, Color = color })
	if tier < 2 then
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, size * 0.35, 0)
		a0.Parent = ball
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -size * 0.35, 0)
		a1.Parent = ball
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.Color = ColorSequence.new(color)
		trail.LightEmission = 1
		trail.Lifetime = 0.25
		trail.Transparency = NumberSequence.new(0.2, 1)
		trail.Parent = ball
	end
	TweenService:Create(ball, TweenInfo.new(time, Enum.EasingStyle.Linear), { Position = to }):Play()
	task.delay(time, function()
		ball.Transparency = 1
		Effects.Particles(to, { Color = color, Count = math.floor(10 + size * 8), Size = size * 0.8, Speed = 10 + size * 4, Life = 0.4 })
		Debris:AddItem(ball, 0.3)
	end)
end

-- pieces that fly outwards from a spot and fade (ice shards, rocks, splinters)
function Effects.Shards(position, radius, color, count, material)
	local pieces = math.max(3, math.floor((count or 10) / (tier + 1)))
	for i = 1, pieces do
		local angle = (i / pieces) * math.pi * 2 + math.random() * 0.4
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local shard = fxPart({
			Size = Vector3.new(0.5, 0.5 + math.random() * 1.2, 0.5),
			CFrame = CFrame.lookAt(position, position + dir) * CFrame.Angles(math.rad(-60), 0, 0),
			Color = color,
			Material = material or Enum.Material.Neon,
			Transparency = 0.1,
		})
		local target = CFrame.lookAt(position + dir * radius + Vector3.new(0, math.random() * 2, 0), position + dir * (radius + 1))
			* CFrame.Angles(math.rad(-80), 0, 0)
		TweenService:Create(shard, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ CFrame = target, Transparency = 1 }):Play()
		Debris:AddItem(shard, 0.5)
	end
end

-- a sword swing: a glowing arc in front of the hero
function Effects.Arc(cframe, radius, color, wide)
	local segments = 9 - tier * 2
	local spread = wide and math.rad(220) or math.rad(140)
	for i = 0, segments - 1 do
		local a = -spread / 2 + spread * i / (segments - 1)
		local piece = fxPart({
			Size = Vector3.new(0.25, 0.6, radius * spread / segments * 1.2),
			CFrame = cframe * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -radius) * CFrame.Angles(0, math.pi / 2, 0),
			Color = color,
			Transparency = 1,
		})
		task.delay(i * 0.012, function()
			piece.Transparency = 0.15
			TweenService:Create(piece, TweenInfo.new(0.22), { Transparency = 1, Size = piece.Size * Vector3.new(1, 0.2, 1) }):Play()
		end)
		Debris:AddItem(piece, 0.4)
	end
end

-- a zig-zag lightning bolt
function Effects.Lightning(from, to, color)
	local points = { from }
	local steps = 6 - tier   -- (more corners: jagged)
	for i = 1, steps - 1 do
		local p = from:Lerp(to, i / steps)
		table.insert(points, p + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2.5)
	end
	table.insert(points, to)
	-- (2026-11-27, shot polish: a thicker jagged bolt with a bright core, held a little longer so it registers on a phone)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local glow = fxPart({
			Size = Vector3.new(0.75, 0.75, (b - a).Magnitude + 0.3),
			CFrame = CFrame.lookAt((a + b) / 2, b),
			Color = color,
			Transparency = 0.35,
		})
		local core = fxPart({
			Size = Vector3.new(0.26, 0.26, (b - a).Magnitude + 0.2),
			CFrame = CFrame.lookAt((a + b) / 2, b),
			Color = Color3.fromRGB(250, 245, 255),
		})
		for _, p in { glow, core } do
			TweenService:Create(p, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
			Debris:AddItem(p, 0.28)
		end
	end
end

-- A lobbed boulder (the Boulder Catapult): a slate ball on a high arc, and a thin ring on the ground where it will
-- land, shown from the moment it leaves (the telegraph: the hero can see what the catapult aims at). The arc is a
-- parabola stepped every frame, never a tween: it rises and falls with weight.
function Effects.Lob(from, to, time, size, color, radius)
	local RunService = game:GetService("RunService")
	local ball = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * (size or 2), Position = from, Color = color,
		Material = Enum.Material.Slate })
	local ring = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 1, 1),
		CFrame = CFrame.new(to + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(235, 220, 190),
		Transparency = 0.75 })
	local height = math.max(8, (to - from).Magnitude * 0.3)
	local started = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local a = math.min(1, (os.clock() - started) / time)
		ball.Position = from:Lerp(to, a) + Vector3.new(0, 4 * height * a * (1 - a), 0)
		-- the ring closes in on the landing spot: wide at the throw, the blast's size at the hit
		local r = (radius or 8) * (1.6 - 0.6 * a)
		ring.Size = Vector3.new(0.12, r * 2, r * 2)
		if a >= 1 then
			connection:Disconnect()
			ball:Destroy()
			ring:Destroy()
			Effects.Shards(to, (radius or 8) * 0.5, color, 6, Enum.Material.Slate)
		end
	end)
end

-- A Hornet Hive's volley: one small dart per hornet, from the hive to its monster on a short curve. No trail and no
-- pop: up to seven fly twice a second from one hive, and the hit shows on the monster.
function Effects.Stings(from, aims, color, time, size)
	local RunService = game:GetService("RunService")
	local darts = {}
	for i, aim in aims do
		local mid = from:Lerp(aim, 0.5) + Vector3.new(math.sin(i * 2.4) * 1.6, 1.2 + (i % 3) * 0.5, math.cos(i * 2.4) * 1.6)
		darts[i] = { part = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * (size or 0.45), Position = from, Color = color }),
			mid = mid, aim = aim }
	end
	local started = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local a = math.min(1, (os.clock() - started) / time)
		for _, dart in darts do
			-- (a curve through a point beside the straight line: hornets don't fly like arrows)
			dart.part.Position = from:Lerp(dart.mid, a):Lerp(dart.mid:Lerp(dart.aim, a), a)
		end
		if a >= 1 then
			connection:Disconnect()
			for _, dart in darts do
				dart.part:Destroy()
			end
		end
	end)
end

-- Burning ground (a Wildfire Flame Cannon): a low, see-through patch of embers for `time` seconds. Small and quiet:
-- the fire that matters is the one on the goblins.
function Effects.GroundFire(position, radius, time)
	local patch = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, radius * 2, radius * 2),
		CFrame = CFrame.new(position + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Color = Color3.fromRGB(255, 130, 50), Transparency = 0.82 })
	if tier < 2 then
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/fire_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 80, 30))
		e.Size = NumberSequence.new(1.2, 0.2)
		e.Transparency = NumberSequence.new(0.3, 1)
		e.Lifetime = NumberRange.new(0.4, 0.7)
		e.Speed = NumberRange.new(2, 4)
		e.Rate = tier == 0 and 14 or 7
		e.EmissionDirection = Enum.NormalId.Right -- (the cylinder lies on its side: Right is up)
		e.Shape = Enum.ParticleEmitterShape.Cylinder
		e.Parent = patch
	end
	TweenService:Create(patch, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, math.max(0, time - 0.5)),
		{ Transparency = 1 }):Play()
	Debris:AddItem(patch, time)
end

return Effects
