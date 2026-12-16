-- The little that drifts in each battle map's air (src/shared/MapMood.luau: fireflies in the forest, embers over the
-- fortress, glints in the caves, mist and thin rain on the cliffs, wisps in the crypt). Built on each client: a box
-- of air that stays round the place the camera looks at, with one or two slow emitters in it. The specks live in
-- the world, so they stay put when the hero walks.
-- 6A restraint: rare, small, short. Half as many on a weak phone (graphics quality 1-3).
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MapMood = require(ReplicatedStorage.Shared.MapMood)
local Ground = require(ReplicatedStorage.Shared.Ground)

local boxes = {} -- { part, spec }
local current

local function sequence(points)
	local keys = {}
	for _, p in points do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(keys)
end

local function share()
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	return ok and level >= 1 and level <= 3 and 0.5 or 1
end

local function clear()
	for _, b in boxes do
		b.part:Destroy()
	end
	table.clear(boxes)
end

local function build(theme)
	clear()
	local mood = MapMood.For(theme)
	for _, spec in mood and mood.Air or {} do
		local part = Instance.new("Part")
		part.Name = "MapAir" .. spec.Name
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = spec.Box
		local e = Instance.new("ParticleEmitter")
		e.Name = spec.Name
		e.Texture = spec.Texture
		e.Rate = spec.Rate * share()
		e.Lifetime = NumberRange.new(spec.Lifetime[1], spec.Lifetime[2])
		e.Speed = NumberRange.new(spec.Speed[1], spec.Speed[2])
		e.SpreadAngle = Vector2.new(spec.Spread, spec.Spread)
		e.EmissionDirection = spec.Direction or Enum.NormalId.Top
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Size = sequence(spec.Size)
		e.Transparency = sequence(spec.Transparency)
		e.Color = ColorSequence.new(spec.Color[1], spec.Color[2])
		e.LightEmission = spec.LightEmission
		e.LightInfluence = 0
		e.Drag = spec.Drag or 0
		e.Acceleration = spec.Accel or Vector3.zero
		e.LockedToPart = false
		if spec.RotSpeed then
			e.Rotation = NumberRange.new(0, 360)
			e.RotSpeed = NumberRange.new(spec.RotSpeed[1], spec.RotSpeed[2])
		end
		if spec.Streak then
			e.Orientation = Enum.ParticleOrientation.VelocityParallel
			e.Squash = NumberSequence.new(spec.Squash or 0)
		end
		e.Parent = part
		part.Parent = workspace
		table.insert(boxes, { part = part, spec = spec })
	end
end

local function place()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local focus = camera.Focus.Position
	local ground = Ground.At(focus.X, focus.Z)
	for _, b in boxes do
		b.part.CFrame = CFrame.new(focus.X - (b.spec.Upwind or 0), ground + b.spec.Height, focus.Z)
	end
end

local function update()
	local theme = Lighting:GetAttribute("Mood")
	if theme ~= current then
		current = theme
		build(theme)
		place()
	end
end

Lighting:GetAttributeChangedSignal("Mood"):Connect(update)
update()

local wait = 0
RunService.Heartbeat:Connect(function(dt)
	wait -= dt
	if wait <= 0 and #boxes > 0 then
		wait = 0.4
		place()
	end
end)
