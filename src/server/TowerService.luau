-- Defenders: placing, upgrading, selling, and shooting at goblins.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local State = require(script.Parent.State)
local EnemyService = require(script.Parent.EnemyService)
local Effects = require(script.Parent.Effects)
local Sound = require(script.Parent.Sound)
local Clock = require(script.Parent.Clock)
local DataService = require(script.Parent.DataService)
local QuestService = require(script.Parent.QuestService)
local ArtService = require(script.Parent.ArtService)
local StoreService = require(script.Parent.StoreService)
local SeasonService = require(script.Parent.SeasonService)
local Telemetry = require(script.Parent.Telemetry)
local Ground = require(ReplicatedStorage.Shared.Ground)
local MapOutline = require(ReplicatedStorage.Shared.MapOutline)
local Mastery = require(ReplicatedStorage.Shared.Mastery)
local Units = require(ReplicatedStorage.Shared.Units)
local UnitService = require(script.Parent.UnitService)

local TowerService = {}

-- [model] = { type, level, spent, nextShot, position, muzzle, kicker, turners }
local towers = {}

-- co-op ownership (docs/coop.md): t.owner built it; t.paid[player] = mana each player put in (false = no player)
local function payerKey(p)
	return (typeof(p) == "Instance" and p:IsA("Player")) and p or false
end

local function isOtherPlayer(owner, p)
	return typeof(owner) == "Instance" and owner.Parent ~= nil and owner ~= p
end

local function addPaid(t, payer, amount)
	t.paid = t.paid or {}
	local key = payerKey(payer)
	t.paid[key] = (t.paid[key] or 0) + amount
	-- (the owner's Sell button shows only their own part: Spent - HelpSpent)
	local help = 0
	for p, a in t.paid do
		if p and p ~= t.owner then
			help += a
		end
	end
	if t.model then
		t.model:SetAttribute("HelpSpent", help > 0 and help or nil)
	end
end
local turrets = {} -- the Engineer's mini turrets
local runWall -- (the path defenders' heartbeat, below)
local refreshAuras -- (the War Drums' reach, below)
local clearPiles -- (a Thorn Sower's piles, below)
local clearGuards -- (a Guard Post's guards, below)
local boostedOf -- (a defender's numbers right now, below)
local fires = {} -- burning ground left by a Wildfire Flame Cannon: { position, radius, dps, until, tower }

local function newPart(model, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	p.Parent = model
	return p
end

-- what each defender looks like. Each returns:
-- muzzle offset (where shots come from), the part that kicks when shooting,
-- and parts that turn to face the target (optional)
local BUILDERS = {
	Ranger = function(model, at, color)
		newPart(model, { Name = "Base", Size = Vector3.new(5, 1, 5), CFrame = at * CFrame.new(0, 0.5, 0),
			Color = Color3.fromRGB(90, 80, 70), Material = Enum.Material.Cobblestone })
		newPart(model, { Name = "Post", Size = Vector3.new(3, 7, 3), CFrame = at * CFrame.new(0, 4.5, 0),
			Color = Color3.fromRGB(110, 75, 45), Material = Enum.Material.WoodPlanks })
		newPart(model, { Name = "Platform", Size = Vector3.new(4.5, 0.6, 4.5), CFrame = at * CFrame.new(0, 8.3, 0),
			Color = Color3.fromRGB(90, 60, 35), Material = Enum.Material.Wood })
		local archer = newPart(model, { Name = "Archer", Size = Vector3.new(1.4, 2.4, 1.4), CFrame = at * CFrame.new(0, 9.8, 0),
			Color = color })
		local hood = newPart(model, { Name = "Hood", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.4,
			CFrame = at * CFrame.new(0, 11.4, 0), Color = color:Lerp(Color3.new(0, 0, 0), 0.3) })
		local bow = newPart(model, { Name = "Bow", Size = Vector3.new(2.4, 0.2, 0.2), CFrame = at * CFrame.new(0, 10, -0.9),
			Color = Color3.fromRGB(120, 80, 40), Material = Enum.Material.Wood })
		return Vector3.new(0, 10.5, 0), archer, { archer, hood, bow }
	end,
	FlameCannon = function(model, at, color)
		newPart(model, { Name = "Base", Size = Vector3.new(5.5, 1.5, 5.5), CFrame = at * CFrame.new(0, 0.75, 0),
			Color = Color3.fromRGB(60, 55, 55), Material = Enum.Material.Slate })
		newPart(model, { Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.one * 4,
			CFrame = at * CFrame.new(0, 3, 0), Color = Color3.fromRGB(50, 45, 45), Material = Enum.Material.Metal })
		local barrel = newPart(model, { Name = "Barrel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 1.8, 1.8),
			CFrame = at * CFrame.new(0, 4.2, -1.5) * CFrame.Angles(0, math.pi / 2, math.rad(25)),
			Color = Color3.fromRGB(70, 60, 55), Material = Enum.Material.Metal })
		local glow = newPart(model, { Name = "Glow", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.3,
			CFrame = at * CFrame.new(0, 5.3, -3.2), Color = color, Material = Enum.Material.Neon, CanCollide = false })
		Instance.new("Fire", glow).Size = 2
		return Vector3.new(0, 5.3, -3.2), barrel, nil
	end,
	FrostCrystal = function(model, at, color)
		newPart(model, { Name = "Base", Size = Vector3.new(5, 1, 5), CFrame = at * CFrame.new(0, 0.5, 0),
			Color = Color3.fromRGB(200, 210, 230), Material = Enum.Material.Ice })
		local crystal = newPart(model, { Name = "Crystal", Size = Vector3.new(2.2, 6, 2.2),
			CFrame = at * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, math.rad(45), 0),
			Color = color, Material = Enum.Material.Glass, Transparency = 0.2 })
		for i = 0, 2 do
			newPart(model, { Name = "Shard", Size = Vector3.new(1, 3, 1),
				CFrame = at * CFrame.Angles(0, i * math.pi * 2 / 3, 0) * CFrame.new(1.8, 2.2, 0) * CFrame.Angles(0, 0, math.rad(-20)),
				Color = color, Material = Enum.Material.Glass, Transparency = 0.2 })
		end
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 12
		light.Parent = crystal
		return Vector3.new(0, 5, 0), crystal, nil
	end,
	StormObelisk = function(model, at, color)
		newPart(model, { Name = "Base", Size = Vector3.new(5, 1.2, 5), CFrame = at * CFrame.new(0, 0.6, 0),
			Color = Color3.fromRGB(50, 45, 70), Material = Enum.Material.Slate })
		newPart(model, { Name = "Pillar", Size = Vector3.new(2, 9, 2), CFrame = at * CFrame.new(0, 5.7, 0),
			Color = Color3.fromRGB(70, 60, 100), Material = Enum.Material.Slate })
		newPart(model, { Name = "Tip", Size = Vector3.new(1.2, 1.2, 1.2),
			CFrame = at * CFrame.new(0, 10.6, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
			Color = Color3.fromRGB(70, 60, 100), Material = Enum.Material.Slate })
		local orb = newPart(model, { Name = "Orb", Shape = Enum.PartType.Ball, Size = Vector3.one * 2.2,
			CFrame = at * CFrame.new(0, 12.2, 0), Color = color, Material = Enum.Material.Neon, CanCollide = false })
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 14
		light.Brightness = 2
		light.Parent = orb
		return Vector3.new(0, 12.2, 0), orb, nil
	end,
	Ballista = function(model, at, color)
		newPart(model, { Name = "Base", Size = Vector3.new(6, 1, 6), CFrame = at * CFrame.new(0, 0.5, 0),
			Color = Color3.fromRGB(80, 70, 60), Material = Enum.Material.Cobblestone })
		newPart(model, { Name = "Stand", Size = Vector3.new(1.6, 3, 1.6), CFrame = at * CFrame.new(0, 2.5, 0),
			Color = color, Material = Enum.Material.Wood })
		local rail = newPart(model, { Name = "Rail", Size = Vector3.new(1, 0.8, 7), CFrame = at * CFrame.new(0, 4.4, 0),
			Color = color:Lerp(Color3.new(0, 0, 0), 0.2), Material = Enum.Material.WoodPlanks })
		local arms = newPart(model, { Name = "Arms", Size = Vector3.new(7, 0.5, 0.5), CFrame = at * CFrame.new(0, 4.6, -2.5),
			Color = color, Material = Enum.Material.Wood })
		local bolt = newPart(model, { Name = "BoltRest", Size = Vector3.new(0.3, 0.3, 4), CFrame = at * CFrame.new(0, 5, -1),
			Color = Color3.fromRGB(180, 180, 190), Material = Enum.Material.Metal })
		return Vector3.new(0, 5, -3), rail, { rail, arms, bolt }
	end,
	-- only until its painted model is uploaded (art/blender/tower_barricade_detail.py): logs across the path
	Barricade = function(model, at, color)
		-- (it reaches down to the lowest road under it like a plinth, so test/ground measures the look's real float,
		-- at most 0.35 studs: steeper spots are refused above)
		newPart(model, { Name = "Base", Size = Vector3.new(Config.PathWidth, 0.3 + drop, 2), CFrame = at * CFrame.new(0, (0.3 - drop) / 2, 0),
			Transparency = 1, CanCollide = false })
		local wood = Color3.fromRGB(120, 82, 50)
		for i = 0, 2 do
			newPart(model, { Name = "Log", Shape = Enum.PartType.Cylinder, Size = Vector3.new(Config.PathWidth + 1, 1.15, 1.15),
				CFrame = at * CFrame.new(0, 0.6 + i * 1.05, 0), Color = wood:Lerp(color, i * 0.15), Material = Enum.Material.Wood })
		end
		for _, x in { -Config.PathWidth / 2 - 0.2, Config.PathWidth / 2 + 0.2 } do
			newPart(model, { Name = "Post", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4.4, 0.9, 0.9),
				CFrame = at * CFrame.new(x, 2.2, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = wood, Material = Enum.Material.Wood })
		end
		return Vector3.new(0, 3, 0), nil, nil
	end,
	-- The new defenders (2026-12-18): part-built shapes until their painted models are made (the usual art route:
	-- painting, Tripo model, level looks). Each reads by its outline: a well, a drum, a throwing arm, a flower, a cart.
	ManaWell = function(model, at, color)
		newPart(model, { Name = "Base", Size = Vector3.new(5, 0.8, 5), CFrame = at * CFrame.new(0, 0.4, 0),
			Color = Color3.fromRGB(96, 92, 88), Material = Enum.Material.Cobblestone })
		newPart(model, { Name = "Ring", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.2, 4.2, 4.2),
			CFrame = at * CFrame.new(0, 1.9, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(120, 114, 106),
			Material = Enum.Material.Cobblestone })
		local water = newPart(model, { Name = "Water", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 3.2, 3.2),
			CFrame = at * CFrame.new(0, 3.0, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = color, Material = Enum.Material.Neon,
			CanCollide = false })
		for _, x in { -1.9, 1.9 } do
			newPart(model, { Name = "Post", Size = Vector3.new(0.5, 4.4, 0.5), CFrame = at * CFrame.new(x, 5.0, 0),
				Color = Color3.fromRGB(110, 75, 45), Material = Enum.Material.WoodPlanks })
		end
		newPart(model, { Name = "Roof", Size = Vector3.new(5.2, 0.5, 3.4), CFrame = at * CFrame.new(0, 7.4, 0),
			Color = Color3.fromRGB(70, 90, 150), Material = Enum.Material.Slate })
		return Vector3.new(0, 3.2, 0), water, nil
	end,
	WarDrum = function(model, at, color)
		newPart(model, { Name = "Base", Size = Vector3.new(5, 0.8, 5), CFrame = at * CFrame.new(0, 0.4, 0),
			Color = Color3.fromRGB(96, 80, 64), Material = Enum.Material.WoodPlanks })
		local drum = newPart(model, { Name = "Drum", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.2, 4.4, 4.4),
			CFrame = at * CFrame.new(0, 2.4, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = color, Material = Enum.Material.Wood })
		newPart(model, { Name = "Skin", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.25, 4.1, 4.1),
			CFrame = at * CFrame.new(0, 4.1, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(230, 215, 180),
			Material = Enum.Material.Fabric })
		newPart(model, { Name = "Pole", Size = Vector3.new(0.4, 7.5, 0.4), CFrame = at * CFrame.new(-2.1, 4.5, 2.1),
			Color = Color3.fromRGB(90, 60, 35), Material = Enum.Material.Wood })
		newPart(model, { Name = "Flag", Size = Vector3.new(0.15, 2.2, 2.6), CFrame = at * CFrame.new(-2.1, 7.0, 0.7),
			Color = color:Lerp(Color3.new(1, 1, 1), 0.15), Material = Enum.Material.Fabric, CanCollide = false })
		return Vector3.new(0, 4.4, 0), drum, nil
	end,
	BoulderCatapult = function(model, at, color)
		newPart(model, { Name = "Base", Size = Vector3.new(5.5, 0.9, 6), CFrame = at * CFrame.new(0, 0.45, 0),
			Color = Color3.fromRGB(100, 72, 46), Material = Enum.Material.WoodPlanks })
		for _, x in { -2.0, 2.0 } do
			newPart(model, { Name = "Frame", Size = Vector3.new(0.7, 4.2, 0.7), CFrame = at * CFrame.new(x, 3.0, 0.6),
				Color = Color3.fromRGB(90, 60, 35), Material = Enum.Material.Wood })
		end
		newPart(model, { Name = "Axle", Size = Vector3.new(4.8, 0.6, 0.6), CFrame = at * CFrame.new(0, 4.9, 0.6),
			Color = Color3.fromRGB(70, 62, 58), Material = Enum.Material.Metal })
		local arm = newPart(model, { Name = "Arm", Size = Vector3.new(0.7, 0.7, 7.5),
			CFrame = at * CFrame.new(0, 5.3, 0.6) * CFrame.Angles(math.rad(-28), 0, 0), Color = Color3.fromRGB(120, 85, 50),
			Material = Enum.Material.Wood })
		newPart(model, { Name = "Boulder", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.9,
			CFrame = at * CFrame.new(0, 7.6, 3.6), Color = color, Material = Enum.Material.Slate, CanCollide = false })
		return Vector3.new(0, 7.6, 3.6), arm, nil
	end,
	VenomBloom = function(model, at, color)
		newPart(model, { Name = "Base", Size = Vector3.new(4.6, 0.8, 4.6), CFrame = at * CFrame.new(0, 0.4, 0),
			Color = Color3.fromRGB(84, 70, 52), Material = Enum.Material.Ground })
		newPart(model, { Name = "Stalk", Size = Vector3.new(1.0, 5.0, 1.0), CFrame = at * CFrame.new(0, 3.3, 0),
			Color = Color3.fromRGB(70, 120, 50), Material = Enum.Material.Grass })
		for i = 0, 3 do
			newPart(model, { Name = "Petal", Size = Vector3.new(0.5, 1.2, 2.8),
				CFrame = at * CFrame.new(0, 6.2, 0) * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 0, -1.6) * CFrame.Angles(math.rad(25), 0, 0),
				Color = Color3.fromRGB(150, 70, 160), Material = Enum.Material.Fabric, CanCollide = false })
		end
		local bulb = newPart(model, { Name = "Bulb", Shape = Enum.PartType.Ball, Size = Vector3.one * 2.2,
			CFrame = at * CFrame.new(0, 6.6, 0), Color = color, Material = Enum.Material.SmoothPlastic })
		return Vector3.new(0, 6.8, 0), bulb, nil
	end,
	ThornSower = function(model, at, color)
		newPart(model, { Name = "Base", Size = Vector3.new(5, 0.8, 5), CFrame = at * CFrame.new(0, 0.4, 0),
			Color = Color3.fromRGB(96, 80, 64), Material = Enum.Material.WoodPlanks })
		newPart(model, { Name = "Cart", Size = Vector3.new(4, 2.2, 3.4), CFrame = at * CFrame.new(0, 2.1, 0),
			Color = Color3.fromRGB(110, 78, 48), Material = Enum.Material.WoodPlanks })
		for i = 0, 4 do
			newPart(model, { Name = "Thorn", Size = Vector3.new(0.35, 2.4, 0.35),
				CFrame = at * CFrame.new(-1.4 + i * 0.7, 3.8, (i % 2) * 0.8 - 0.4) * CFrame.Angles(math.rad(12 * (i - 2)), 0, math.rad(8 * (i - 2))),
				Color = color, Material = Enum.Material.Wood, CanCollide = false })
		end
		local scoop = newPart(model, { Name = "Scoop", Size = Vector3.new(1.6, 0.4, 4.4),
			CFrame = at * CFrame.new(0, 4.2, -1.4) * CFrame.Angles(math.rad(20), 0, 0), Color = Color3.fromRGB(90, 60, 35),
			Material = Enum.Material.Wood })
		return Vector3.new(0, 5.2, -2.6), scoop, nil
	end,
	-- The second batch (2026-12-18), part-built until their painted models are made: a crystal on a tripod, a carved
	-- post with wings, a hive on a stump, a hut with a banner.
	SunPrism = function(model, at, color)
		newPart(model, { Name = "Base", Size = Vector3.new(4.8, 0.8, 4.8), CFrame = at * CFrame.new(0, 0.4, 0),
			Color = Color3.fromRGB(170, 160, 140), Material = Enum.Material.Cobblestone })
		for i = 0, 2 do
			newPart(model, { Name = "Leg", Size = Vector3.new(0.45, 5.2, 0.45),
				CFrame = at * CFrame.Angles(0, i * math.pi * 2 / 3, 0) * CFrame.new(0, 3.1, 1.2) * CFrame.Angles(math.rad(16), 0, 0),
				Color = Color3.fromRGB(190, 150, 70), Material = Enum.Material.Metal })
		end
		local prism = newPart(model, { Name = "Prism", Size = Vector3.new(1.9, 2.6, 1.9),
			CFrame = at * CFrame.new(0, 6.6, 0) * CFrame.Angles(0, math.rad(45), 0), Color = color, Material = Enum.Material.Glass,
			Transparency = 0.15, CanCollide = false })
		return Vector3.new(0, 6.6, 0), prism, nil
	end,
	GaleTotem = function(model, at, color)
		newPart(model, { Name = "Base", Size = Vector3.new(4.4, 0.8, 4.4), CFrame = at * CFrame.new(0, 0.4, 0),
			Color = Color3.fromRGB(120, 112, 100), Material = Enum.Material.Cobblestone })
		local post = newPart(model, { Name = "Post", Shape = Enum.PartType.Cylinder, Size = Vector3.new(6.6, 1.7, 1.7),
			CFrame = at * CFrame.new(0, 4.1, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(120, 85, 55),
			Material = Enum.Material.Wood })
		for _, x in { -1, 1 } do
			newPart(model, { Name = "Wing", Size = Vector3.new(2.6, 0.3, 1.5),
				CFrame = at * CFrame.new(x * 2.0, 6.2, 0) * CFrame.Angles(0, 0, math.rad(-22 * x)), Color = color,
				Material = Enum.Material.Fabric, CanCollide = false })
		end
		newPart(model, { Name = "Mask", Size = Vector3.new(1.5, 1.5, 0.4), CFrame = at * CFrame.new(0, 5.0, -0.9), Color = color,
			Material = Enum.Material.SmoothPlastic, CanCollide = false })
		return Vector3.new(0, 7.0, 0), post, nil
	end,
	HornetHive = function(model, at, color)
		newPart(model, { Name = "Base", Size = Vector3.new(4.6, 0.8, 4.6), CFrame = at * CFrame.new(0, 0.4, 0),
			Color = Color3.fromRGB(92, 78, 56), Material = Enum.Material.Ground })
		newPart(model, { Name = "Stump", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.0, 2.6, 2.6),
			CFrame = at * CFrame.new(0, 2.3, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(110, 78, 48),
			Material = Enum.Material.Wood })
		local hive
		for i, size in { 3.4, 2.9, 2.1 } do
			local part = newPart(model, { Name = "Hive", Shape = Enum.PartType.Ball, Size = Vector3.one * size,
				CFrame = at * CFrame.new(0, 4.2 + (i - 1) * 1.25, 0), Color = color:Lerp(Color3.fromRGB(120, 80, 30), (i - 1) * 0.12),
				Material = Enum.Material.Sand, CanCollide = false })
			hive = hive or part
		end
		newPart(model, { Name = "Door", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.9, CFrame = at * CFrame.new(0, 4.2, -1.5),
			Color = Color3.fromRGB(40, 28, 16), Material = Enum.Material.SmoothPlastic, CanCollide = false })
		return Vector3.new(0, 4.4, -1.7), hive, nil
	end,
	GuardPost = function(model, at, color)
		newPart(model, { Name = "Base", Size = Vector3.new(5, 0.8, 5), CFrame = at * CFrame.new(0, 0.4, 0),
			Color = Color3.fromRGB(110, 104, 96), Material = Enum.Material.Cobblestone })
		local hut = newPart(model, { Name = "Hut", Size = Vector3.new(3.6, 3.4, 3.2), CFrame = at * CFrame.new(0, 2.5, 0.3),
			Color = Color3.fromRGB(150, 110, 70), Material = Enum.Material.WoodPlanks })
		newPart(model, { Name = "Roof", Size = Vector3.new(4.4, 0.6, 4.0), CFrame = at * CFrame.new(0, 4.5, 0.3) * CFrame.Angles(math.rad(-10), 0, 0),
			Color = color, Material = Enum.Material.Slate })
		newPart(model, { Name = "Pole", Size = Vector3.new(0.35, 7.0, 0.35), CFrame = at * CFrame.new(2.0, 4.3, -1.6),
			Color = Color3.fromRGB(90, 60, 35), Material = Enum.Material.Wood })
		newPart(model, { Name = "Banner", Size = Vector3.new(0.15, 2.4, 1.6), CFrame = at * CFrame.new(2.0, 6.4, -0.7), Color = color,
			Material = Enum.Material.Fabric, CanCollide = false })
		return Vector3.new(0, 3, -2), hut, nil
	end,
	-- while its Tripo look (LEVEL_LOOKS.HexLantern) is still loading or failed to load: a stone post with a
	-- lantern of sea-green glass on a hook. Its light is the gameplay (EnemyService.Revealers), so the glow stays small
	HexLantern = function(model, at, color)
		newPart(model, { Name = "Base", Size = Vector3.new(4.4, 0.9, 4.4), CFrame = at * CFrame.new(0, 0.45, 0),
			Color = Color3.fromRGB(88, 92, 96), Material = Enum.Material.Slate })
		newPart(model, { Name = "Post", Size = Vector3.new(1.1, 6.6, 1.1), CFrame = at * CFrame.new(0, 4.2, 0),
			Color = Color3.fromRGB(70, 62, 58), Material = Enum.Material.WoodPlanks })
		newPart(model, { Name = "Arm", Size = Vector3.new(0.5, 0.5, 2.4), CFrame = at * CFrame.new(0, 7.2, -1.1),
			Color = Color3.fromRGB(60, 56, 54), Material = Enum.Material.Metal })
		local cage = newPart(model, { Name = "Cage", Size = Vector3.new(1.5, 1.9, 1.5), CFrame = at * CFrame.new(0, 5.9, -2.1),
			Color = Color3.fromRGB(52, 50, 48), Material = Enum.Material.Metal, Transparency = 0.35 })
		local glass = newPart(model, { Name = "Glass", Size = Vector3.new(1.15, 1.45, 1.15), CFrame = at * CFrame.new(0, 5.9, -2.1),
			Color = color, Material = Enum.Material.Neon, CanCollide = false, Transparency = 0.15 })
		newPart(model, { Name = "Cap", Size = Vector3.new(1.8, 0.35, 1.8), CFrame = at * CFrame.new(0, 7, -2.1),
			Color = Color3.fromRGB(52, 50, 48), Material = Enum.Material.Metal })
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 12
		light.Brightness = 1.2
		light.Parent = glass
		return Vector3.new(0, 5.9, -2.1), cage, nil
	end,
}

-- the Blender-built look of a defender, scaled to its height, standing on `at`.
-- Returns true when the model was used (otherwise the part-built look is used).
-- heights and shot origins of the hand-built models (art/blender/towers_hand.py prints each HEIGHT)
local MODEL_HEIGHT = { Ranger = 15.65, FlameCannon = 5.5, FrostCrystal = 8.28, StormObelisk = 13.08, Ballista = 5.93, Barricade = 4.65,
	HexLantern = 8, ManaWell = 7.6, WarDrum = 8.2, BoulderCatapult = 8.5, VenomBloom = 7.7, ThornSower = 5.2,
	SunPrism = 7.9, GaleTotem = 7.4, HornetHive = 7.7, GuardPost = 7.8 }
local MODEL_NAME = { Ranger = "tower_ranger", FlameCannon = "tower_flame", FrostCrystal = "tower_frost",
	StormObelisk = "tower_storm", Ballista = "tower_ballista", Barricade = "tower_barricade_l1" }
local MODEL_MUZZLE = { Ranger = Vector3.new(0, 8.25, -2.8), FlameCannon = Vector3.new(0, 4.6, -3.2), FrostCrystal = Vector3.new(0, 6.6, 0),
	StormObelisk = Vector3.new(0, 11.75, 0), Ballista = Vector3.new(0, 5.6, -4.6) }
-- a look per level (docs/tower-pipeline.md): the tower grows and changes as it is upgraded. Heights and muzzles
-- from the Blender builds (art/blender/tower_ranger_detail.py prints HEIGHT and MUZZLE, the archer's arrow tip). Towers without a level set keep one look.
-- Mark: where the tower mastery banner stands on this look (Config.TowerMastery), its feet relative to the tower's spot:
-- measured clear of the look for both banners (art/blender/mastery_clip.py, reviews/mastery/clip_*.json: nothing above
-- the spike crosses the look). Y above 0 is on the look's footing; -0.2 is on the ground beside it, the spike sunk in.
-- Foot: the look's own stone foot, x and z off the middle of its box, y how wide the plinth under it may be (measured
-- 2026-12-25): the hives and the first lantern hang out to one side, so their foot is up to 2 studs off the spot and
-- the plinth showed beside it; a few level 1 feet are narrower than the plinth's 4.2 studs.
local LEVEL_LOOKS = {
	-- (2026-12-08, Lemp "upload": every level look except Ballista 3 and the Barricade is now the Tripo model that won the
	-- blind judge, art/tripo/<name>/game/final.fbx from art/tripo/tower_game.py, at the same height as the kit look it
	-- replaces. Muzzle: the weapon's mouth (tower_game.py prints it); Mark: the mastery banner's spot, both banners clear
	-- of the look (art/blender/mastery_clip.py, 0 crossing triangles); Archers: on the new lookout floors, as far forward
	-- as the rail allows and under the roof's edge.)
	Ranger = {
		-- Archers: where the archer (its own model, ranger_archer) stands: feet relative to the look's bottom centre,
		-- the yaw his front looks to, his height (kept under each lookout's roof edge)
		{ Name = "tower_ranger_l1", Height = 11.36, Mark = Vector3.new(-4.47, -0.20, 0.54), Muzzle = Vector3.new(-0.75, 7.6, -1.5),
			-- (2026-12-08, measured on the Tripo looks: the film's probe saw no archer head from the run camera. The
			-- feet now stand on the lookout floor and the head sits in the open window band, above the rail and under
			-- the eave: floor 5.3, window 6.2-8.2. Each themed skin has its own lookout, so its own spot.)
			Archers = { { Vector3.new(-0.6, 5.3, -1.3), 30, 2.85 } },
			Themes = { frostfall = { Archers = { { Vector3.new(-0.6, 5.16, -1.3), 30, 2.7 } } },   -- (floor 5.16, window 6.5-7.8)
				scrapworks = { Archers = { { Vector3.new(-0.6, 5.31, -1.3), 30, 2.9 } } },   -- (floor 5.31, window 6.2-8.2)
				-- the summoned units' own looks (shared/Units LookName), measured by art/tripo/archer_floor.py
				volleyranger = { Archers = { { Vector3.new(-0.6, 5.34, -1.3), 30, 2.85 } } },
				starfallranger = { Archers = { { Vector3.new(-0.6, 5.34, -1.3), 30, 2.85 } } } } },   -- (both floor 5.34, eave 9.17)
		{ Name = "tower_ranger_l2", Height = 14.11, Mark = Vector3.new(-4.47, -0.20, 0.54), Muzzle = Vector3.new(-0.75, 8.8, -2.1),
			Archers = { { Vector3.new(-0.6, 6.59, -1.9), 30, 2.3 } },   -- (floor 6.59, window 7.5-8.8, the eave from 9.0)
			Themes = { frostfall = { Archers = { { Vector3.new(-0.6, 6.14, -1.9), 30, 2.9 } } },   -- (floor 6.14, window 7.5-9.0)
				scrapworks = { Archers = { { Vector3.new(-0.6, 5.9, -1.9), 30, 2.95 } } },   -- (floor 5.9, window 7.2-8.8)
				volleyranger = { Archers = { { Vector3.new(-0.6, 6.88, -1.9), 30, 1.85 } } },   -- (v2 2026-12-20: floor 6.88, rail 7.16, ceiling 8.76: smaller archers)
				starfallranger = { Archers = { { Vector3.new(-0.6, 6.1, -1.9), 30, 2.9 } } } } },   -- (floor 6.1, eave 9.54)
		{ Name = "tower_ranger_l3", Height = 14.12, Mark = Vector3.new(-4.96, -0.20, 0.60), Muzzle = Vector3.new(0.35, 9.5, -1.95),
			-- two archers, not mirror copies: different turns, and the game gives them different breathing
			Archers = { { Vector3.new(0.5, 7.67, -1.75), 11, 2.2 }, { Vector3.new(-1.3, 7.67, -1.45), 39, 2.2 } },   -- (floor 7.67, window 8.5-9.8, the eave from 10.0)
			Themes = {
				-- (Frostfall: the rail is low and the eave close above, floor 8.4-8.55, window 8.8-9.8: smaller archers)
				frostfall = { Archers = { { Vector3.new(0.5, 8.5, -1.75), 11, 1.65 }, { Vector3.new(-1.3, 8.55, -1.45), 39, 1.65 } } },
				scrapworks = { Archers = { { Vector3.new(0.5, 7.9, -1.75), 11, 2.0 }, { Vector3.new(-1.3, 7.9, -1.45), 39, 2.0 } } },   -- (floor 7.9, window 8.5-9.8)
				-- (Volley Ranger: its lookout floor is higher, 8.43, the eave at 10.0: smaller archers, like Frostfall's)
				volleyranger = { Archers = { { Vector3.new(0.5, 8.43, -1.75), 11, 1.45 }, { Vector3.new(-1.3, 8.43, -1.45), 39, 1.45 } } },
				-- (Starfall Ranger: floor 8.35, the eave at 10.6-10.75)
				starfallranger = { Archers = { { Vector3.new(0.5, 8.35, -1.75), 11, 1.65 }, { Vector3.new(-1.3, 8.35, -1.45), 39, 1.65 } } },
			} },
	},
	FlameCannon = {
		-- (the turret, everything above a plane cut, is Skin_barrel: it turns and recoils as one)
		{ Name = "tower_flame_l1", Height = 5.54, Mark = Vector3.new(-3.67, -0.20, 0.44), Muzzle = Vector3.new(-0.08, 3.41, -2.21) },
		{ Name = "tower_flame_l2", Height = 7.20, Mark = Vector3.new(-3.97, -0.20, 0.48), Muzzle = Vector3.new(0.24, 5.25, -3.38) },
		{ Name = "tower_flame_l3", Height = 8.47, Mark = Vector3.new(-4.77, -0.20, 0.57), Muzzle = Vector3.new(-1.20, 5.50, -3.85), Muzzles = { Vector3.new(-1.20, 5.50, -3.85), Vector3.new(1.20, 5.50, -3.85) } },   -- (the two lower barrels' mouths)
	},
	FrostCrystal = {
		-- (the crystal above the snow cap is Skin_roof: it rises and drops back on each shot)
		{ Name = "tower_frost_l1", Height = 9.82, Mark = Vector3.new(-3.87, 0.83, 0.46), Muzzle = Vector3.new(0.00, 8.14, 0.00) },
		{ Name = "tower_frost_l2", Height = 9.16, Mark = Vector3.new(-4.67, -0.20, 0.56), Muzzle = Vector3.new(0.00, 7.68, 0.00) },
		{ Name = "tower_frost_l3", Height = 10.83, Mark = Vector3.new(-4.57, -0.20, 0.55), Muzzle = Vector3.new(0.00, 8.79, 0.00) },
	},
	StormObelisk = {
		{ Name = "tower_storm_l1", Height = 5.20, Mark = Vector3.new(-3.77, -0.20, 0.45), Muzzle = Vector3.new(0.00, 4.32, 0.00) },
		{ Name = "tower_storm_l2", Height = 10.37, Mark = Vector3.new(-4.37, -0.20, 0.52), Muzzle = Vector3.new(0.00, 9.60, 0.00) },
		{ Name = "tower_storm_l3", Height = 11.94, Mark = Vector3.new(-4.37, -0.20, 0.52), Muzzle = Vector3.new(0.00, 11.30, 0.00) },   -- (the orb on the spire's top)
	},
	Ballista = {
		-- (levels 1 and 2: the crossbow, every piece above the trestle, is Skin_barrel; the muzzle at the bolt's tip)
		{ Name = "tower_ballista_l1", Height = 6.80, Mark = Vector3.new(-2.78, 0.75, 0.33), Muzzle = Vector3.new(0.01, 5.45, -4.01) },   -- (2026-12-08: the bolt tip at the front; it was the left bow-arm tip, so the bow aimed sideways)
		{ Name = "tower_ballista_l2", Height = 7.75, Mark = Vector3.new(-2.88, 0.59, 0.35), Muzzle = Vector3.new(-0.01, 6.21, -3.94) },
		{ Name = "tower_ballista_l3", Height = 6.55, Mark = Vector3.new(-4.37, -0.20, 0.53), Muzzle = Vector3.new(1.20, 5.67, -2.56), Muzzles = { Vector3.new(1.20, 5.67, -2.56), Vector3.new(-1.17, 5.67, -2.56) } },   -- (2026-12-01: the Tripo model, art/tripo/ballista_l3/game_build.py prints these; its Mark is the old look's, to measure again with art/blender/mastery_clip.py)
	},
	-- (2026-12-16, Lemp "yes do all") the Hex Lantern's Tripo looks (art/tripo/tower_lantern_l*/game/final.fbx, Body only,
	-- heights from their briefs in art/tripo/items.py). Light: the lantern glass, where its PointLight shines (level 1's
	-- lantern hangs off the arm, measured from the model's geometry; levels 2 and 3 carry it on top of the post)
	HexLantern = {
		{ Name = "tower_lantern_l1", Height = 6.00, Foot = Vector3.new(-0.85, 2.50, 0.00), Mark = Vector3.new(-3.77, -0.20, 0.45), Muzzle = Vector3.new(1.50, 2.60, 0.00), Light = Vector3.new(1.50, 2.60, 0.00) },
		{ Name = "tower_lantern_l2", Height = 8.00, Mark = Vector3.new(-4.37, -0.20, 0.52), Muzzle = Vector3.new(0.00, 5.80, 0.00), Light = Vector3.new(0.00, 5.80, 0.00) },
		{ Name = "tower_lantern_l3", Height = 10.00, Mark = Vector3.new(-4.37, -0.20, 0.52), Muzzle = Vector3.new(0.00, 7.40, 0.00), Light = Vector3.new(0.00, 7.40, 0.00) },
	},
	-- (2026-12-18, Lemp "add a lot of towers to our game") the loadout batch's Tripo looks (art/tripo/tower_<kind>_l*/
	-- game/final.fbx, Body only: nothing turns). Heights from their briefs in art/tripo/items.py; the catapults are wide,
	-- so theirs are lower: no look is wider than 8.4 studs (the Ranger and Frost looks are 7.8 to 8.0). Mark: the look's
	-- reach toward the banner plus 1.1 studs, never under 3.7 (art/tripo/mark_reach.py). Muzzle: where the shot leaves,
	-- measured on the look (the boulder in its cup, a bulb's mouth, the scoop of brambles); a well and a drum never shoot
	-- (2026-12-19, the Astra picture check on a phone: the nine loadout defenders read as "tiny" next to the older
	-- ones, 5.5 to 8 studs tall against 7 to 14. Each is now up to 30% bigger, less where a look would get too wide
	-- (8.4 studs; the catapult's arm may reach 9.2): well 1.23, drum 1.19, catapult 1.10, sower 1.12, the others 1.30.
	-- Mark, Muzzle and Light moved with them.)
	ManaWell = {
		{ Name = "tower_well_l1", Height = 6.76, Mark = Vector3.new(-4.68, -0.20, 0.56), Muzzle = Vector3.new(0.00, 6.09, 0.00) },
		{ Name = "tower_well_l2", Height = 8.00, Mark = Vector3.new(-4.93, -0.20, 0.59), Muzzle = Vector3.new(0.00, 7.20, 0.00) },
		{ Name = "tower_well_l3", Height = 9.84, Mark = Vector3.new(-5.25, -0.20, 0.62), Muzzle = Vector3.new(0.00, 8.86, 0.00) },
	},
	WarDrum = {
		{ Name = "tower_drum_l1", Height = 5.95, Mark = Vector3.new(-4.16, -0.20, 0.50), Muzzle = Vector3.new(0.00, 5.35, 0.00) },
		{ Name = "tower_drum_l2", Height = 7.14, Mark = Vector3.new(-4.29, -0.20, 0.51), Muzzle = Vector3.new(0.00, 6.43, 0.00) },
		{ Name = "tower_drum_l3", Height = 8.92, Mark = Vector3.new(-5.25, -0.20, 0.63), Muzzle = Vector3.new(0.00, 8.03, 0.00) },
	},
	BoulderCatapult = {
		{ Name = "tower_catapult_l1", Height = 7.26, Mark = Vector3.new(-3.93, -0.20, 0.47), Muzzle = Vector3.new(0.02, 6.82, -2.13) },
		{ Name = "tower_catapult_l2", Height = 8.14, Mark = Vector3.new(-5.19, -0.20, 0.61), Muzzle = Vector3.new(0.31, 7.70, -2.48) },
		{ Name = "tower_catapult_l3", Height = 8.58, Mark = Vector3.new(-5.64, -0.20, 0.67), Muzzle = Vector3.new(-3.62, 8.14, 0.04) },   -- (the trebuchet's sling cup, out to the side)
	},
	VenomBloom = {
		{ Name = "tower_bloom_l1", Height = 6.50, Foot = Vector3.new(0.00, 3.55, 0.00), Mark = Vector3.new(-4.44, -0.20, 0.53), Muzzle = Vector3.new(0.00, 5.10, -1.80), Yaw = 180 },   -- (2026-12-25: this model's flower looks backwards, levels 2 and 3 look to the front)
		{ Name = "tower_bloom_l2", Height = 8.45, Mark = Vector3.new(-4.44, -0.20, 0.53), Muzzle = Vector3.new(0.48, 7.67, -1.04) },
		{ Name = "tower_bloom_l3", Height = 11.05, Mark = Vector3.new(-4.44, -0.20, 0.53), Muzzle = Vector3.new(0.78, 10.27, 0.13) },   -- (the open middle bulb)
	},
	ThornSower = {
		{ Name = "tower_sower_l1", Height = 6.16, Mark = Vector3.new(-3.98, -0.20, 0.48), Muzzle = Vector3.new(0.05, 5.60, 1.00) },
		{ Name = "tower_sower_l2", Height = 7.28, Mark = Vector3.new(-4.71, -0.20, 0.56), Muzzle = Vector3.new(0.08, 6.60, 1.50) },
		{ Name = "tower_sower_l3", Height = 8.96, Mark = Vector3.new(-4.83, -0.20, 0.57), Muzzle = Vector3.new(-0.35, 8.30, 2.00) },
	},
	-- (2026-12-18) the Sun Prism's Tripo looks (the second batch; heights from their briefs, 4.5 to 6.1 studs wide).
	-- Muzzle: the crystal on top, where the beam leaves. Light: the crystal's own small warm glow (the judge read the
	-- baked crystal as dull amber)
	SunPrism = {
		{ Name = "tower_prism_l1", Height = 7.80, Mark = Vector3.new(-4.44, -0.20, 0.53), Muzzle = Vector3.new(0.00, 7.02, 0.00), Light = Vector3.new(0.00, 7.02, 0.00), Glow = 0.45 },
		{ Name = "tower_prism_l2", Height = 9.10, Mark = Vector3.new(-4.44, -0.20, 0.53), Muzzle = Vector3.new(0.00, 8.19, 0.00), Light = Vector3.new(0.00, 8.19, 0.00), Glow = 0.45 },
		{ Name = "tower_prism_l3", Height = 11.05, Mark = Vector3.new(-4.94, -0.20, 0.59), Muzzle = Vector3.new(0.00, 9.95, 0.00), Light = Vector3.new(0.00, 9.95, 0.00), Glow = 0.45 },
	},
	-- (2026-12-19) the Gale Totem's and the Hornet Hive's Tripo looks (heights from their briefs, 3.5 to 4.8 studs
	-- wide). The totem's gust starts at its foot, so its Muzzle is only where labels sit. The hive's Muzzle is a
	-- hive's entrance hole, where the stings leave (level 1 and 2: the big hanging hive; level 3: the front hive).
	GaleTotem = {
		{ Name = "tower_gale_l1", Height = 7.15, Foot = Vector3.new(0.00, 3.45, 0.00), Mark = Vector3.new(-4.44, -0.20, 0.53), Muzzle = Vector3.new(0.00, 6.44, 0.00) },
		{ Name = "tower_gale_l2", Height = 8.45, Foot = Vector3.new(-0.15, 3.80, 0.00), Mark = Vector3.new(-4.44, -0.20, 0.53), Muzzle = Vector3.new(0.00, 7.60, 0.00) },
		{ Name = "tower_gale_l3", Height = 10.40, Mark = Vector3.new(-4.44, -0.20, 0.53), Muzzle = Vector3.new(0.00, 9.36, 0.00) },
	},
	HornetHive = {
		{ Name = "tower_hive_l1", Height = 7.15, Foot = Vector3.new(0.98, 2.95, 0.12), Mark = Vector3.new(-4.44, -0.20, 0.53), Muzzle = Vector3.new(-1.00, 3.30, -1.70) },
		{ Name = "tower_hive_l2", Height = 8.45, Foot = Vector3.new(2.02, 3.20, 0.00), Mark = Vector3.new(-4.44, -0.20, 0.53), Muzzle = Vector3.new(-0.50, 3.90, -1.35) },
		{ Name = "tower_hive_l3", Height = 9.40, Foot = Vector3.new(1.99, 3.75, 0.09), Mark = Vector3.new(-5.20, -0.20, 0.62), Muzzle = Vector3.new(-0.30, 4.40, -1.90) },
	},
	-- the Guard Post's Tripo looks (3.6 to 5.6 studs wide); its guards are their own model (guardFigure)
	GuardPost = {
		{ Name = "tower_guard_l1", Height = 7.15, Foot = Vector3.new(0.07, 3.20, 0.00), Mark = Vector3.new(-4.44, -0.20, 0.53), Muzzle = Vector3.new(0.00, 6.44, 0.00) },
		{ Name = "tower_guard_l2", Height = 8.45, Mark = Vector3.new(-4.44, -0.20, 0.53), Muzzle = Vector3.new(0.00, 7.60, 0.00) },
		{ Name = "tower_guard_l3", Height = 10.40, Mark = Vector3.new(-4.65, -0.20, 0.56), Muzzle = Vector3.new(0.00, 9.36, 0.00) },
	},
	-- the Oak Barricade (art/blender/tower_barricade_detail.py prints each HEIGHT): built along X, so it spans the path;
	-- Yaw turns a look if its spikes ever face the wrong way in the game (degrees); SkinYaw turns only its skins and units
	-- (2026-12-25: those were built with the spikes on the player's side)
	Barricade = {
		{ Name = "tower_barricade_l1", Height = 4.65, Muzzle = Vector3.new(0, 3, 0) },
		{ Name = "tower_barricade_l2", Height = 6.23, Muzzle = Vector3.new(0, 4, 0), SkinYaw = 180 },
		{ Name = "tower_barricade_thorn", Height = 6.11, Muzzle = Vector3.new(0, 4, 0), SkinYaw = 180 },
	},
}
TowerService.LevelLooks = LEVEL_LOOKS
-- level 3 looks of a branching defender, by branch
local BRANCH_LOOKS = {
	Barricade = {
		Thornwall = { Name = "tower_barricade_thorn", Height = 6.11, Muzzle = Vector3.new(0, 4, 0), SkinYaw = 180 },
		-- (2026-12-24: the root wall built again is lower; the looks made earlier keep their height)
		Rootwall = { Name = "tower_barricade_root", Height = 7.65, Muzzle = Vector3.new(0, 4, 0), Heights = {
			tower_barricade_root_frostfall = 9.50, tower_barricade_root_ancientrootwall = 9.50, tower_barricade_root_ironoakwall = 9.50 } },
	},
}
TowerService.BranchLooks = BRANCH_LOOKS

local setMasteryMark -- (below, after the look helpers)

local function levelEntry(towerType, level, branch)
	local byBranch = branch and BRANCH_LOOKS[towerType]
	if byBranch and byBranch[branch] then
		return byBranch[branch]
	end
	local set = LEVEL_LOOKS[towerType]
	return set and set[math.clamp(level or 1, 1, #set)]
end

local function lookFor(towerType, level, branch)
	local entry = levelEntry(towerType, level or 1, branch)
	if entry and ArtService.Model(entry.Name) then
		return entry.Name, entry.Height, entry.Muzzle
	end
	return MODEL_NAME[towerType], MODEL_HEIGHT[towerType], MODEL_MUZZLE[towerType]
end

-- the archers of a look (the Ranger): their own painted model, standing on the look's floor, each with its own
-- breathing phase; the client (ArcherLife) turns them, draws and releases
local function placeArchers(look, entry, at, scale)
	local template = ArtService.Model("ranger_archer")
	if not template or not entry or not entry.Archers then
		return
	end
	for i, a in entry.Archers do
		local archer = template:Clone()
		archer.Name = "Archer"
		local _, size = archer:GetBoundingBox()
		archer:ScaleTo(archer:GetScale() * a[3] * scale / size.Y)
		local box, newSize = archer:GetBoundingBox()
		local feet = CFrame.new(box.Position - Vector3.new(0, newSize.Y / 2, 0))
		local spot = CFrame.new(at.Position + a[1] * scale) * CFrame.Angles(0, math.rad(a[2]), 0)
		archer:PivotTo(spot * feet:Inverse() * archer:GetPivot())
		for _, part in archer:GetChildren() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
			end
		end
		archer:SetAttribute("Phase", i * 1.7)
		archer:SetAttribute("Yaw", a[2])
		archer.Parent = look
	end
end

-- tower mastery (Config.TowerMastery): the tier a tower shows is on its "Mastery" attribute (0 = none). A tier may
-- have its own whole look per level, "<level look>_<suffix>", the same size and muzzles as the level look (a repaint)
local MASTERY = Config.TowerMastery

local function masteryLookName(towerType, level, tier)
	for i = math.min(tier or 0, #MASTERY.Tiers), 1, -1 do
		local name = Mastery.LookName(towerType, level, i)
		if name and ArtService.Model(name) then
			return name
		end
	end
	return nil
end

local PLINTH = 4.2         -- (studs across, inside every look's own round foot but those with a Foot entry)
local function useModel(model, towerType, at, drop, level, noArchers, branch)
	local name, height = lookFor(towerType, level, branch)
	local skinTheme -- the themed skin worn, when its model is in (its lookout has its own archer spots)
	if name == (levelEntry(towerType, level, branch) or {}).Name then
		local plain = name
		name = masteryLookName(towerType, level, model:GetAttribute("Mastery")) or name
		-- a themed tower skin (Store.SkinThemes) wears its own model of this level, "<look>_<theme>", once loaded;
		-- the player's chosen look wins over a mastery repaint
		local theme = model:GetAttribute("SkinTheme")
		if theme and ArtService.Model(plain .. "_" .. theme) then
			name = plain .. "_" .. theme
			skinTheme = theme
		end
		-- a Legendary or Mythic unit wears its own look of this level once its model is in (Lemp 2026-12-10, card:
		-- "Big looks for top units"; shared/Units LookName: same height, footing and muzzles as the level look)
		local unitLook = Units.LookName(model:GetAttribute("Unit"), plain)
		if unitLook and ArtService.Model(unitLook) then
			name = unitLook
			-- (its own lookout: LEVEL_LOOKS Themes[<unit id lower case>] holds its archer spots, measured on the model
			-- with art/tripo/archer_floor.py; without one the level look's spots)
			skinTheme = string.lower(model:GetAttribute("Unit"))
		end
	end
	local own = levelEntry(towerType, level, branch)
	height = own and own.Heights and own.Heights[name] or height
	local template = name and ArtService.Model(name)
	if not template or not height then
		return false
	end
	local look = template:Clone()
	look.Name = "Look"
	look:SetAttribute("LookName", name)   -- (which model it is: the device pass checks each unit wears its own)
	local _, size = look:GetBoundingBox()
	look:ScaleTo(look:GetScale() * height / size.Y)
	-- a path defender turns to span the path (`at` carries its turn; the others stand as built)
	local entry = levelEntry(towerType, level, branch)
	local yaw = entry and ((entry.Yaw or 0) + (name ~= entry.Name and entry.SkinYaw or 0)) or 0
	local turn = at.Rotation * CFrame.Angles(0, math.rad(yaw), 0)
	if Config.Towers[towerType].OnPath or yaw ~= 0 then
		local pivot = look:GetPivot()
		look:PivotTo(CFrame.new(pivot.Position) * turn * pivot.Rotation)
	end
	-- stand it on the spot: move the bottom centre of its box to `at`
	local box, newSize = look:GetBoundingBox()
	local bottom = box.Position - Vector3.new(0, newSize.Y / 2, 0)
	look:PivotTo(look:GetPivot() + (at.Position - bottom))
	for _, part in look:GetChildren() do
		part.Anchored = true
		part.CanCollide = true
	end
	look.Parent = model
	if not noArchers then
		local stand = levelEntry(towerType, level)
		local themed = skinTheme and stand and stand.Themes and stand.Themes[skinTheme]
		placeArchers(look, themed or stand, at, 1) -- (the looks are built at their game height: anchors are studs)
	end
	-- a lantern look's own glow (the Hex Lantern): small, the reveal itself is the gameplay (EnemyService.Revealers)
	if entry and entry.Light then
		local holder = look:FindFirstChildWhichIsA("BasePart")
		if holder then
			local glow = Instance.new("Attachment")
			glow.Name = "LanternGlow"
			glow.Parent = holder
			glow.WorldPosition = at.Position + entry.Light
			local light = Instance.new("PointLight")
			light.Color = Config.Towers[towerType].Color
			light.Range = entry.Glow and 9 or 12
			light.Brightness = entry.Glow or 1.2 -- (the Sun Prism's paint is bright already: at 1.2 it burned out to a yellow blob)
			light.Parent = glow
		end
	end
	-- the stone plinth keeps upgrades, labels and effects working; on a gentle slope it reaches down to the
	-- lowest ground under the footprint (drop studs below the stand), so no edge ever floats
	drop = drop or 0
	local foot = entry and entry.Foot or Vector3.new(0, PLINTH, 0)
	if model:FindFirstChild("Base") then
		-- an upgrade swaps only the look; the plinth stays, under the new look's foot
		local plinth = model:FindFirstChild("Plinth")
		if plinth then
			plinth.Size = Vector3.new(plinth.Size.X, foot.Y, foot.Y)
			plinth.CFrame = CFrame.new(at.X + foot.X, plinth.Position.Y, at.Z + foot.Z) * plinth.CFrame.Rotation
		end
		return true
	end
	if Config.Towers[towerType].OnPath then
		-- on the path it stands on the road itself: an invisible base keeps labels and selection working
		-- (it reaches down to the lowest road under it like a plinth, so test/ground measures the look's real float,
		-- at most 0.35 studs: steeper spots are refused above)
		newPart(model, { Name = "Base", Size = Vector3.new(Config.PathWidth, 0.3 + drop, 2), CFrame = at * CFrame.new(0, (0.3 - drop) / 2, 0),
			Transparency = 1, CanCollide = false })
		return true
	end
	-- (2026-12-08) the Base stays a 5 x 5 block for the pivot, labels and selection, but invisible: the stone you see
	-- is a round plinth 4.2 studs across, inside every look's own round foot (the smallest, the Frostfall Storm
	-- Obelisk 1, is about 4.9 across). The old visible square stuck out as a dark slab past the corners of the small
	-- round feet of Ballista 1, Flame Cannon 1 and Storm Obelisk 1. (A Cylinder's length runs along X.)
	newPart(model, { Name = "Base", Size = Vector3.new(5, 0.55 + drop, 5), CFrame = at * CFrame.new(0, (0.55 - drop) / 2, 0),
		Transparency = 1, CanCollide = false })
	newPart(model, { Name = "Plinth", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.55 + drop, foot.Y, foot.Y),
		CFrame = at * CFrame.new(foot.X, (0.55 - drop) / 2, foot.Z) * CFrame.Angles(0, 0, math.pi / 2), Material = Enum.Material.Slate,
		Color = Color3.fromRGB(81, 74, 66), CanCollide = false, CanQuery = false })
	return true
end

-- a stand-in in the tower's own colours and rough shape (2026-11-24, research brief: "towers must be visible while
-- art loads"): a body, a top and a weapon block, the look's own footprint and height. It is there from the first
-- frame; each client hides it as soon as that look's meshes and textures are in (TowerStandIn.client.luau)
local STAND_IN = {
	Ranger = { body = Color3.fromRGB(205, 185, 150), top = Color3.fromRGB(150, 70, 50), weapon = Color3.fromRGB(70, 140, 60), taper = 0.85 },
	FlameCannon = { body = Color3.fromRGB(120, 72, 40), top = Color3.fromRGB(200, 150, 60), weapon = Color3.fromRGB(150, 85, 45), taper = 0.75 },
	FrostCrystal = { body = Color3.fromRGB(215, 200, 180), top = Color3.fromRGB(240, 245, 250), weapon = Color3.fromRGB(130, 200, 245), taper = 0.7 },
	StormObelisk = { body = Color3.fromRGB(200, 185, 165), top = Color3.fromRGB(110, 95, 115), weapon = Color3.fromRGB(170, 120, 240), taper = 0.5 },
	Ballista = { body = Color3.fromRGB(205, 190, 160), top = Color3.fromRGB(120, 70, 40), weapon = Color3.fromRGB(150, 90, 50), taper = 0.9 },
	HexLantern = { body = Color3.fromRGB(150, 95, 60), top = Color3.fromRGB(215, 160, 70), weapon = Color3.fromRGB(110, 220, 190), taper = 0.6 },
	ManaWell = { body = Color3.fromRGB(200, 180, 150), top = Color3.fromRGB(120, 75, 45), weapon = Color3.fromRGB(170, 150, 255), taper = 0.85 },
	WarDrum = { body = Color3.fromRGB(125, 75, 45), top = Color3.fromRGB(240, 225, 195), weapon = Color3.fromRGB(200, 60, 50), taper = 0.9 },
	BoulderCatapult = { body = Color3.fromRGB(205, 185, 150), top = Color3.fromRGB(130, 80, 45), weapon = Color3.fromRGB(130, 125, 120), taper = 0.8 },
	VenomBloom = { body = Color3.fromRGB(125, 80, 50), top = Color3.fromRGB(110, 150, 60), weapon = Color3.fromRGB(170, 80, 200), taper = 0.6 },
	ThornSower = { body = Color3.fromRGB(205, 185, 150), top = Color3.fromRGB(135, 80, 45), weapon = Color3.fromRGB(110, 140, 60), taper = 0.75 },
	SunPrism = { body = Color3.fromRGB(215, 190, 160), top = Color3.fromRGB(215, 165, 60), weapon = Color3.fromRGB(255, 215, 90), taper = 0.6 },
	GaleTotem = { body = Color3.fromRGB(150, 80, 50), top = Color3.fromRGB(215, 165, 60), weapon = Color3.fromRGB(90, 190, 180), taper = 0.6 },
	HornetHive = { body = Color3.fromRGB(125, 75, 45), top = Color3.fromRGB(190, 70, 50), weapon = Color3.fromRGB(240, 170, 60), taper = 0.8 },
	GuardPost = { body = Color3.fromRGB(205, 185, 150), top = Color3.fromRGB(125, 75, 45), weapon = Color3.fromRGB(190, 50, 45), taper = 0.85 },
}

local function setStandIn(model, towerType, at, height)
	local old = model:FindFirstChild("StandIn")
	if old then
		old:Destroy()
	end
	local c = STAND_IN[towerType]
	if not c or not height then
		return
	end
	local holder = Instance.new("Model")
	holder.Name = "StandIn"
	local function part(name, size, cf, color, shape)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		if shape then
			p.Shape = shape
		end
		p.Parent = holder
	end
	local w = 4.6
	local bodyH = height * 0.6
	part("Body", Vector3.new(bodyH, w, w), at * CFrame.new(0, bodyH / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), c.body, Enum.PartType.Cylinder)
	part("Top", Vector3.new(height * 0.22, w * c.taper, w * c.taper), at * CFrame.new(0, bodyH + height * 0.11, 0) * CFrame.Angles(0, 0, math.rad(90)), c.top, Enum.PartType.Cylinder)
	part("Weapon", Vector3.new(w * 0.45, height * 0.18, w * 0.75), at * CFrame.new(0, height * 0.91, 0), c.weapon)
	holder.Parent = model
end

local function setLevelLabel(model, level)
	local gui = model:FindFirstChild("LevelLabel")
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Name = "LevelLabel"
		gui.Size = UDim2.fromOffset(112, 20)
		local _, lookHeight = lookFor(model:GetAttribute("TowerType"), level, model:GetAttribute("Branch"))
		-- clear of the top (the level 3 gem sat under the text): 2.4 studs above the look's own height
		gui.StudsOffsetWorldSpace = Vector3.new(0, (lookHeight or MODEL_HEIGHT[model:GetAttribute("TowerType")] or 9) + 2.4, 0)
		gui.MaxDistance = 26 -- only up close: from the run camera the names piled up under the wave bar
		gui.Adornee = model.PrimaryPart
		gui.Parent = model
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextColor3 = Color3.fromRGB(255, 220, 90)
		label.TextStrokeTransparency = 0.4
		label.TextScaled = true
		label.Parent = gui
	end
	local branch = Config.TowerBranch(model:GetAttribute("TowerType"), model:GetAttribute("Branch"))
	gui:FindFirstChild("Text").Text = (branch and branch.Name or model.Name) .. "  Lv " .. level
end

-- how wide each defender stands (radius of the ground it needs)
local FOOT = Ground.Foot
TowerService.Foot = FOOT

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

-- the highest mastery tier this player earned with this tower type that the game can show (shared/Mastery)
function TowerService.MasteryTier(player, towerType)
	local profile = typeof(player) == "Instance" and DataService.Get(player)
	local kills = profile and profile.TowerKills and profile.TowerKills[towerType] or 0
	return (Mastery.Tier(towerType, kills))
end

-- the tier's painted mark on the plinth's corner (a banner: torn for Veteran, gold-trimmed for Champion), unless the
-- tower wears that tier's whole look already
setMasteryMark = function(model, t)
	local old = model:FindFirstChild("MasteryMark")
	if old then
		old:Destroy()
	end
	local tier = model:GetAttribute("Mastery") or 0
	local info = MASTERY.Tiers[tier]
	-- (a wall across the path has no banner spot yet: shared/Mastery hides its tiers too)
	if t.wall or (info and masteryLookName(t.type, t.level, tier)) then
		return
	end
	-- no mastery banner: a Rare or Epic unit's painted rarity banner stands on the same spot (Lemp 2026-12-10, card;
	-- shared/Units Banner). A mastery banner, earned by play, wins the spot
	local unitBanner = not info and Units.BannerModel(model:GetAttribute("Unit"))
	local template = (info and ArtService.Model(info.Model)) or (unitBanner and ArtService.Model(unitBanner))
	if not template then
		return
	end
	local mark = template:Clone()
	mark.Name = "MasteryMark"
	local _, size = mark:GetBoundingBox()
	mark:ScaleTo(mark:GetScale() * MASTERY.MarkHeight / size.Y)
	local box, newSize = mark:GetBoundingBox()
	local feet = CFrame.new(box.Position - Vector3.new(0, newSize.Y / 2, 0))
	-- where it stands: each level look has its own spot, measured clear of that look (art/blender/mastery_clip.py:
	-- the corner of the 5 x 5 plinth is inside every look's footing). A spot at or below 0 is on the ground beside
	-- the footing (its height then comes from the ground there, the spike sunk in); above 0, on the look's footing
	local entry = levelEntry(t.type, t.level, t.branch)
	local mark0 = entry and entry.Mark or MASTERY.MarkSpot
	local at = t.position + Vector3.new(mark0.X, 0, mark0.Z)
	local y = mark0.Y > 0 and t.position.Y + mark0.Y or Ground.At(at.X, at.Z) + mark0.Y
	local spot = CFrame.new(at.X, y, at.Z) * CFrame.Angles(0, math.rad(MASTERY.MarkYaw), 0)
	mark:PivotTo(spot * feet:Inverse() * mark:GetPivot())
	for _, part in mark:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	mark.Parent = model
end

-- a tier was just earned: every tower of that type the player has standing takes it on, with the upgrade's small
-- settle (a dust ring, no ceremony); the look swaps only when the tier has a whole look for that level
local function applyMastery(model, t, tier)
	if (model:GetAttribute("Mastery") or 0) == tier then
		return
	end
	local oldLook = masteryLookName(t.type, t.level, model:GetAttribute("Mastery"))
	model:SetAttribute("Mastery", tier)
	local newLook = masteryLookName(t.type, t.level, tier)
	if (oldLook or newLook) and oldLook ~= newLook and model:FindFirstChild("Look") then
		model.Look:Destroy()
		local at = CFrame.new(t.position)
		useModel(model, t.type, at, 0, t.level, false, t.branch)
		setStandIn(model, t.type, at, select(2, lookFor(t.type, t.level, t.branch)))
		local look = model:FindFirstChild("Look")
		t.kicker = look and look:FindFirstChild("Skin_barrel") or t.kicker
		if typeof(t.owner) == "Instance" then
			StoreService.ApplyModelSkin(model, StoreService.SkinFor(t.owner, t.type))
		end
	end
	setMasteryMark(model, t)
	Effects.Ring(t.position + Vector3.new(0, 0.25, 0), 5, MASTERY.Tiers[tier].Color, 0.35)
end

-- kills landed by a player's towers of one type: counted, and a tier crossed unlocks on every tower of that type
-- they have standing
local function countKills(owner, towerType, amount)
	if typeof(owner) ~= "Instance" or not owner.Parent then
		return
	end
	local before, after = DataService.AddTowerKills(owner, towerType, amount)
	if not before then
		return
	end
	for i, info in MASTERY.Tiers do
		if before < info.Kills and after >= info.Kills and Mastery.Shown(towerType, i) then
			local name = Config.Towers[towerType].DisplayName
			Remotes.Notify:FireClient(owner, info.Name .. " " .. name .. " unlocked! " .. info.Kills .. " kills", info.Color)
			for model, other in towers do
				if other.owner == owner and other.type == towerType then
					applyMastery(model, other, (Mastery.Tier(towerType, after)))
				end
			end
			Telemetry.First(owner, "Mastery" .. info.Id)
		end
	end
end

local function onTowerKill(_enemy, t)
	countKills(t.owner, t.type, 1)
end

-- the dev panel: adds kills at once; crossing a tier unlocks it as real kills would
function TowerService.AddKills(player, towerType, amount)
	countKills(player, towerType, amount)
end

-- where the path defenders stand, as studs along each road they stand on (Config.CanPlaceOnPath)
local function pathDistances()
	local list = {}
	for _, t in towers do
		if t.wall then
			table.insert(list, t.wall.At or t.wall.Distance)
		end
	end
	return list
end

-- can a path defender (the Oak Barricade) stand here? returns ok, reason, spot (the snapped PathSpot)
function TowerService.CanPlaceOnPath(position)
	local ok, reason, spot = Config.CanPlaceOnPath(position, pathDistances())
	if not ok then
		return false, reason, spot
	end
	-- a defender beside the path whose footprint reaches over the road (near a bend)
	for _, t in towers do
		if not t.wall and (flat(t.position) - spot.Point).Magnitude < Config.PathWidth / 2 + (FOOT[t.type] or 2.5) then
			return false, "Too close to another defender", spot
		end
	end
	return true, nil, spot
end

-- can a defender stand here? returns ok, reason
function TowerService.CanPlace(position)
	local half = Config.MapSize / 2
	if math.abs(position.X) > half.X - 4 or math.abs(position.Z) > half.Y - 4 then
		return false, "Too close to the edge"
	end
	-- the map's real outline (MapOutline): the valley side, crater wall or cave wall beyond it is scenery
	local map = Config.Maps[Config.CurrentMap]
	if map and MapOutline.OutsideOf(map.Theme, position.X, position.Z) > -MapOutline.BuildStop then
		return false, "Too close to the edge"
	end
	if Config.DistanceToPath(position) < Config.PathWidth / 2 + 3 then
		return false, "Can't build on the path"
	end
	if (Vector3.new(position.X, 0, position.Z) - Config.Path[#Config.Path]).Magnitude < 14 then
		return false, "Too close to the portal"
	end
	for _, t in towers do
		if not t.wall and (flat(t.position) - flat(position)).Magnitude < Config.TowerSpacing then
			return false, "Too close to another defender"
		end
	end
	-- rocks, bushes, the ruin: whatever stands on the field says how much room it takes (BlockRadius)
	local decor = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Decor")
	if decor then
		for _, d in decor:GetChildren() do
			local r = d:GetAttribute("BlockRadius")
			if r and (flat(d:GetPivot().Position) - flat(position)).Magnitude < r + 2.5 then
				return false, d:GetAttribute("BlockWhy") or "Something is in the way"
			end
		end
	end
	return true
end

-- nobody stays inside a defender (Lemp 2026-12-01: "when you place a tower on yourself you get locked").
-- Building on your own feet stays allowed (a phone tap or the controller ghost often lands there, and a refused
-- tap feels broken); whoever stands in its solid parts slides out to the nearest free ground instead.
-- The player's own screen glides them (TowerNudge.client.luau, about 0.3 s); the server snaps them if it didn't.
local BODY = Vector3.new(2.6, 4.4, 2.6) -- a hero's box, lifted 0.5 studs off the ground (plinths and road don't count)
local solidParams = OverlapParams.new()
solidParams.FilterType = Enum.RaycastFilterType.Include
solidParams.RespectCanCollide = true
local probe = nil

-- does a solid part of `within` (one defender, else every defender and every rock) fill a hero standing here?
local function solidAt(feet, within)
	local list = { within }
	if not within then
		list = { workspace.Towers }
		local decor = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Decor")
		if decor then
			table.insert(list, decor)
		end
	end
	solidParams.FilterDescendantsInstances = list
	-- (a probe the hero's size, so the real collision shapes count, not their boxes: a barricade across a bend
	-- has a wide box but a thin wall)
	if not probe or not probe.Parent then
		probe = Instance.new("Part")
		probe.Name = "HeroProbe"
		probe.Size = BODY
		probe.Anchored, probe.CanCollide, probe.CanTouch, probe.CanQuery = true, false, false, false
		probe.Transparency, probe.CastShadow, probe.Archivable = 1, false, false
		probe.Parent = workspace
	end
	probe.CFrame = CFrame.new(feet + Vector3.new(0, 0.5 + BODY.Y / 2, 0))
	for _, part in workspace:GetPartsInPart(probe, solidParams) do
		if part.CanCollide then
			return true
		end
	end
	return false
end

-- the hero's feet: (rootPosition, studs from the root down to the ground) or nil
local function heroFeet(character)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local lift = humanoid.RigType == Enum.HumanoidRigType.R15 and humanoid.HipHeight + root.Size.Y / 2 or 3
	return root.Position - Vector3.new(0, lift, 0), lift, root
end

-- (tests) is this character standing inside that defender?
function TowerService.Inside(model, character)
	local feet = heroFeet(character)
	return feet ~= nil and solidAt(feet, model)
end

-- the nearest free ground, tried outward from `away` first: no defender, no rock, no water, inside the map
local TURNS = { 0, math.pi / 4, -math.pi / 4, math.pi / 2, -math.pi / 2, 3 * math.pi / 4, -3 * math.pi / 4, math.pi }
local function freeSpot(feet, away)
	local half = Config.MapSize / 2
	local map = Config.Maps[Config.CurrentMap]
	for d = 1, 16, 0.75 do
		for _, turn in TURNS do
			local dir = CFrame.Angles(0, turn, 0):VectorToWorldSpace(away)
			local x, z = feet.X + dir.X * d, feet.Z + dir.Z * d
			local y, material = Ground.At(x, z)
			local inside = math.abs(x) < half.X - 2 and math.abs(z) < half.Y - 2
				and not (map and MapOutline.OutsideOf(map.Theme, x, z) > -1)
			if inside and material ~= Enum.Material.Water and math.abs(y - feet.Y) < 4
				and not solidAt(Vector3.new(x, y, z)) then
				return Vector3.new(x, y, z)
			end
		end
	end
	return nil
end

local function freePlayers(model)
	local t = towers[model]
	if not t or not model.Parent then
		return
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local feet, lift, root = heroFeet(character)
		if feet and solidAt(feet, model) then
			-- out the way they are from its middle; a barricade sends them to the side of the road they stood on
			local off = Vector3.new(feet.X - t.position.X, 0, feet.Z - t.position.Z)
			if off.Magnitude < 0.2 then
				off = -Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z) -- (dead centre: step back)
			end
			if t.wall then
				off = t.wall.Dir * (off:Dot(t.wall.Dir) < 0 and -1 or 1)
			end
			local spot = off.Magnitude > 0.01 and freeSpot(feet, off.Unit)
			if spot then
				local goal = CFrame.new(spot + Vector3.new(0, lift + 0.1, 0)) * root.CFrame.Rotation
				if typeof(player) == "Instance" then
					Remotes.FreeFromTower:FireClient(player, goal)
				end
				task.delay(0.6, function()
					local now = heroFeet(character)
					if now and model.Parent and solidAt(now, model) then
						character:PivotTo(goal)
					end
				end)
			end
		end
	end
end
TowerService.FreePlayers = freePlayers

function TowerService.Place(player, towerType, position)
	local info = Config.Towers[towerType]
	if not info or typeof(position) ~= "Vector3" then
		return false, "Unknown defender"
	end
	local gameState = State.Get("State")
	if gameState == "Won" or gameState == "Lost" then
		return false, "The game is over"
	end
	if State.Get("Mode") == "RangersOnly" and towerType ~= "Ranger" then
		return false, "Challenge: Rangers only!"
	end
	if not Config.TowerOnMap(towerType, State.Get("Map")) then
		return false, "The " .. info.DisplayName .. " isn't needed on this map"
	end
	local limit = Config.TowerLimit[towerType]
	if limit then
		local mine = 0
		for _, other in towers do
			if other.type == towerType and other.owner == player then
				mine += 1
			end
		end
		if mine >= limit then
			return false, "Only " .. limit .. " " .. info.DisplayName .. "s each"
		end
	end
	if info.UnlockMap then
		local profile = DataService.Get(player)
		if not Config.TowerUnlocked(towerType, profile and profile.Cleared, profile and profile.Owned.Towers) then
			return false, Config.TowerUnlockText(towerType) .. " to unlock the " .. info.DisplayName
		end
	end
	position = Vector3.new(position.X, 0, position.Z)
	local ok, reason, spot, height, low
	if info.OnPath then
		-- on the path: snapped to its middle line, turned to span it, standing on the road there
		ok, reason, spot = TowerService.CanPlaceOnPath(position)
		if not ok then
			return false, reason
		end
		-- the highest road under its footprint, like every defender (test/ground checks it stands, never floats)
		height, low = Ground.Footprint(spot.Point, FOOT[towerType] or 2.5)
		-- (not on the steep ramps up to a portal rise or a gate: an on-path defender has no plinth, so its low end
		-- floated up to 2 studs there; test/ground, 2026-12-09)
		if height - low > 0.35 then
			return false, "Too steep here"
		end
		position = Vector3.new(spot.Point.X, height, spot.Point.Z)
	else
		ok, reason = TowerService.CanPlace(position)
		if not ok then
			return false, reason
		end
		-- stand on the real ground (highest point under the footprint), never on y = 0
		local why
		height, why = Ground.Pad(position, FOOT[towerType] or 2.5)
		if not height then
			return false, why
		end
		position = Vector3.new(position.X, height, position.Z)
		low = select(2, Ground.Footprint(position, FOOT[towerType] or 2.5))
	end
	-- a Thorn Sower needs road in its reach, or it has nowhere to throw; a Guard Post's guards need road to stand on
	if (info.Levels[1].MaxPiles or info.Levels[1].Guards) and #TowerService.RoadSpots(position, info.Levels[1].Range) == 0 then
		return false, "Too far from the road"
	end
	-- (co-op: your own Build Points and your own mana, State)
	local points = Config.BuildPoints[towerType] or 0
	local room, used, limit = State.BuildRoom(player, points)
	if not room then
		return false, "Your Build Points are full (" .. used .. "/" .. limit .. "). Sell one of yours first"
	end
	if not State.TrySpend(info.Cost, player) then
		return false, "Not enough mana"
	end
	State.AddBuild(player, points)

	local model = Instance.new("Model")
	model.Name = info.DisplayName
	model:SetAttribute("Mastery", TowerService.MasteryTier(player, towerType))
	-- the unit on this player's build card (Summon screen, shared/Units): its name, numbers and trick; nil = plain
	local unitId, stars = UnitService.SquadUnit(player, towerType)
	if unitId then
		model.Name = Units.ById[unitId].Name
		model:SetAttribute("Unit", unitId)
		model:SetAttribute("Stars", stars)
	end
	local at = spot and CFrame.lookAt(position, position + spot.Dir) or CFrame.new(position)
	local muzzle, kicker, turners
	if typeof(player) == "Instance" then
		local skin = StoreService.SkinFor(player, towerType)
		model:SetAttribute("SkinTheme", skin and skin.Theme or nil)
	end
	if useModel(model, towerType, at, height - low + 0.02, 1) then
		muzzle = select(3, lookFor(towerType, 1))
		-- a look's own barrel part (the Flame Cannon's "Skin_barrel") kicks back on every shot
		kicker = model.Look:FindFirstChild("Skin_barrel")
	else
		muzzle, kicker, turners = BUILDERS[towerType](model, at, info.Color)
	end
	model.PrimaryPart = model:FindFirstChild("Base")
	if model:FindFirstChild("Look") then
		setStandIn(model, towerType, at, select(2, lookFor(towerType, 1)))
	end
	if typeof(player) == "Instance" then
		StoreService.ApplyModelSkin(model, StoreService.SkinFor(player, towerType))
	end
	local pickHeight = MODEL_HEIGHT[towerType] or 8
	newPart(model, { Name = "SelectionVolume", Size = info.OnPath and Vector3.new(Config.PathWidth + 1, pickHeight + 1, 3)
		or Vector3.new(6, pickHeight, 6),
		CFrame = at * CFrame.new(0, pickHeight / 2, 0), Transparency = 1,
		CanCollide = false, CanTouch = false, CanQuery = true, CastShadow = false })
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("TowerType", towerType)
	model:SetAttribute("Level", 1)
	local firstStats = Units.Stats(info.Levels[1], unitId, stars)
	model:SetAttribute("Range", firstStats.Aura or firstStats.Range or firstStats.Reveal)
	model:SetAttribute("Spent", info.Cost)
	-- (a full refund until then: Config.RefundWindow; server time, so the screen can show it too)
	model:SetAttribute("FullRefundUntil", workspace:GetServerTimeNow() + Config.RefundWindow)
	model:SetAttribute("Owner", player.UserId)
	-- which goblin it shoots (Config.TargetModes): the builder's last choice for this defender in this session, else
	-- the defender's default
	if not Config.TargetModes.None[towerType] then
		local last = typeof(player) == "Instance" and player:GetAttribute("Target_" .. towerType)
		model:SetAttribute("Target", last or Config.TargetModes.Default[towerType] or "First")
	end
	setLevelLabel(model, 1)
	model.Parent = workspace.Towers

	local turnInfo = nil
	if turners then
		turnInfo = {}
		for _, part in turners do
			-- remember where each turning part sits compared to the tower's middle
			table.insert(turnInfo, { part = part, offset = at:ToObjectSpace(part.CFrame) })
		end
	end
	towers[model] = {
		model = model,
		owner = player,
		type = towerType,
		level = 1,
		spent = info.Cost,
		-- who paid how much (co-op: teammates can chip in on upgrades; a sale pays each back their part)
		paid = { [payerKey(player)] = info.Cost },
		nextShot = 0,
		position = position,
		muzzle = position + muzzle,
		kicker = kicker,
		turners = turnInfo,
		unit = unitId,
		stars = stars,
	}
	if info.OnPath then
		TowerService.AddWall(model, towers[model], spot)
	end
	TowerService.SetLight(model, towers[model])
	refreshAuras()
	freePlayers(model)
	setMasteryMark(model, towers[model])
	Effects.Ring(position + Vector3.new(0, 0.3, 0), 6, Color3.fromRGB(255, 230, 150), 0.4)
	Effects.Burst(position + Vector3.new(0, 1, 0), 4, Color3.fromRGB(200, 180, 140), 0.3, 0.4)
	Sound.Play("Build", position)
	if typeof(player) == "Instance" then
		QuestService.Add(player, "Build", 1)
		SeasonService.Funnel(player, 3)
		Telemetry.First(player, "FirstTower")
	end
	return true
end

-- A player's own build press (the PlaceTower remote): only the defenders in their loadout (Config.Loadout).
-- Rangers Only lends everyone the Ranger. (TowerService.Place itself has no loadout rule: the server's own callers and
-- the test films build whatever they need; ReplicatedStorage's FreeLoadout attribute opens the remote for the films.)
function TowerService.PlaceFromBar(player, towerType, position)
	local info = Config.Towers[towerType]
	if info and not Config.InLoadout(player, towerType) and not (State.Get("Mode") == "RangersOnly" and towerType == "Ranger")
		and not ReplicatedStorage:GetAttribute("FreeLoadout") then
		return false, "The " .. info.DisplayName .. " is not in your loadout"
	end
	return TowerService.Place(player, towerType, position)
end

function TowerService.Upgrade(_player, model, branchId)
	local t = towers[model]
	if not t then
		return false, "That's not a defender"
	end
	if t.wall and t.wall.Broken then
		-- (the info panel's main button rebuilds a broken barricade)
		return TowerService.Rebuild(_player, model)
	end
	local info = Config.Towers[t.type]
	local nextLevel = info.Levels[t.level + 1]
	if not nextLevel then
		return false, "Already at max level"
	end
	-- the last level of a branching defender: the player picks the branch
	local branching = info.Branches and t.level + 1 == #info.Levels
	if branching and not Config.TowerBranch(t.type, branchId) then
		return false, "Pick a branch first"
	end
	-- (co-op: a teammate may chip in on your defender's levels, but which branch it takes is its owner's choice)
	if branching and typeof(_player) == "Instance" and isOtherPlayer(t.owner, _player) then
		return false, "Its owner picks the branch"
	end
	if not State.TrySpend(nextLevel.Cost, _player) then
		return false, "Not enough mana"
	end
	addPaid(t, _player, nextLevel.Cost)
	if typeof(_player) == "Instance" and isOtherPlayer(t.owner, _player) then
		-- a teammate chipped in on your defender: you hear it once
		Remotes.Notify:FireClient(t.owner, _player.DisplayName .. " upgraded your " .. info.DisplayName .. "!",
			Color3.fromRGB(150, 230, 150))
	end
	if branching then
		t.branch = branchId
		model:SetAttribute("Branch", branchId)
	end
	t.level += 1
	t.spent += nextLevel.Cost
	model:SetAttribute("Level", t.level)
	local levelStats = Units.Stats(Config.TowerStats(t.type, t.level, t.branch), t.unit, t.stars)
	model:SetAttribute("Range", levelStats.Aura or levelStats.Range or levelStats.Reveal)
	TowerService.SetLight(model, t)
	refreshAuras()
	model:SetAttribute("Spent", t.spent)
	model:SetAttribute("FullRefundUntil", workspace:GetServerTimeNow() + Config.RefundWindow)
	setLevelLabel(model, t.level)
	-- a branch you can tell from the run camera while both branches still wear the same level 3 model: a flat slate
	-- rim round the foot in the branch's colour (the Oak Barricade has a look per branch)
	if branching and not t.wall and not (BRANCH_LOOKS[t.type] and BRANCH_LOOKS[t.type][branchId]) then
		local radius = (FOOT[t.type] or 2.5) + 0.9
		newPart(model, { Name = "BranchRim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, radius * 2, radius * 2),
			CFrame = CFrame.new(t.position + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Color = Config.TowerBranch(t.type, branchId).Color, Material = Enum.Material.Slate, CanCollide = false,
			CanQuery = false, CastShadow = false })
	end
	local base = model.PrimaryPart
	local name, height, muzzle = lookFor(t.type, t.level, t.branch)
	local oldLook = model:FindFirstChild("Look")
	if t.wall then
		TowerService.UpgradeWall(t)
	end
	if LEVEL_LOOKS[t.type] and oldLook and name and ArtService.Model(name) then
		-- the new level's own look: swap the model and let it settle on a spring (90% -> 100% size in about 0.35 s,
		-- a little overshoot), with a small dust ring; no ceremony
		oldLook:Destroy()
		local at = t.wall and CFrame.lookAt(t.position, t.position + t.wall.Dir) or CFrame.new(t.position)
		useModel(model, t.type, at, 0, t.level, true, t.branch) -- (the archers step up after the settle, so they never stretch)
		setStandIn(model, t.type, at, height)   -- (the new look may still be loading on a phone)
		local look = model:FindFirstChild("Look")
		if muzzle then
			t.muzzle = t.position + muzzle
		end
		-- a level with two visible weapons shoots from both (2026-11-24): their muzzles, in turn
		local entry = levelEntry(t.type, t.level)
		t.muzzles = nil
		if entry and entry.Muzzles then
			t.muzzles = {}
			for _, m in entry.Muzzles do
				table.insert(t.muzzles, t.position + m)
			end
		end
		t.kicker = look and look:FindFirstChild("Skin_barrel") or t.kicker
		local label = model:FindFirstChild("LevelLabel")
		if label then
			label.StudsOffsetWorldSpace = Vector3.new(0, height + 2.4, 0)
		end
		local volume = model:FindFirstChild("SelectionVolume")
		if volume then
			volume.Size = t.wall and Vector3.new(Config.PathWidth + 1, height + 1, 3) or Vector3.new(6, height, 6)
			volume.CFrame = at * CFrame.new(0, height / 2, 0)
		end
		if look then
			local full = look:GetScale()
			local started = os.clock()
			local connection
			connection = RunService.Heartbeat:Connect(function()
				local s = os.clock() - started
				local done = not look.Parent or s > 0.45
				if done then
					connection:Disconnect()
					s = 10
				end
				-- a damped spring: starts at 90%, overshoots a touch, settles
				look:ScaleTo(full * (1 - 0.1 * math.exp(-9 * s) * math.cos(14 * s)))
				local box, size = look:GetBoundingBox()
				look:PivotTo(look:GetPivot() + (t.position - (box.Position - Vector3.new(0, size.Y / 2, 0))))
				if done and look.Parent then
					placeArchers(look, levelEntry(t.type, t.level, t.branch), at, 1)
					freePlayers(model) -- (a bigger level can reach over the hero)
				end
			end)
		end
		Effects.Ring(t.position + Vector3.new(0, 0.25, 0), 5, Color3.fromRGB(205, 190, 160), 0.35)
		if typeof(t.owner) == "Instance" then
			StoreService.ApplyModelSkin(model, StoreService.SkinFor(t.owner, t.type))
		end
		setMasteryMark(model, t)
	elseif t.wall then
		-- no painted look yet (the part-built logs): rebuild it a little taller, tinted by its branch
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") and (part.Name == "Log" or part.Name == "Post") then
				part:Destroy()
			end
		end
		local branch = Config.TowerBranch(t.type, t.branch)
		local at = CFrame.lookAt(t.position, t.position + t.wall.Dir)
		local wood = Color3.fromRGB(120, 82, 50)
		for i = 0, t.level + 1 do
			newPart(model, { Name = "Log", Shape = Enum.PartType.Cylinder, Size = Vector3.new(Config.PathWidth + 1, 1.15, 1.15),
				CFrame = at * CFrame.new(0, 0.6 + i * 1.05, 0), Color = wood:Lerp(branch and branch.Color or info.Color, 0.3),
				Material = Enum.Material.Wood })
		end
		freePlayers(model)
		Effects.Ring(t.position + Vector3.new(0, 0.25, 0), 5, Color3.fromRGB(205, 190, 160), 0.35)
	else
		-- towers with one look grow their plinth a little, and glow at the top level
		base.Size += Vector3.new(0.6, 0.2, 0.6)
		if t.level == #info.Levels then
			local glow = Instance.new("PointLight")
			glow.Color = Color3.fromRGB(255, 210, 80)
			glow.Range = 10
			glow.Parent = base
		end
		Effects.Burst(t.position + Vector3.new(0, 4, 0), 6, Color3.fromRGB(255, 220, 90), 0.4)
	end
	Effects.Text(t.position + Vector3.new(0, (height or 10) + 1.5, 0), "LEVEL " .. t.level, Color3.fromRGB(255, 220, 90))
	Sound.Play("Upgrade", t.position)
	return true
end

function TowerService.Sell(_player, model)
	local t = towers[model]
	if not t then
		return false, "That's not a defender"
	end
	-- (co-op: only the builder sells their defender)
	if typeof(_player) == "Instance" and isOtherPlayer(t.owner, _player) then
		return false, "Only " .. t.owner.DisplayName .. " can sell this one"
	end
	-- everything back before the first wave and just after placing or upgrading (Config.RefundWindow)
	local full = (State.Get("Wave") or 0) == 0 or workspace:GetServerTimeNow() < (model:GetAttribute("FullRefundUntil") or 0)
	local rate = full and 1 or Config.SellRefund
	local refund = math.floor(t.spent * rate)
	-- each payer gets their own part back (a payer who left: the owner gets it)
	local mine = 0
	for payer, amount in t.paid or {} do
		local back = math.floor(amount * rate)
		if payer and payer ~= t.owner and payer.Parent then
			State.GiveMana(payer, back)
		else
			mine += back
		end
	end
	if t.paid == nil then
		mine = refund
	end
	State.GiveMana(t.owner, mine)
	Effects.Text(t.position + Vector3.new(0, 6, 0), "+" .. refund .. " mana", Color3.fromRGB(170, 150, 255))
	Effects.Burst(t.position + Vector3.new(0, 2, 0), 5, Color3.fromRGB(200, 180, 140), 0.3, 0.4)
	Sound.Play("Sell", t.position)
	State.AddBuild(t.owner, -(Config.BuildPoints[t.type] or 0))
	if t.wall then
		EnemyService.Blockers[t.wall.Key] = nil
	end
	EnemyService.Revealers[model] = nil
	clearPiles(t)
	clearGuards(t)
	towers[model] = nil
	refreshAuras()
	model:Destroy()
	return true, refund
end

-- the Target button on the defender panel: First / Strongest / Flying (Config.TargetModes)
function TowerService.SetTarget(player, model, mode)
	local t = towers[model]
	if not t then
		return false, "That's not a defender"
	end
	if Config.TargetModes.None[t.type] then
		return false, "It hits everything in range"
	end
	if typeof(player) == "Instance" and isOtherPlayer(t.owner, player) then
		return false, "Only " .. t.owner.DisplayName .. " can change its target"
	end
	if typeof(mode) ~= "string" or not table.find(Config.TargetModes.Order, mode) then
		return false, "Unknown target"
	end
	model:SetAttribute("Target", mode)
	if typeof(player) == "Instance" then
		player:SetAttribute("Target_" .. t.type, mode)
	end
	return true
end

-- the goblin a defender shoots from `targets` (InRange: the one furthest along the path first)
local function pick(model, targets)
	local mode = model and model:GetAttribute("Target") or "First"
	if mode == "Flying" then
		for _, e in targets do
			if e.stats.Flying then
				return e
			end
		end
		return targets[1]
	elseif mode == "Strongest" then
		local best = targets[1]
		for _, e in targets do
			if e.health > best.health then
				best = e
			end
		end
		return best
	end
	return targets[1]
end
TowerService.PickTarget = pick

-- a boss slam knocks defenders out for a moment
function TowerService.Stun(position, radius, seconds)
	for _, t in towers do
		if t.wall and (flat(t.position) - flat(position)).Magnitude <= radius then
			TowerService.HurtWall(t, t.wall.MaxHealth * Config.Barricade.BossSlam)
		elseif (flat(t.position) - flat(position)).Magnitude <= radius then
			t.nextShot = math.max(t.nextShot, Clock.now + seconds)
			Effects.Text(t.position + Vector3.new(0, 9, 0), "Stunned", Color3.fromRGB(255, 200, 120), 0.9)
		end
	end
end

-- one defender, by its model (a boss's job, BossService): jammed for `seconds`, until Unjam frees it
function TowerService.Jam(model, seconds)
	local t = towers[model]
	if t then
		t.nextShot = math.max(t.nextShot, Clock.now + seconds)
		t.jammedUntil = Clock.now + seconds
		model:SetAttribute("Jammed", true)
	end
end

function TowerService.Unjam(model)
	local t = towers[model]
	if t and t.jammedUntil then
		if Clock.now < t.jammedUntil then
			t.nextShot = math.min(t.nextShot, Clock.now + 0.2)
		end
		t.jammedUntil = nil
		model:SetAttribute("Jammed", nil)
	end
end

function TowerService.Clear()
	for model, t in towers do
		clearPiles(t)
		clearGuards(t)
		model:Destroy()
	end
	table.clear(fires)
	table.clear(towers)
	table.clear(EnemyService.Blockers)
	table.clear(EnemyService.Revealers)
	for _, tur in turrets do
		tur.model:Destroy()
	end
	table.clear(turrets)
	State.Set("BuildUsed", 0)
end

local function faceTarget(t, targetPos)
	if not t.turners then
		return
	end
	local flatTarget = Vector3.new(targetPos.X, t.position.Y, targetPos.Z)
	if (flatTarget - t.position).Magnitude < 0.5 then
		return
	end
	local turn = CFrame.lookAt(t.position, flatTarget)
	for _, item in t.turners do
		item.part.CFrame = turn * item.offset
		item.part:SetAttribute("HomeCFrame", nil)
	end
end

-- the Rally boon (Config.Boons, BoonService): the biggest bonus of any hero standing near this spot, 0 when none.
-- (read from each hero's "Boon_Rally" attribute; the hero list is short, at most 4)
local RALLY = Config.FindById(Config.Boons, "Rally")
local function rallyNear(position)
	local best = 0
	for _, player in Players:GetPlayers() do
		local stacks = player:GetAttribute("Boon_Rally") or 0
		local character = stacks > 0 and player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and (flat(root.Position) - flat(position)).Magnitude <= RALLY.Radius then
			best = math.max(best, stacks * RALLY.Per)
		end
	end
	return best
end

-- the owner's gear and stat points (Command = damage, Engineering = speed and range),
-- plus the Engineer's Overclock
local function boosted(t)
	-- (a summoned unit's own numbers and stars first, shared/Units)
	-- (with the level 3 branch merged in: Config.TowerStats)
	local base = Units.Stats(Config.TowerStats(t.type, t.level, t.branch), t.unit, t.stars)
	local owner = t.owner
	local command, engineering = 0, 0
	if owner and owner.Parent then
		command = (owner:GetAttribute("BonusCommand") or 0) / 100
		engineering = (owner:GetAttribute("BonusEngineering") or 0) / 100
	end
	local overclock = (t.overclockUntil and Clock.now < t.overclockUntil) and t.overclockSpeed or 1
	-- a pet's Rally (damage) and Spark (speed), see PetMoves
	if t.petRallyUntil and Clock.now < t.petRallyUntil then
		command += t.petRally
	end
	if t.petSparkUntil and Clock.now < t.petSparkUntil then
		overclock *= 1 + t.petSpark
	end
	-- a hero's Rally boon (Config.Boons): defenders near that hero shoot faster
	overclock *= 1 + rallyNear(t.position)
	local eventDamage = Config.WeeklyEvent().TowerDamage or 1
	-- a War Drum in reach (refreshAuras): faster shots, and by its branch more damage or more range
	local aura = t.aura
	local auraDamage, auraRange = 1, 1
	if aura then
		overclock *= 1 + aura.Speed
		auraDamage += aura.Damage
		auraRange += aura.Range
	end
	if command == 0 and engineering == 0 and overclock == 1 and eventDamage == 1 and not aura then
		return base
	end
	local stats = table.clone(base)
	-- (a well, a drum and a lantern have no shot: only the numbers they have are boosted)
	if base.Damage then
		stats.Damage = base.Damage * (1 + command) * eventDamage * auraDamage
	end
	if base.Poison then
		stats.Poison = base.Poison * (1 + command) * eventDamage * auraDamage
	end
	if base.Cooldown then
		stats.Cooldown = base.Cooldown / (1 + engineering) / overclock
	end
	if base.Range then
		stats.Range = base.Range * (1 + engineering / 2) * auraRange
	end
	return stats
end

boostedOf = boosted

-- Engineer's Overclock: defenders near a spot shoot faster for a while
function TowerService.Overclock(position, radius, speed, seconds)
	local count = 0
	for model, t in towers do
		if not t.wall and (flat(t.position) - flat(position)).Magnitude <= radius then
			t.overclockUntil = Clock.now + seconds
			t.overclockSpeed = speed
			count += 1
			Effects.Burst(t.position + Vector3.new(0, 5, 0), 4, Color3.fromRGB(255, 170, 60), 0.4)
			local base = model.PrimaryPart
			if base and not base:FindFirstChild("OverclockFire") then
				local fire = Instance.new("Sparkles")
				fire.Name = "OverclockFire"
				fire.SparkleColor = Color3.fromRGB(255, 170, 60)
				fire.Parent = base
				task.delay(seconds, function()
					fire:Destroy()
				end)
			end
		end
	end
	return count
end

-- a pet cheers on the defender nearest to a spot: kind = "Rally" (+damage) or "Spark" (+speed).
-- Prefers a defender that isn't boosted yet. Returns the defender's top position, or nil when none is near.
function TowerService.PetBoost(position, radius, kind, amount, seconds)
	local best, bestScore = nil, math.huge
	for _, t in towers do
		local d = (flat(t.position) - flat(position)).Magnitude
		if d <= radius and not t.wall then
			local busy = t["pet" .. kind .. "Until"] and Clock.now < t["pet" .. kind .. "Until"]
			local score = d + (busy and 1000 or 0)
			if score < bestScore then
				best, bestScore = t, score
			end
		end
	end
	if not best then
		return nil
	end
	best["pet" .. kind] = amount
	best["pet" .. kind .. "Until"] = Clock.now + seconds
	return best.position + Vector3.new(0, 5, 0)
end

-- Engineer's mini turret: shoots on its own for a while, then breaks down
function TowerService.SpawnTurret(owner, position, info)
	local model = Instance.new("Model")
	model.Name = "MiniTurret"
	local base = newPart(model, { Name = "Base", Size = Vector3.new(3, 1, 3), CFrame = CFrame.new(position + Vector3.new(0, 0.5, 0)),
		Color = Color3.fromRGB(90, 90, 100), Material = Enum.Material.Metal })
	newPart(model, { Name = "Leg", Size = Vector3.new(0.8, 2, 0.8), CFrame = CFrame.new(position + Vector3.new(0, 2, 0)),
		Color = Color3.fromRGB(70, 70, 80), Material = Enum.Material.Metal })
	local head = newPart(model, { Name = "Head", Size = Vector3.new(1.6, 1.2, 2.2), CFrame = CFrame.new(position + Vector3.new(0, 3.4, 0)),
		Color = Color3.fromRGB(255, 170, 60), Material = Enum.Material.Metal })
	model.PrimaryPart = base
	model.Parent = workspace:FindFirstChild("Effects") or workspace
	Effects.Burst(position + Vector3.new(0, 2, 0), 4, Color3.fromRGB(255, 190, 90), 0.3)
	table.insert(turrets, { owner = owner, model = model, head = head, position = position, info = info,
		expires = Clock.now + info.Time, nextShot = 0 })
end

local function runTurrets(now)
	for i = #turrets, 1, -1 do
		local tur = turrets[i]
		if now > tur.expires or not tur.model.Parent then
			Effects.Burst(tur.position + Vector3.new(0, 2, 0), 4, Color3.fromRGB(150, 150, 150), 0.3)
			tur.model:Destroy()
			table.remove(turrets, i)
		elseif now >= tur.nextShot then
			local target = EnemyService.TowerTargets(tur.position, tur.info.Range)[1]
			if target then
				tur.nextShot = now + tur.info.Cooldown
				local from = tur.position + Vector3.new(0, 3.4, 0)
				local to = EnemyService.Aim(target, 0.6)
				tur.head.CFrame = CFrame.lookAt(from, Vector3.new(to.X, from.Y, to.Z))
				Effects.Bolt(from, to, Color3.fromRGB(255, 200, 90), 0.25, 0.1)
				local command = tur.owner.Parent and (tur.owner:GetAttribute("BonusCommand") or 0) / 100 or 0
				EnemyService.Damage(target, tur.info.Damage * (1 + command), nil, nil, nil, tur.position, nil, tur.owner)
			end
		end
	end
end

-- a summoned unit's trick on every hit it lands (shared/Units Trait). Small and short on screen (6A): the burn and
-- the slow use the goblin's own looks, a splash is one small ring, a chain one thin bolt per jump.
local function applyTrait(t, e, amount, trait)
	if not trait or amount <= 0 or not e.position then
		return
	end
	if trait.Kind == "Burn" then
		EnemyService.Burn(e, amount * trait.Share, trait.Time, nil, t)
	elseif trait.Kind == "Chill" then
		EnemyService.Slow(e, trait.Slow, trait.Time)
	elseif trait.Kind == "Stun" then
		if not e.stats.Boss and math.random() < trait.Chance then
			EnemyService.Freeze(e, trait.Time)
		end
	elseif trait.Kind == "Splash" then
		local count = 0
		for _, other in EnemyService.TowerTargets(e.position, trait.Radius, t.type) do
			if count >= trait.Max then
				break
			end
			if other ~= e and not other.dead then
				count += 1
				EnemyService.Damage(other, amount * trait.Share, nil, nil, nil, e.position, t)
			end
		end
		if count > 0 then
			Effects.Ring(e.position + Vector3.new(0, 0.3, 0), trait.Radius * 0.5, t.type == "Ranger"
				and Color3.fromRGB(235, 220, 170) or Color3.fromRGB(205, 190, 160), 0.25)
		end
	elseif trait.Kind == "Chain" then
		local hitSet = { [e] = true }
		local current = e
		for _ = 1, trait.Jumps do
			local nextOne
			for _, other in EnemyService.TowerTargets(current.position, trait.Reach, t.type) do
				if not hitSet[other] and not other.dead then
					nextOne = other
					break
				end
			end
			if not nextOne then
				break
			end
			hitSet[nextOne] = true
			local from = current.position + Vector3.new(0, current.stats.Size * 0.6, 0)
			local to = nextOne.position + Vector3.new(0, nextOne.stats.Size * 0.6, 0)
			Effects.Lightning(from, to, Color3.fromRGB(255, 230, 160))
			EnemyService.Damage(nextOne, amount * trait.Share, nil, nil, nil, from, t)
			current = nextOne
		end
	end
end

-- a defender's hit on a goblin: the damage, then its unit's trick and its branch's trick (if it has them)
local function hit(t, e, amount, showNumber, from)
	EnemyService.Damage(e, amount, nil, showNumber, nil, from, t)
	local unit = t.unit and Units.ById[t.unit]
	applyTrait(t, e, amount, unit and unit.Trait)
	local branch = t.branch and Config.TowerBranch(t.type, t.branch)
	applyTrait(t, e, amount, branch and branch.Trait)
end

-- what a defender's level and branch switch on, read by EnemyService on every hit (t is the `tower` it gets):
-- ignoreArmor (Config ArmorPierce). Set when it is placed and upgraded.
local function setFlags(t)
	local stats = Config.TowerStats(t.type, t.level, t.branch)
	t.ignoreArmor = stats and stats.ArmorPierce or nil
end

-- The War Drums (Config.Towers.WarDrum): every defender takes the best drum in reach, by its Speed. Worked out when
-- a defender is placed, upgraded or sold, never per shot.
refreshAuras = function()
	local drums = {}
	for _, t in towers do
		local stats = Config.TowerStats(t.type, t.level, t.branch)
		if stats and stats.Aura then
			table.insert(drums, { t = t, stats = stats })
		end
		setFlags(t)
	end
	for model, t in towers do
		local best
		for _, drum in drums do
			if drum.t ~= t and not Config.TowerStats(t.type, t.level, t.branch).Aura
				and (Vector3.new(drum.t.position.X - t.position.X, 0, drum.t.position.Z - t.position.Z)).Magnitude <= drum.stats.Aura
				and (not best or drum.stats.Speed > best.Speed or (drum.stats.Speed == best.Speed and (drum.stats.AuraDamage or drum.stats.AuraSees) and not (best.AuraDamage or best.AuraSees))) then
				best = drum.stats
			end
		end
		t.aura = best and { Speed = best.Speed or 0, Damage = best.AuraDamage or 0, Range = best.AuraRange or 0, Sees = best.AuraSees } or nil
		-- (the panel shows "War Drum: +20% speed" on a defender in reach)
		model:SetAttribute("AuraSpeed", best and best.Speed or nil)
		-- (true on a defender that aims at veiled monsters: a Hawkeye, or any defender near a Scout Drum)
		local own = Config.TowerStats(t.type, t.level, t.branch)
		model:SetAttribute("SeesVeil", ((own and own.SeesVeil) or (best and best.AuraSees)) and true or nil)
		local shown = Units.Stats(Config.TowerStats(t.type, t.level, t.branch), t.unit, t.stars)
		if best and shown.Range and shown.Range > 0 and (best.AuraRange or 0) > 0 then
			model:SetAttribute("Range", shown.Range * (1 + best.AuraRange))
		elseif shown.Range and not shown.Aura then
			model:SetAttribute("Range", shown.Range)
		end
	end
end

-- The Mana Wells (Config.Towers.ManaWell): GameService calls this when a wave is cleared. Each well pays its Income
-- into the team's mana; one small "+25" rises from each well (the wave banner names the total once).
-- (co-op, docs/coop.md: your well pays your own mana, like your sale pays you; a well with no player, from tools, pays
-- the team). Returns the sum and { [owner] = their wells' sum }.
function TowerService.PayWells()
	local total, byOwner = 0, {}
	for _, t in towers do
		local stats = Config.TowerStats(t.type, t.level, t.branch)
		if stats and stats.Income then
			total += stats.Income
			State.GiveMana(t.owner, stats.Income)
			if t.owner then
				byOwner[t.owner] = (byOwner[t.owner] or 0) + stats.Income
			end
			Effects.Text(t.position + Vector3.new(0, 11, 0), "+" .. stats.Income, Color3.fromRGB(170, 150, 255))
		end
	end
	return total, byOwner
end

-- a Lucky Well's extra mana for a kill at `position` (GameService.onKilled): the best well in reach counts
function TowerService.KillMana(position)
	local best = 0
	for _, t in towers do
		local stats = Config.TowerStats(t.type, t.level, t.branch)
		if stats and stats.KillMana and (Vector3.new(position.X - t.position.X, 0, position.Z - t.position.Z)).Magnitude <= (stats.Range or 0) then
			best = math.max(best, stats.KillMana)
		end
	end
	return best
end

-- the middle of the road within `range` of a spot, every 2 studs (for the Thorn Sower's piles): { Vector3 }
-- (not right at the monsters' start or at the portal: Config.ThornPile)
function TowerService.RoadSpots(position, range)
	local spots = {}
	local rules = Config.ThornPile
	-- (every road; the stretch two roads share is walked once, on road 1)
	for r = 1, EnemyService.RoadCount() do
		local length = EnemyService.PathLength(r)
		for d = rules.FromStart, length - rules.FromPortal, 2 do
			local point = EnemyService.PathPoint(d, r)
			local spot = r > 1 and Config.PathSpot(point)
			if (Vector3.new(point.X - position.X, 0, point.Z - position.Z)).Magnitude <= range and not (spot and spot.At[1]) then
				table.insert(spots, point)
			end
		end
	end
	return spots
end

-- A Thorn Sower's piles (Config.Towers.ThornSower): t.piles = { { position, left, part, struck = { [enemy] = true } } }
clearPiles = function(t)
	for _, pile in t.piles or {} do
		pile.part:Destroy()
	end
	t.piles = nil
end

local function throwPile(t, stats)
	local spots = TowerService.RoadSpots(t.position, stats.Range)
	if #spots == 0 then
		return
	end
	t.piles = t.piles or {}
	-- a spot with no pile of this sower within 3 studs, tried a few times; the road's width gives each some side room
	local spot
	for _ = 1, 6 do
		local try = spots[math.random(#spots)] + Vector3.new((math.random() - 0.5) * (Config.PathWidth - 4), 0, (math.random() - 0.5) * 2)
		local free = true
		for _, pile in t.piles do
			if (pile.position - try).Magnitude < 3 then
				free = false
				break
			end
		end
		if free then
			spot = try
			break
		end
	end
	if not spot then
		return
	end
	local branch = t.branch and Config.TowerBranch(t.type, t.branch)
	local part = Instance.new("Part")
	part.Name = "ThornPile"
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(0.5, 3.4, 3.4)
	part.CFrame = CFrame.new(spot + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	part.Color = branch and branch.Color or Config.Towers.ThornSower.Color
	part.Material = Enum.Material.Wood
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Parent = workspace:FindFirstChild("Effects") or workspace
	local pile = { position = spot, left = stats.Hits, part = part, struck = {} }
	table.insert(t.piles, pile)
	-- the throw: a small clump flies from the scoop and the pile shows where it lands
	Effects.Projectile(t.muzzle, spot + Vector3.new(0, 0.4, 0), part.Color, 1.1, 0.45, function()
		if part.Parent then
			part.Transparency = 0
		end
	end)
end

-- every monster that walks over a pile takes its damage once; a pile is used up after its Hits
local function runPiles(t)
	if not t.piles or #t.piles == 0 then
		return
	end
	local stats = boostedOf(t)
	for i = #t.piles, 1, -1 do
		local pile = t.piles[i]
		if pile.part.Transparency == 0 then
			for _, e in EnemyService.TowerTargets(pile.position, Config.ThornPile.Reach, t.type, true) do
				if not pile.struck[e] and pile.left > 0 then
					pile.struck[e] = true
					pile.left -= 1
					hit(t, e, stats.Damage, nil, pile.position)
					if stats.PileSlow then
						EnemyService.Slow(e, stats.PileSlow, stats.PileSlowTime or 1)
					end
				end
			end
			if pile.left <= 0 then
				pile.part:Destroy()
				table.remove(t.piles, i)
			end
		end
	end
end

-------------------------------------------------------------------------------
-- The second batch (Config.Towers SunPrism, GaleTotem, HornetHive, GuardPost)
-------------------------------------------------------------------------------
-- The Sun Prism's beams: t.beams = { { beam, from, to, target, ramp } }. A beam stays on its monster while that one
-- is in reach and its ramp grows; when the monster dies or leaves, the beam takes the next one and starts at 1.
-- The beam itself is a Beam from the prism to an attachment in the monster, so it follows the monster every frame.
local function prismBeam(t, model, i, color)
	t.beams = t.beams or {}
	local b = t.beams[i]
	if b and b.beam.Parent and b.from.Parent then
		return b
	end
	local holder = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	local from = Instance.new("Attachment")
	from.Name = "SunBeamFrom"
	from.Parent = holder
	local beam = Instance.new("Beam")
	beam.Name = "SunBeam"
	beam.Attachment0 = from
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new(0.15)
	beam.Enabled = false
	beam.Parent = holder
	b = { beam = beam, from = from, ramp = 1 }
	t.beams[i] = b
	return b
end

local function runPrism(t, stats, targets, model)
	local count = stats.Beams or 1
	local branch = t.branch and Config.TowerBranch(t.type, t.branch)
	local color = branch and branch.Color or Config.Towers[t.type].Color
	local inReach, taken = {}, {}
	for _, e in targets do
		inReach[e] = true
	end
	t.beams = t.beams or {}
	for i = 1, count do
		local b = t.beams[i]
		if b and b.target then
			if inReach[b.target] and not b.target.dead and (b.target.health or 0) > 0 then
				taken[b.target] = true
			else
				b.target = nil
			end
		end
	end
	for i = 1, count do
		local b = prismBeam(t, model, i, color)
		b.from.WorldPosition = t.muzzle
		if b.target then
			b.ramp = math.min(stats.RampMax, b.ramp + stats.Ramp * stats.Cooldown)
		else
			-- the Target button's monster first, then the next free one along the road
			local choice = #targets > 0 and pick(model, targets) or nil
			if choice and taken[choice] then
				choice = nil
				for _, e in targets do
					if not taken[e] then
						choice = e
						break
					end
				end
			end
			b.target, b.ramp = choice, 1
			if choice then
				taken[choice] = true
			end
		end
		local target = b.target
		if target then
			local part = target.model and (target.model.PrimaryPart or target.model:FindFirstChildWhichIsA("BasePart"))
			if part and (not b.to or b.to.Parent ~= part) then
				if b.to then
					b.to:Destroy()
				end
				b.to = Instance.new("Attachment")
				b.to.Name = "SunBeamTo"
				b.to.Parent = part
				b.beam.Attachment1 = b.to
			end
			-- (thin: 0.25 studs at the start, under a stud at the highest ramp)
			local width = 0.25 + 0.11 * (b.ramp - 1)
			b.beam.Width0, b.beam.Width1 = width, width
			b.beam.Enabled = part ~= nil
			hit(t, target, stats.Damage * b.ramp, nil, t.position)
		else
			b.beam.Enabled = false
		end
	end
	model:SetAttribute("Ramp", t.beams[1] and t.beams[1].target and math.floor(t.beams[1].ramp * 10 + 0.5) / 10 or nil)
end

-- The Gale Totem's gust: everything in reach is pushed back along the road (never a boss), flyers are pulled down
local function gust(t, stats, all)
	local branch = t.branch and Config.TowerBranch(t.type, t.branch)
	local color = branch and branch.Color or Config.Towers[t.type].Color
	-- (a short puff at the totem; the monsters sliding back are the effect)
	Effects.Ring(t.position + Vector3.new(0, 0.4, 0), math.min(stats.Range, 9), color, 0.4)
	Sound.Play("Swing", t.position)
	local pushed, pulled = 0, 0
	for _, e in all do
		if EnemyService.PullDown(e, stats.GroundTime) then
			pulled += 1
			if stats.FlyerDamage then
				hit(t, e, stats.FlyerDamage, true, t.position)
			end
		end
		if not e.stats.Boss and not e.dead then
			EnemyService.Knockback(e, stats.Push, stats.Push + 2)
			pushed += 1
			if stats.Slow then
				EnemyService.Slow(e, stats.Slow, stats.SlowTime or 1)
			end
		end
	end
	return pushed, pulled
end

-- The Hornet Hive's volley: each hornet takes its own monster, flyers first, then along the road; with fewer
-- monsters than hornets they share. One message to the screens per volley (CombatLooks.Stings).
local function sting(t, stats, targets)
	local order = {}
	for _, e in targets do
		if e.stats.Flying then
			table.insert(order, e)
		end
	end
	for _, e in targets do
		if not e.stats.Flying then
			table.insert(order, e)
		end
	end
	local branch = t.branch and Config.TowerBranch(t.type, t.branch)
	local aims, struck = {}, {}
	for i = 1, stats.Hornets do
		local target = order[(i - 1) % #order + 1]
		aims[i] = EnemyService.Aim(target, 0.6)
		struck[i] = target
	end
	local travel = 0.22 / math.max(Clock.scale, 0.25) -- (real seconds: shorter on 2x speed)
	Remotes.CombatFx:FireAllClients("Stings", t.muzzle, aims, branch and branch.Color or Config.Towers[t.type].Color, travel,
		stats.StingSlow and 0.7 or 0.45)
	task.delay(travel, function()
		for _, target in struck do
			if not target.dead and (target.health or 0) > 0 then
				hit(t, target, stats.Damage * (target.stats.Flying and (stats.FlyerBonus or 1) or 1), nil, t.position)
				if stats.StingSlow then
					EnemyService.Slow(target, stats.StingSlow, stats.StingSlowTime or 1)
				end
			end
		end
	end)
end

-- A Guard Post's guards: t.guards = { { distance, position, figure, holding, holdUntil, restUntil, nextHurt } }.
-- They stand on the road at the spot nearest the post, Config.Guard.Spacing apart along it.
clearGuards = function(t)
	for _, g in t.guards or {} do
		if g.holding then
			EnemyService.Release(g.holding)
		end
		g.figure:Destroy()
	end
	t.guards = nil
end

-- a guard: the painted figure (art/tripo/guard_post_guard, one static mesh; guardPose moves the whole figure), feet on
-- `at`, facing where `at` looks. While that model is loading or failed to load: a part-built one, legs, a body in the
-- post's colour, a head, a shield and a spear.
local function guardFigure(at, color)
	local template = ArtService.Model("guard_post_guard")
	if template then
		local painted = template:Clone()
		painted.Name = "Guard"
		local _, size = painted:GetBoundingBox()
		painted:ScaleTo(painted:GetScale() * Config.Guard.Height / size.Y)
		local box, newSize = painted:GetBoundingBox()
		local feet = CFrame.new(box.Position - Vector3.new(0, newSize.Y / 2, 0))
		painted:PivotTo(at * feet:Inverse() * painted:GetPivot())
		for _, p in painted:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
			end
		end
		painted.Parent = workspace:FindFirstChild("Effects") or workspace
		return painted
	end
	local figure = Instance.new("Model")
	figure.Name = "Guard"
	local function part(name, size, cf, partColor, material, shape)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = at * cf
		p.Color = partColor
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		if shape then
			p.Shape = shape
		end
		p.Parent = figure
		return p
	end
	local body = part("Body", Vector3.new(1.3, 1.5, 0.8), CFrame.new(0, 1.75, 0), color, Enum.Material.Fabric)
	part("Legs", Vector3.new(1.1, 1.0, 0.7), CFrame.new(0, 0.5, 0), Color3.fromRGB(70, 60, 55))
	part("Head", Vector3.one * 0.95, CFrame.new(0, 3.0, 0), Color3.fromRGB(232, 190, 150), nil, Enum.PartType.Ball)
	part("Helmet", Vector3.new(1.1, 0.45, 1.1), CFrame.new(0, 3.4, 0), Color3.fromRGB(150, 150, 160), Enum.Material.Metal)
	part("Shield", Vector3.new(1.2, 1.5, 0.2), CFrame.new(-0.5, 1.7, -0.6), Color3.fromRGB(120, 85, 50), Enum.Material.Wood)
	part("Spear", Vector3.new(0.14, 3.8, 0.14), CFrame.new(0.8, 2.2, -0.2), Color3.fromRGB(100, 75, 45), Enum.Material.Wood)
	figure.PrimaryPart = body
	figure.Parent = workspace:FindFirstChild("Effects") or workspace
	return figure
end

local function placeGuards(t, stats)
	clearGuards(t)
	local rules = Config.ThornPile
	-- the nearest stretch of road, on whichever road it is (r)
	local best, bestGap, r, length
	for road = 1, EnemyService.RoadCount() do
		local roadLength = EnemyService.PathLength(road)
		for d = rules.FromStart, roadLength - rules.FromPortal, 1 do
			local point = EnemyService.PathPoint(d, road)
			local gap = (Vector3.new(point.X - t.position.X, 0, point.Z - t.position.Z)).Magnitude
			if gap <= stats.Range and (not bestGap or gap < bestGap - 0.01) then
				best, bestGap, r, length = d, gap, road, roadLength
			end
		end
	end
	t.guards = {}
	if not best then
		return
	end
	local branch = t.branch and Config.TowerBranch(t.type, t.branch)
	local color = branch and branch.Color or Config.Towers[t.type].Color
	local spacing = Config.Guard.Spacing
	for i = 1, stats.Guards do
		local d = math.clamp(best + (i - (stats.Guards + 1) / 2) * spacing, rules.FromStart, length - rules.FromPortal)
		local point = EnemyService.PathPoint(d, r)
		local back = EnemyService.PathPoint(math.max(0, d - 2), r)
		local facing = Vector3.new(back.X - point.X, 0, back.Z - point.Z)
		facing = facing.Magnitude > 0.01 and facing.Unit or Vector3.new(0, 0, -1)
		-- (left and right of the road's middle in turn, so the row reads as a line of guards, not a queue)
		local side = Vector3.new(-facing.Z, 0, facing.X) * ((i % 2 == 0) and 1.6 or -1.6)
		local spot = point + side
		spot = Vector3.new(spot.X, (Ground.At(spot.X, spot.Z)), spot.Z)
		-- (at: where this guard stands on every road through its spot, so it holds monsters of either road there)
		local onRoads = Config.PathSpot(point)
		table.insert(t.guards, { distance = d, at = onRoads and onRoads.At or { [r] = d }, position = spot, restUntil = 0, nextHurt = 0,
			figure = guardFigure(CFrame.lookAt(spot, spot + facing), color), home = CFrame.lookAt(spot, spot + facing) })
	end
	t.guardKey = stats.Guards .. (t.branch or "")
end

-- (a guard who rests kneels: the figure sinks a little and fades, so the player sees which one is free)
local function guardPose(g, resting, toward)
	local cf = g.home
	if toward then
		local flat = Vector3.new(toward.X - cf.Position.X, 0, toward.Z - cf.Position.Z)
		if flat.Magnitude > 0.2 then
			cf = CFrame.lookAt(cf.Position + flat.Unit * math.min(0.7, flat.Magnitude * 0.3), cf.Position + flat.Unit * 4)
		end
	elseif resting then
		cf = cf * CFrame.new(0, -0.55, 0)
	end
	g.figure:PivotTo(cf * (g.pivotOffset or CFrame.new()))
	for _, p in g.figure:GetChildren() do
		if p:IsA("BasePart") then
			p.Transparency = resting and 0.45 or 0
		end
	end
end

local function runGuards(t, now)
	local stats = boostedOf(t)
	if not stats.Guards then
		return
	end
	if not t.guards or t.guardKey ~= stats.Guards .. (t.branch or "") then
		placeGuards(t, stats)
		for _, g in t.guards do
			g.pivotOffset = g.home:ToObjectSpace(g.figure:GetPivot())
		end
	end
	local jammed = t.jammedUntil and now < t.jammedUntil
	t.heldOnce = t.heldOnce or setmetatable({}, { __mode = "k" })
	local near -- (asked for once a frame, only when a guard is free)
	for _, g in t.guards do
		local e = g.holding
		if e then
			if jammed or e.dead or (e.health or 0) <= 0 or now >= g.holdUntil then
				EnemyService.Release(e)
				g.holding = nil
				g.restUntil = now + stats.Rest
				guardPose(g, true)
			elseif now >= g.nextHurt then
				g.nextHurt = now + Config.Guard.Tick
				hit(t, e, stats.Damage * Config.Guard.Tick, nil, g.position)
			end
		elseif not jammed and now >= g.restUntil then
			if g.rested ~= true then
				g.rested = true
				guardPose(g, false)
			end
			near = near or EnemyService.TowerTargets(t.position, stats.Range + Config.Guard.Spacing * 3, t.type, true)
			for _, candidate in near do
				if not t.heldOnce[candidate] and not candidate.heldUntil and not candidate.stats.Boss
					and g.at[candidate.route or 1] and math.abs((candidate.distance or -99) - g.at[candidate.route or 1]) <= Config.Guard.Reach
					and EnemyService.Hold(candidate, stats.Hold) then
					t.heldOnce[candidate] = true
					g.holding, g.holdUntil, g.nextHurt, g.rested = candidate, now + stats.Hold, now + Config.Guard.Tick, false
					guardPose(g, false, candidate.position)
					break
				end
			end
		end
	end
end

-- burning ground (a Wildfire Flame Cannon): whatever stands in it catches fire, checked twice a second
local nextFireTick = 0
local function runFires(now)
	if #fires == 0 or now < nextFireTick then
		return
	end
	nextFireTick = now + 0.5
	for i = #fires, 1, -1 do
		local fire = fires[i]
		if now >= fire.untilTime then
			table.remove(fires, i)
		else
			for _, e in EnemyService.TowerTargets(fire.position, fire.radius, "FlameCannon") do
				EnemyService.Burn(e, fire.dps, 1.2, nil, fire.tower)
			end
		end
	end
end

-- a Hex Lantern's light (Config.Towers.HexLantern): its Reveal radius and Hex, for EnemyService (nil for the rest)
function TowerService.SetLight(model, t)
	local stats = Config.TowerStats(t.type, t.level, t.branch)
	if stats and stats.Reveal then
		EnemyService.Revealers[model] = { Position = t.position, Radius = stats.Reveal, Hex = stats.Hex }
	end
end

local function shoot(t, now, model)
	if now < t.nextShot or EnemyService.Revealers[model] then
		return -- (a lantern shines, it never shoots)
	end
	local stats = boosted(t)
	if not stats.Cooldown then
		return -- (a Mana Well pays, a War Drum drums: neither shoots)
	end
	if stats.MaxPiles then
		-- the Thorn Sower throws at the road, with or without monsters, until its piles are all out
		if #(t.piles or {}) < stats.MaxPiles then
			t.nextShot = now + stats.Cooldown
			throwPile(t, stats)
		end
		return
	end
	if stats.Guards then
		return -- (a Guard Post's guards hold, they never shoot: runGuards)
	end
	if stats.Push then
		-- the Gale Totem blows at everything in reach, seen or veiled; with nothing there it waits
		local all = EnemyService.TowerTargets(t.position, stats.Range, t.type, true)
		if #all > 0 then
			t.nextShot = now + stats.Cooldown
			gust(t, stats, all)
		end
		return
	end
	-- sees veiled monsters by itself (Ranger Hawkeye) or through a Scout Drum in reach
	local sees = stats.SeesVeil or (t.aura and t.aura.Sees) or nil
	local targets = EnemyService.TowerTargets(t.position, stats.Range, t.type, sees)
	if stats.Ramp then
		-- the Sun Prism ticks with or without a monster (its beams go out when there is none)
		t.nextShot = now + stats.Cooldown
		runPrism(t, stats, targets, model)
		return
	end
	if stats.MinRange then
		-- the Boulder Catapult can't hit what stands close to it
		for i = #targets, 1, -1 do
			local e = targets[i]
			if (Vector3.new(e.position.X - t.position.X, 0, e.position.Z - t.position.Z)).Magnitude < stats.MinRange then
				table.remove(targets, i)
			end
		end
	end
	if #targets == 0 then
		return
	end
	t.nextShot = now + stats.Cooldown
	-- Overcharge units (shared/Units): every Every-th shot hits Mult times as hard
	local unit = t.unit and Units.ById[t.unit]
	if unit and unit.Trait and unit.Trait.Kind == "Overcharge" then
		t.shots = (t.shots or 0) + 1
		if t.shots % unit.Trait.Every == 0 then
			stats = table.clone(stats)
			stats.Damage *= unit.Trait.Mult
		end
	end
	-- (the Target button: called `first` from before there was a choice)
	local first = pick(model, targets)
	local hitAt = EnemyService.Aim(first, 0.6)

	if t.type == "Ranger" then
		faceTarget(t, first.position)
		-- the archers turn to the target, draw and release (client: ArcherLife); the arrow leaves the first one's bow
		-- (2026-11-24: every archer the player sees looses his own arrow; the damage is split between them, so the
		-- tower's damage per second stays exactly what it was)
		local look = model and model:FindFirstChild("Look")
		local froms = {}
		local archersList = {}
		for _, archer in look and look:GetChildren() or {} do
			if archer.Name == "Archer" then
				archer:SetAttribute("AimX", hitAt.X)
				archer:SetAttribute("AimZ", hitAt.Z)
				table.insert(archersList, archer)
				local box, size = archer:GetBoundingBox()
				local flat = Vector3.new(hitAt.X - box.Position.X, 0, hitAt.Z - box.Position.Z)
				table.insert(froms, box.Position + Vector3.new(0, size.Y * 0.12, 0) + (flat.Magnitude > 0.1 and flat.Unit * size.Y * 0.35 or Vector3.zero))
			end
		end
		if #froms == 0 then
			froms = { t.muzzle }
		end
		local share = stats.Damage / #froms
		-- (2026-11-27, shot polish) each archer draws when his own shot comes (ArcherLife lets go 0.15 s after it), the
		-- arrow leaves his bow at that moment (TowerLife: a real arrow on a slight arc) and the damage lands on arrival
		local shot = Config.TowerShots.Ranger
		for i, from in froms do
			task.delay((i - 1) * 0.12, function()
				local archer = archersList[i]
				if archer and archer.Parent then
					archer:SetAttribute("Shots", (archer:GetAttribute("Shots") or 0) + 1)
				end
				local travel = math.max((hitAt - from).Magnitude / shot.Speed, shot.MinFlight or 0)   -- (round 4: at least 0.22 s on screen)
				Remotes.CombatFx:FireAllClients("TowerShot", from, model, "Ranger", i, hitAt, shot.WindUp, travel)
				task.delay(shot.WindUp + travel, function()
					-- (an arrow lands only on a goblin still near the tower's reach: one that ran on while it flew is
					-- missed, as before arrows took time; autotest's rescue: the Sneak that slipped past is the hero's)
					local flat = Vector3.new(first.position.X - t.position.X, 0, first.position.Z - t.position.Z)
					if first.health and first.health > 0 and flat.Magnitude <= stats.Range then
						-- (the hit's source for the anim work's rock-back, MonsterAnim; our own knockback dropped: theirs reacts)
						hit(t, first, share, nil, t.position)
					end
				end)
			end)
		end
	elseif t.type == "FlameCannon" then
		-- (2026-11-24: level 3's two barrels fire in turn, half the damage each, the second half a cooldown later:
		-- the same damage per second, and the burn is put on by each as before)
		local muzzles = t.muzzles or { t.muzzle }
		local share = stats.Damage / #muzzles
		for i, from in muzzles do
			task.delay((i - 1) * stats.Cooldown / #muzzles, function()
				local aim = hitAt
				if i > 1 and first.position then
					aim = EnemyService.Aim(first, 0.6)
				end
				-- (2026-11-27, shot polish: the client turns the barrel, squashes, recoils and flies a fireball, TowerLife;
				-- the blast and the damage land when the fireball arrives)
				local shot = Config.TowerShots.FlameCannon
				local travel = (aim - from).Magnitude / shot.Speed
				Remotes.CombatFx:FireAllClients("TowerShot", from, model, "FlameCannon", i, aim, shot.WindUp, travel)
				task.delay(shot.WindUp + travel, function()
					-- fire and sparks instead of a solid ball
					Effects.Ring(aim - Vector3.new(0, 0.8, 0), stats.Radius, Color3.fromRGB(255, 120, 40), 0.35)
					Effects.Particles(aim, { Texture = "Fire", Color = Color3.fromRGB(255, 190, 80), Color2 = Color3.fromRGB(255, 70, 20),
						Count = 16, Size = 2.2, EndSize = 0.4, Speed = stats.Radius * 2.2, Life = 0.45, Spread = 70 })
					Sound.Play("Explosion", aim)
					for _, e in EnemyService.TowerTargets(aim, stats.Radius, t.type) do
						hit(t, e, share, nil, aim)
						EnemyService.Burn(e, stats.BurnDps, stats.BurnTime, nil, t)
					end
					-- Wildfire: the road keeps burning (one fire per cannon: a new blast moves it)
					if stats.GroundFire then
						for k = #fires, 1, -1 do
							if fires[k].tower == t then
								table.remove(fires, k)
							end
						end
						local spot = Vector3.new(aim.X, t.position.Y, aim.Z)
						table.insert(fires, { position = spot, radius = stats.GroundFire.Radius, dps = stats.GroundFire.Dps,
							untilTime = Clock.now + stats.GroundFire.Time, tower = t })
						Remotes.CombatFx:FireAllClients("GroundFire", spot, stats.GroundFire.Radius, stats.GroundFire.Time)
					end
				end)
			end)
		end
	elseif t.type == "FrostCrystal" then
		-- (2026-11-27, shot polish: on the client the crystal rises and glows, then the frost wave spreads from the base
		-- with an ease-out and fades, TowerLife (the "travel" slot carries the wave's radius); the chill lands at the
		-- end of the wind-up on the goblins in range then)
		-- (2026-11-30, round 6: the first goblins in reach get an ice shard each from the crown, sent with the shot so
		-- the client can fly them on release; every goblin is chilled when the wave's edge reaches it, Config.FrostArrive,
		-- the moment its shard and the edge land: the hit reads where it happens)
		local shot = Config.TowerShots.FrostCrystal
		local windUp = shot.WindUp
		local shardsAt = {}
		for _, e in targets do
			if #shardsAt >= (shot.Shards or 0) then
				break
			end
			table.insert(shardsAt, EnemyService.Aim(e, 0.6))
		end
		Remotes.CombatFx:FireAllClients("TowerShot", t.muzzle, model, "FrostCrystal", 1, t.position, windUp, stats.Range, shardsAt)
		task.delay(windUp, function()
			Sound.Play("Frost", t.position)
			for _, e in EnemyService.TowerTargets(t.position, stats.Range, t.type) do
				local flat = Vector3.new(e.position.X - t.position.X, 0, e.position.Z - t.position.Z)
				task.delay(Config.FrostArrive(flat.Magnitude, stats.Range), function()
					if e.dead or not e.health or e.health <= 0 then
						return
					end
					hit(t, e, stats.Damage, nil, t.position)
					EnemyService.Slow(e, stats.Slow, stats.SlowTime)
					if stats.Brittle then
						EnemyService.Brittle(e, stats.Brittle.Bonus, stats.Brittle.Time)
					end
					if stats.FreezeChance and math.random() < stats.FreezeChance and not e.stats.Boss then
						EnemyService.Freeze(e, 1)
					end
				end)
			end
		end)
	elseif t.type == "StormObelisk" then
		-- (2026-11-27, shot polish: the orb charges on the client first, TowerLife; the lightning and its damage follow
		-- at the end of the wind-up, on the first goblin still in range then, so no damage is lost; delayed, never a
		-- wait: shoot() runs inside the loop over every tower)
		local windUp = Config.TowerShots.StormObelisk.WindUp
		Remotes.CombatFx:FireAllClients("TowerShot", t.muzzle, model, "StormObelisk", 1, first.position, windUp, 0)
		task.delay(windUp, function()
			local current = first
			if not current.health or current.health <= 0 or current.dead then
				local left = EnemyService.TowerTargets(t.position, stats.Range, t.type)
				current = #left > 0 and pick(model, left) or nil
			end
			if not current then
				return
			end
			Sound.Play("Zap", t.muzzle)
			-- lightning jumps from goblin to goblin
			-- (struck, not hit: a table named hit hid the hit() function and every zap errored, autotest 2026-12-10)
			local struck = {}
			local from = t.muzzle
			-- Thunderclap: every StunEvery-th strike stuns what it hits
			local clap = false
			if stats.StunEvery then
				t.strikes = (t.strikes or 0) + 1
				clap = t.strikes % stats.StunEvery == 0
			end
			for _ = 1, stats.Chains do
				struck[current] = true
				local to = EnemyService.Aim(current, 0.6)
				Effects.Lightning(from, to, clap and Color3.fromRGB(255, 235, 150) or Color3.fromRGB(190, 170, 255))
				hit(t, current, stats.Damage, true, from)
				if clap and not current.stats.Boss then
					EnemyService.Freeze(current, stats.StunTime)
				end
				from = to
				local nextOne = nil
				for _, e in EnemyService.TowerTargets(current.position, 14, t.type) do
					if not struck[e] then
						nextOne = e
						break
					end
				end
				if not nextOne then
					break
				end
				current = nextOne
			end
		end)
	elseif t.type == "Ballista" then
		-- (it always aimed at the toughest goblin in range; that is now its default Target, Config.TargetModes)
		local target = first
		faceTarget(t, target.position)
		-- (2026-11-24: level 3's two ballistae each loose a bolt, a quarter second apart, half the damage each)
		local muzzles = t.muzzles or { t.muzzle }
		local damage = stats.Damage * (target.stats.Boss and stats.BossBonus or 1) / #muzzles
		-- (2026-11-27, Lemp: shot polish) the client animates the shot (TowerLife: the weapon turns to the target,
		-- pulls, looses a real bolt that flies an arc, recoils); the server only says which weapon shoots where and
		-- lands the damage when the bolt arrives
		local shot = Config.TowerShots.Ballista
		for i, from in muzzles do
			task.delay((i - 1) * 0.25, function()
				local aim = EnemyService.Aim(target, 0.6)
				local travel = math.max((aim - from).Magnitude / shot.Speed, shot.MinFlight or 0)
				Remotes.CombatFx:FireAllClients("TowerShot", from, model, "Ballista", i, aim, shot.WindUp, travel)
				task.delay(shot.WindUp + travel, function()
					local flat = Vector3.new(target.position.X - t.position.X, 0, target.position.Z - t.position.Z)
					if target.health and target.health > 0 and flat.Magnitude <= stats.Range then
						hit(t, target, damage, true, t.position)
						-- (a heavy hit: a 60 ms hit-stop, Ballista only; the anim work's rock-back is the knock)
						EnemyService.HitStop(target, 0.06)
					end
				end)
			end)
		end
	elseif t.type == "BoulderCatapult" then
		-- aimed at where the target will be when the boulder lands (its walk for Flight seconds, slows counted as now)
		-- (Flight is game time: on 2x speed the boulder flies twice as fast, so it still lands where it was aimed)
		local gameFlight = stats.Flight or 1.1
		local lead = first.distance and EnemyService.PathPoint(first.distance + EnemyService.SpeedOf(first) * gameFlight, first.route) or first.position
		local flight = gameFlight / math.max(Clock.scale, 0.25)
		local count = stats.Boulders or 1
		for i = 1, count do
			local spot = lead
			if count > 1 then
				local turn = (i - 1) / count * math.pi * 2 + math.random() * 0.8
				spot = lead + Vector3.new(math.cos(turn), 0, math.sin(turn)) * (stats.Scatter or 6) * (0.4 + math.random() * 0.6)
			end
			spot = Vector3.new(spot.X, lead.Y, spot.Z)
			task.delay((i - 1) * 0.12, function()
				Remotes.CombatFx:FireAllClients("Lob", t.muzzle, spot, flight, count > 1 and 1.5 or 2.2, Color3.fromRGB(120, 112, 104), stats.Radius)
				task.delay(flight, function()
					Effects.Ring(spot + Vector3.new(0, 0.3, 0), stats.Radius, Color3.fromRGB(190, 175, 150), 0.35)
					Sound.Play("Explosion", spot)
					for _, e in EnemyService.TowerTargets(spot, stats.Radius, t.type, sees) do
						hit(t, e, stats.Damage, nil, spot)
						if stats.Stun and not e.stats.Boss then
							EnemyService.Freeze(e, stats.Stun)
						end
					end
				end)
			end)
		end
	elseif t.type == "HornetHive" then
		sting(t, stats, targets)
	elseif t.type == "VenomBloom" then
		-- a spit of venom: a small hit now, and a stack of poison that keeps eating (EnemyService.Poison)
		local target = first
		local aim = EnemyService.Aim(target, 0.6)
		local travel = math.max((aim - t.muzzle).Magnitude / 45, 0.2)
		Effects.Projectile(t.muzzle, aim, Color3.fromRGB(150, 220, 70), 0.8, travel, function()
			if target.dead or not target.health or target.health <= 0 then
				return
			end
			hit(t, target, stats.Damage, nil, t.position)
			EnemyService.Poison(target, stats.Poison, stats.PoisonTime, stats.MaxStacks, t, stats.Rot, stats.Spread)
		end)
	end
end

-------------------------------------------------------------------------------
-- Path defenders (the Oak Barricade): a wall with health on the path. EnemyService stops enemies in rows in front of
-- it and calls OnHit for every enemy in the pile; heroes standing near repair it; Thornwall hurts whoever hits it, Rootwall
-- slows the lane in front of it. When its health runs out it breaks (its Build Points come back, its mana does not).
-------------------------------------------------------------------------------
local WALL = Config.Barricade
local wallKeys = 0

local function wallBar(t)
	local model = t.model
	local gui = model:FindFirstChild("WallHealth")
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Name = "WallHealth"
		gui.Size = UDim2.fromOffset(96, 12)
		gui.MaxDistance = 140
		gui.AlwaysOnTop = true -- (the wall's own posts and the units at it must not hide it)
		gui.Adornee = model.PrimaryPart
		gui.Parent = model
		local back = Instance.new("Frame")
		back.Name = "Back"
		back.Size = UDim2.fromScale(1, 1)
		back.BackgroundColor3 = Color3.fromRGB(40, 28, 20)
		back.BorderSizePixel = 0
		back.Parent = gui
		Instance.new("UICorner", back).CornerRadius = UDim.new(0.5, 0)
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(214, 170, 80)
		stroke.Thickness = 1.5
		stroke.Parent = back
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.BorderSizePixel = 0
		fill.Parent = back
		Instance.new("UICorner", fill).CornerRadius = UDim.new(0.5, 0)
	end
	-- the bar sits on the road on the player's side of the wall (above the wall it ended up under the wave panel at the
	-- top of a phone screen whenever the wall was far up the road)
	local _, height = lookFor(t.type, t.level, t.branch)
	local adornee = gui.Adornee
	if adornee then
		local dir = t.wall.Dir and Vector3.new(t.wall.Dir.X, 0, t.wall.Dir.Z) or Vector3.zero
		dir = dir.Magnitude > 0 and dir.Unit or dir
		-- low and out in front: at 55% of its height the bar still sat under the objective banner (NextGoal) from the
		-- run camera at 15 studs (test/shots BarCheck); at its foot, 3.5 studs out on the road, it is clear
		local spot = t.position + Vector3.new(0, (height or 3.4) * 0.2, 0) + dir * (t.wall.Depth + 3.5)
		-- (StudsOffsetWorldSpace is taken in the adornee's own axes, not the world's: a wall turned to span the path
		-- threw a world offset sideways, and the bar showed in the top right corner of a phone screen)
		gui.StudsOffsetWorldSpace = adornee.CFrame:VectorToObjectSpace(spot - adornee.Position)
	end
	local share = math.clamp(t.wall.Health / t.wall.MaxHealth, 0, 1)
	local fill = gui.Back.Fill
	if t.wall.Broken then
		-- broken: the bar shows the rebuild (empty until the player pays for it)
		fill.Size = UDim2.fromScale(math.clamp(t.wall.rebuild or 0, 0, 1), 1)
		fill.BackgroundColor3 = Color3.fromRGB(120, 180, 255)
		gui.Enabled = true
	else
		fill.Size = UDim2.fromScale(share, 1)
		fill.BackgroundColor3 = share > 0.5 and Color3.fromRGB(120, 200, 90) or share > 0.25 and Color3.fromRGB(240, 190, 70)
			or Color3.fromRGB(230, 80, 60)
		-- only while it is hurt: a full wall shows nothing over the road
		gui.Enabled = share < 0.999
	end
	model:SetAttribute("Health", math.floor(t.wall.Health + 0.5))
	model:SetAttribute("MaxHealth", t.wall.MaxHealth)
end

-- a broken wall sinks into a stump (StumpShare of it above the ground); while it is rebuilt it rises back with the
-- progress, so the model itself shows how far the rebuild is
local function sinkLook(t, raised)
	local look = t.model:FindFirstChild("Look")
	if not look then
		return
	end
	if not t.wall.lookPivot then
		t.wall.lookPivot = look:GetPivot()
	end
	local _, height = lookFor(t.type, t.level, t.branch)
	local down = (height or 4) * (1 - WALL.StumpShare) * (1 - raised)
	look:PivotTo(t.wall.lookPivot - Vector3.new(0, down, 0))
end

-- broken, not gone (Lemp 2026-11-26): enemies walk over the stump until the player pays to rebuild it. Model
-- attributes: Broken (true until rebuilt), Rebuilding (true while the rebuild runs), RebuildProgress (0..1).
local function breakWall(t)
	if not t.wall or t.wall.Broken then
		return
	end
	local wall = t.wall
	wall.Broken = true
	wall.Health = 0
	wall.rebuild = nil
	EnemyService.Blockers[wall.Key] = nil
	local model = t.model
	model:SetAttribute("Broken", true)
	model:SetAttribute("Rebuilding", false)
	model:SetAttribute("RebuildProgress", 0)
	model:SetAttribute("Repairing", false)
	Effects.Burst(t.position + Vector3.new(0, 2, 0), 7, Color3.fromRGB(150, 110, 70), 0.4, 0.5)
	Effects.Ring(t.position + Vector3.new(0, 0.3, 0), 7, Color3.fromRGB(190, 170, 140), 0.4)
	Effects.Text(t.position + Vector3.new(0, 6, 0), "Barricade broke!", Color3.fromRGB(255, 160, 120), 1.4)
	Sound.Play("Land", t.position)
	sinkLook(t, 0)
	wallBar(t)
end

-- the player pays RebuildCost; the rebuild then runs for RebuildTime seconds of game time (runWall)
function TowerService.Rebuild(_player, model)
	local t = towers[model]
	if not t or not t.wall then
		return false, "That's not a barricade"
	end
	if not t.wall.Broken then
		return false, "It isn't broken"
	end
	if t.wall.rebuild then
		return false, "Already rebuilding"
	end
	if not State.TrySpend(WALL.RebuildCost, _player) then
		return false, "Not enough mana"
	end
	t.wall.rebuild = 0
	model:SetAttribute("Rebuilding", true)
	Effects.Ring(t.position + Vector3.new(0, 0.25, 0), 5, Color3.fromRGB(205, 190, 160), 0.35)
	Sound.Play("Build", t.position)
	return true
end

local function finishRebuild(t)
	local wall = t.wall
	wall.Broken = false
	wall.rebuild = nil
	wall.Health = wall.MaxHealth
	wall.warned = false
	EnemyService.Blockers[wall.Key] = wall
	t.model:SetAttribute("Broken", false)
	t.model:SetAttribute("Rebuilding", false)
	t.model:SetAttribute("RebuildProgress", 1)
	sinkLook(t, 1)
	freePlayers(t.model)
	wall.lookPivot, wall.shownRebuild = nil, nil -- (an upgrade later swaps the look: measure it again next time)
	Effects.Ring(t.position + Vector3.new(0, 0.25, 0), 5, Color3.fromRGB(205, 190, 160), 0.35)
	Sound.Play("Build", t.position)
	wallBar(t)
end

function TowerService.HurtWall(t, amount)
	if not t.wall or t.wall.Broken then
		return
	end
	t.wall.Health -= amount
	t.wall.hurtAt = Clock.now
	if t.wall.Health <= 0 then
		breakWall(t)
		return
	end
	if not t.wall.warned and t.wall.Health < t.wall.MaxHealth * 0.3 then
		-- once per wall: the call to come and repair it
		t.wall.warned = true
		Effects.Text(t.position + Vector3.new(0, 7, 0), "Repair me!", Color3.fromRGB(255, 200, 120), 1.4)
	end
end

local function wallStats(t)
	return Units.Stats(Config.TowerStats(t.type, t.level, t.branch), t.unit, t.stars)
end

function TowerService.AddWall(model, t, spot)
	wallKeys += 1
	local stats = wallStats(t)
	local wall = { Key = wallKeys, Distance = spot.Distance, At = spot.At, Depth = 1.2, Dir = spot.Dir, Health = stats.Health,
		MaxHealth = stats.Health, count = 0 }
	t.model = model
	-- (the build preview keeps barricades apart with these: studs along road PathRoute)
	model:SetAttribute("PathDistance", spot.Distance)
	model:SetAttribute("PathRoute", spot.Route or 1)
	t.wall = wall
	wall.OnHit = function(enemy, dt)
		TowerService.HurtWall(t, Config.WallHit(enemy.name, enemy.healthMultiplier) * dt)
		local now = Clock.now
		-- a dull knock now and then, not on every hit (6A: rare and small)
		if now >= (wall.nextKnock or 0) then
			wall.nextKnock = now + 0.9 + math.random() * 0.5
			Sound.Play("Land", t.position)
		end
		local thorns = wallStats(t).Thorns
		if thorns then
			EnemyService.Damage(enemy, thorns * dt, nil, nil, nil, nil, t) -- (a thorn kill counts for its mastery)
		end
	end
	EnemyService.Blockers[wall.Key] = wall
	wallBar(t)
end

-- after an upgrade: more health, the hurt share kept (a half-broken wall stays half-broken, only taller)
function TowerService.UpgradeWall(t)
	local stats = wallStats(t)
	local share = t.wall.Health / t.wall.MaxHealth
	t.wall.MaxHealth = stats.Health
	t.wall.Health = stats.Health * share
	t.wall.warned = false
	wallBar(t)
end

runWall = function(t, dt)
	local wall = t.wall
	if wall.Broken then
		-- dt is game time (Clock.scale), so a faster run rebuilds faster in real seconds
		if wall.rebuild then
			wall.rebuild = math.min(1, wall.rebuild + dt / WALL.RebuildTime)
			if wall.rebuild >= 1 then
				finishRebuild(t)
				return
			end
			if wall.rebuild - (wall.shownRebuild or 0) >= 0.02 then
				wall.shownRebuild = wall.rebuild
				t.model:SetAttribute("RebuildProgress", wall.rebuild)
				sinkLook(t, wall.rebuild)
				wallBar(t)
				freePlayers(t.model) -- (the wall rises out of the road: whoever stands in it steps aside)
			end
		end
		return
	end
	-- (no repairs while it stands, Lemp 2026-12-01: "only let barricade repair when its actually broken". Damage
	-- adds up over the waves; a broken wall comes back only through the paid Rebuild)
	-- Rootwall: the lane in front of it walks at half speed
	local stats = wallStats(t)
	if stats.Slow and stats.Range and stats.Range > 0 then
		for _, e in EnemyService.GetActive() do
			local at = EnemyService.WallAt(wall, e.route)
			if not e.dead and not e.stats.Flying and at and e.distance <= at and e.distance >= at - stats.Range then
				EnemyService.Slow(e, stats.Slow, 0.3)
			end
		end
	end
	-- the bar: about ten updates a second is plenty
	wall.barIn = (wall.barIn or 0) - dt
	if wall.barIn <= 0 then
		wall.barIn = 0.1
		wallBar(t)
	end
end

function TowerService.Start()
	Remotes.PlaceTower.OnServerInvoke = TowerService.PlaceFromBar
	-- (co-op: a player who leaves hands their defenders, and what they paid, to a teammate; State picks who)
	State.OnLeave(function(leaver, heir)
		for model, t in towers do
			if t.owner == leaver then
				t.owner = heir
				model:SetAttribute("Owner", heir.UserId)
				if t.paid then
					t.paid[heir] = (t.paid[heir] or 0) + (t.paid[leaver] or 0)
					t.paid[leaver] = nil
					addPaid(t, heir, 0)
				end
			elseif t.paid and t.paid[leaver] then
				t.paid[leaver] = nil -- (their chip-in on someone else's defender goes back to its owner on a sale)
				addPaid(t, t.owner, 0)
			end
		end
		Remotes.Notify:FireClient(heir, leaver.DisplayName .. " left. Their defenders are yours now",
			Color3.fromRGB(200, 200, 255))
	end)
	Remotes.UpgradeTower.OnServerInvoke = TowerService.Upgrade
	Remotes.SellTower.OnServerInvoke = TowerService.Sell
	EnemyService.OnTowerKill = onTowerKill
	Remotes.SetTowerTarget.OnServerInvoke = TowerService.SetTarget

	RunService.Heartbeat:Connect(function(realDt)
		local now = Clock.now
		runTurrets(now)
		runFires(now)
		for model, t in towers do
			if not model.Parent then
				clearGuards(t)
				towers[model] = nil
				EnemyService.Revealers[model] = nil
				if t.wall then
					EnemyService.Blockers[t.wall.Key] = nil
				end
			elseif t.wall then
				runWall(t, realDt * Clock.scale)
			else
				shoot(t, now, model)
				runPiles(t)
				runGuards(t, now)
			end
		end
	end)
end

return TowerService
