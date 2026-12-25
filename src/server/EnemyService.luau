-- Spawns enemies and moves them along the path.
-- Enemies are plain models we move ourselves (no Humanoid), which keeps
-- the game fast even with lots of goblins.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Memes = require(ReplicatedStorage.Shared.Memes)
local Effects = require(script.Parent.Effects)
local Sound = require(script.Parent.Sound)
local Clock = require(script.Parent.Clock)
local ArtService = require(script.Parent.ArtService)
local Ground = require(ReplicatedStorage.Shared.Ground)
local Twists = require(ReplicatedStorage.Shared.Twists)

-- the Blender goblin, scaled to a goblin's size and painted in its colour.
-- Returns the skin parts (for hit flashes) or nil when the model isn't loaded.
local SKIN_MARKER = "c_0_255_0"
local LOOK_SCALE = 1.35 -- monsters are drawn this much bigger than their hit size (see goblinMesh)
-- the enemy each image-to-3D model was painted as: it keeps the model's own colours, its variants get a tint
local PLAIN_KIND = { Goblin = true, ["Ember Imp"] = true, ["Obsidian Knight"] = true, ["Magma Slime"] = true, Shade = true }
local TURNED = { enemy_slime = 14 }
local function goblinMesh(model, body, stats)
	-- a rigged version (bones, art/blender/rig_monster.py) wins once it has loaded; the solid one stays the fallback
	local base = stats.Model or ("enemy_" .. string.lower(stats.Look or "Goblin"))
	-- (a raid boss's own model, once uploaded; until then the model it was cloned from: Config raidBoss)
	local own = stats.OwnModel
	local template = own and (ArtService.Model(own .. "_rigged") or ArtService.Model(own)) or nil
	local ownLook = template ~= nil -- (its own painted model keeps its colours: the Raid Seal's stone was tinted gold)
	template = template or ArtService.Model(base .. "_rigged") or ArtService.Model(base)
	if not template then
		return nil
	end
	local s = stats.Size
	local look = template:Clone()
	look.Name = "Look"
	local _, size = look:GetBoundingBox()
	-- drawn 1.35x the hit size: from the top-down run camera on a phone the goblins were specks (cycle 6 film);
	-- hits, health and speed stay as they were
	look:ScaleTo(look:GetScale() * (s * 1.95 * LOOK_SCALE) / size.Y)
	-- the slime's face sits 14 degrees to one side of its model's front (measured 2026-12-25): it looked past the road
	local turned = TURNED[base]
	if turned then
		look:PivotTo(look:GetPivot() * CFrame.Angles(0, math.rad(turned), 0))
	end
	local box, newSize = look:GetBoundingBox()
	local bottom = box.Position - Vector3.new(0, newSize.Y / 2, 0)
	-- the feet: the body rides s * 0.74 over the ground (see the walk in Start), so the model's bottom goes there
	look:PivotTo(look:GetPivot() + ((body.Position - Vector3.new(0, s * 0.74, 0)) - bottom))
	model:SetAttribute("FootHalfWidth", newSize.X / 2)
	model:SetAttribute("FootHalfDepth", newSize.Z / 2)
	local skin = {}
	for _, part in look:GetChildren() do
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		if part.Name == SKIN_MARKER then
			part.Color = stats.Color
			table.insert(skin, part)
		elseif part.Name == "Body" and not template:FindFirstChild(SKIN_MARKER) then
			-- an image-to-3D model has its colours painted in: the plain kind keeps them, the variants
			-- (Runner, Brute, Loot Goblin...) get a tint of their own colour over the whole model
			local plain = stats.Model ~= nil or ownLook or PLAIN_KIND[stats.BaseName or stats.DisplayName or "Goblin"] -- the one the model was painted as
			part.Color = plain and Color3.new(1, 1, 1) or Color3.new(1, 1, 1):Lerp(stats.Color, 0.55)
			skin.painted = skin.painted or {}
			skin.painted[part] = part.Color -- its own tint, to come back to after freeze / burn colours
		end
	end
	look.Parent = model
	-- a skinned model with the rig's bones (art/blender/rig_monster.py): its walk, attack, hits and fall are played
	-- by MonsterAnim on every computer, so the whole-model waddle and the topple below stay off for it
	if look:FindFirstChildWhichIsA("Bone", true) then
		model:SetAttribute("Rigged", true)
		-- how many bones the rig has: a player's computer can see the model before all of them have arrived, and
		-- MonsterAnim waits for the whole rig (live v67: a goblin read without its feet errored every frame)
		local n = 0
		for _, d in look:GetDescendants() do
			if d:IsA("Bone") then
				n += 1
			end
		end
		model:SetAttribute("BoneCount", n)
	end
	return skin
end

local EnemyService = {}

-- every enemy on the map (see Spawn for what each one holds)
local active = {}

-- set by GameService
EnemyService.OnKilled = function(_enemy, _player) end
-- set by TowerService: a tower landed the killing hit (tower = its record: owner, type), for tower mastery
EnemyService.OnTowerKill = function(_enemy, _tower) end
EnemyService.OnLeaked = function(_enemy) end

-- every road of the map (Config.Paths; most maps have one): its points, how far along it each corner is, its
-- length and the ground along it. An enemy walks one road (e.route) and e.distance counts studs along that road.
local routes = {}

-- call after Config.SetMap, so enemies follow the new map's roads
function EnemyService.SetPath()
	routes = {}
	for r, pts in Config.Paths or { Config.Path } do
		local corners, length = { 0 }, 0
		for i = 2, #pts do
			length += (pts[i] - pts[i - 1]).Magnitude
			corners[i] = length
		end
		routes[r] = { points = pts, corners = corners, length = length, profile = {} }
	end
end
EnemyService.SetPath()

local function routeOf(r)
	return routes[r or 1] or routes[1]
end

-- where an enemy would stand on flat ground after walking `distance` studs of road `r`, and which way it faces
local function flatAt(distance, r)
	local route = routeOf(r)
	local pts, corners = route.points, route.corners
	for i = 2, #pts do
		if distance <= corners[i] then
			local a, b = pts[i - 1], pts[i]
			local t = (distance - corners[i - 1]) / (corners[i] - corners[i - 1])
			return a:Lerp(b, t), (b - a).Unit
		end
	end
	return pts[#pts], (pts[#pts] - pts[#pts - 1]).Unit
end

-- the ground along each road, sampled every 2 studs once the map's terrain is built (SampleGround)
local STEP = 2
function EnemyService.SampleGround()
	for r, route in routes do
		route.profile = {}
		for d = 0, route.length + STEP, STEP do
			local p = flatAt(d, r)
			route.profile[#route.profile + 1] = (Ground.At(p.X, p.Z))
		end
	end
end

local function groundAt(distance, r)
	local profile = routeOf(r).profile
	if #profile == 0 then
		return 0
	end
	local f = math.clamp(distance / STEP, 0, #profile - 1)
	local i = math.floor(f)
	local a, b = profile[i + 1], profile[math.min(i + 2, #profile)]
	return a + (b - a) * (f - i)
end

-- where an enemy stands (on the real ground) after walking `distance` studs of road `r`, and which way it faces
local function positionAt(distance, r)
	local pos, dir = flatAt(distance, r)
	return Vector3.new(pos.X, groundAt(distance, r), pos.Z), dir
end

-- the path for other services (RescueService, RaidService): a road's length, a point on the real ground at a
-- distance along it, and how far along it a corner is (r = the road, Config.Paths; road 1 when left out)
function EnemyService.PathLength(r)
	return routeOf(r).length
end
function EnemyService.PathPoint(distance, r)
	return (positionAt(distance, r))
end
function EnemyService.CornerDistance(index, r)
	local corners = routeOf(r).corners
	return corners[math.clamp(index, 1, #corners)] or 0
end
-- how many roads this map has
function EnemyService.RoadCount()
	return #routes
end
-- studs an enemy still has to walk to the portal (on every road the same measure, so "furthest along" compares
-- enemies on different roads fairly)
function EnemyService.Left(e)
	return routeOf(e.route).length - e.distance
end

local function newPart(model, props)
	local p = Instance.new(props.ClassName or "Part")
	props.ClassName = nil
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	for k, v in props do
		p[k] = v
	end
	p.Parent = model
	return p
end

-- health bar (and the name for bosses) over the head. Returns the fill bar.
function EnemyService.HealthBar(model, head, stats)
	local s = stats.Size
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthBar"
	gui.Size = stats.Boss and UDim2.fromOffset(180, 30) or UDim2.fromOffset(50, 6)
	gui.StudsOffset = Vector3.new(0, s * (0.9 + (LOOK_SCALE - 1) * 1.6), 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 150
	gui.Adornee = head
	-- small bars only once a monster is hurt (EnemyService.Damage shows it); bosses always show theirs, and an
	-- Elite its gold one (so a phone player sees which one is tougher before it is hit)
	gui.Enabled = stats.Boss == true or stats.Elite == true
	gui.Parent = model
	local back = Instance.new("Frame")
	back.Size = stats.Boss and UDim2.new(1, 0, 0, 14) or UDim2.fromScale(1, 1)
	back.Position = stats.Boss and UDim2.fromOffset(0, 16) or UDim2.new()
	back.BackgroundColor3 = Color3.fromRGB(30, 20, 20)
	back.BorderSizePixel = 0
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = stats.Boss and Color3.fromRGB(200, 60, 255)
		or stats.Loot and Color3.fromRGB(255, 210, 60)
		or stats.Elite and Config.Elite.BarColor
		or Color3.fromRGB(80, 220, 80)
	fill.BorderSizePixel = 0
	fill.Parent = back
	if stats.Boss then
		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, 0, 0, 16)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamBlack
		title.TextScaled = true
		title.TextColor3 = Color3.fromRGB(255, 220, 90)
		title.TextStrokeTransparency = 0.3
		title.Text = stats.DisplayName
		title.Parent = gui
	end

	return fill
end

-- builds a goblin out of blocks. Big ones get a club, the king a crown,
-- the Loot Goblin a big bag of gems.
local function makeGoblin(name, stats)
	local s = stats.Size
	local model = Instance.new("Model")
	model.Name = name

	local look = stats.Look or "Goblin"
	-- the painted Blender model, when it has loaded (every look has one); the block looks below are the fallback
	if ArtService.Model(stats.Model or ("enemy_" .. string.lower(look))) then
		local body = newPart(model, { Name = "Body", Size = Vector3.new(s, s, s * 0.8), Transparency = 1 })
		model.PrimaryPart = body
		local head = newPart(model, { Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.one * s * 0.7, Transparency = 1,
			CFrame = body.CFrame * CFrame.new(0, s * 0.8, 0) })
		local ok, skin = pcall(goblinMesh, model, body, stats)
		if ok and skin then
			model:SetAttribute("Mesh", true)
			if stats.Boss then
				-- a glow, so the boss stands out in a crowd. A boss with its own painted model wears its own crown;
				-- only one without gets the floating golden one, above the head of the bigger drawn look.
				-- (2026-11-23, Lemp: "yellow bars in front of the bosses face": the six crown bars were placed for the
				-- old size and sat across the eyes since monsters are drawn 1.35x.)
				if not stats.Model then
					for i = 0, 5 do
						local angle = i / 6 * math.pi * 2
						newPart(model, { Name = "Crown", Size = Vector3.new(s * 0.1, s * 0.28, s * 0.1), Color = Color3.fromRGB(255, 205, 60),
							Material = Enum.Material.Neon,
							CFrame = head.CFrame * CFrame.new(math.cos(angle) * s * 0.24, s * (0.62 + (LOOK_SCALE - 1) * 1.6),
								math.sin(angle) * s * 0.24) })
					end
				end
				local light = Instance.new("PointLight")
				light.Color = stats.Color
				light.Range = s * 3
				light.Brightness = 1.5
				light.Parent = body
			end
			return model, EnemyService.HealthBar(model, head, stats), head, skin
		end
		model:ClearAllChildren()
	end
	if look == "Shade" then
		local body = newPart(model, { Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.one * s, Color = stats.Color,
			Material = Enum.Material.Neon, Transparency = 0.35 })
		model.PrimaryPart = body
		local head = newPart(model, { Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.one * s * 0.55, Color = stats.Color,
			Transparency = 0.2, CFrame = body.CFrame * CFrame.new(0, s * 0.35, -s * 0.1) })
		for side = -1, 1, 2 do
			newPart(model, { Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.one * s * 0.16, Color = Color3.fromRGB(180, 120, 255),
				Material = Enum.Material.Neon, CFrame = body.CFrame * CFrame.new(side * s * 0.16, s * 0.35, -s * 0.38) })
		end
		newPart(model, { Name = "Tail", ClassName = "WedgePart", Size = Vector3.new(s * 0.3, s * 0.5, s * 0.9), Color = stats.Color,
			Material = Enum.Material.Neon, Transparency = 0.5, CFrame = body.CFrame * CFrame.new(0, -s * 0.2, s * 0.6) })
		if stats.Boss then
			for i = 0, 4 do
				local angle = i / 5 * math.pi * 2
				newPart(model, { Name = "Crown", Size = Vector3.new(s * 0.1, s * 0.3, s * 0.1), Color = Color3.fromRGB(200, 140, 255),
					Material = Enum.Material.Neon, CFrame = head.CFrame * CFrame.new(math.cos(angle) * s * 0.2, s * 0.35, math.sin(angle) * s * 0.2) })
			end
		end
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(160, 100, 255)
		light.Range = s * 3
		light.Parent = body
		return model, EnemyService.HealthBar(model, head, stats), head
	end
	if look == "Slime" then
		-- a wobbly blob with two eyes
		local body = newPart(model, { Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.new(s, s, s), Color = stats.Color,
			Material = Enum.Material.Neon, Transparency = 0.15 })
		model.PrimaryPart = body
		local head = newPart(model, { Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.one * s * 0.5, Color = stats.Color,
			Material = Enum.Material.Neon, CFrame = body.CFrame * CFrame.new(0, s * 0.35, 0) })
		for side = -1, 1, 2 do
			newPart(model, { Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.one * s * 0.18, Color = Color3.new(0, 0, 0),
				CFrame = body.CFrame * CFrame.new(side * s * 0.18, s * 0.15, -s * 0.42) })
		end
		return model, EnemyService.HealthBar(model, head, stats), head
	end
	local body = newPart(model, { Name = "Body", Size = Vector3.new(s, s, s * 0.8), Color = stats.Color,
		Material = look == "Golem" and Enum.Material.Basalt or look == "Knight" and Enum.Material.Metal or Enum.Material.Plastic })
	model.PrimaryPart = body
	local head = newPart(model, {
		Name = "Head",
		Shape = look == "Knight" and Enum.PartType.Block or Enum.PartType.Ball,
		Size = Vector3.one * s * 0.7,
		Color = stats.Color,
		CFrame = body.CFrame * CFrame.new(0, s * 0.8, 0),
	})
	local skin = nil
	do -- every enemy type has a painted Blender model (the block look is only the fallback while it loads)
		local ok, result = pcall(goblinMesh, model, body, stats)
		if ok then
			skin = result
		else
			warn("Art: goblin mesh failed: " .. tostring(result))
		end
	end
	if skin then
		body.Transparency = 1
		head.Transparency = 1
		model:SetAttribute("Mesh", true)
	end
	for side = -1, 1, 2 do
		if skin then
			break -- the mesh already has ears, eyes and legs
		end
		if look == "Imp" then
			newPart(model, { -- little horn
				Name = "Horn",
				Size = Vector3.new(s * 0.12, s * 0.35, s * 0.12),
				Color = Color3.fromRGB(40, 30, 30),
				CFrame = head.CFrame * CFrame.new(side * s * 0.2, s * 0.38, 0) * CFrame.Angles(0, 0, side * math.rad(-20)),
			})
		elseif look == "Knight" then
			newPart(model, { -- shoulder plate
				Name = "Shoulder",
				Size = Vector3.new(s * 0.4, s * 0.2, s * 0.6),
				Color = Color3.fromRGB(120, 110, 130),
				Material = Enum.Material.Metal,
				CFrame = body.CFrame * CFrame.new(side * s * 0.6, s * 0.45, 0),
			})
		elseif look == "Golem" then
			newPart(model, { -- huge rock fist
				Name = "Fist",
				Size = Vector3.one * s * 0.45,
				Color = stats.Color,
				Material = Enum.Material.Basalt,
				CFrame = body.CFrame * CFrame.new(side * s * 0.75, -s * 0.1, -s * 0.2),
			})
		else
			newPart(model, { -- pointy ear
				ClassName = "WedgePart",
				Name = "Ear",
				Size = Vector3.new(0.3, s * 0.3, s * 0.4),
				Color = stats.Color,
				CFrame = head.CFrame * CFrame.new(side * s * 0.4, s * 0.1, 0) * CFrame.Angles(0, 0, side * math.rad(-30)),
			})
		end
		newPart(model, { -- red eye
			Name = "Eye",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * s * 0.15,
			Color = (look == "Golem" or look == "Imp") and Color3.fromRGB(255, 200, 40) or Color3.fromRGB(255, 40, 40),
			Material = Enum.Material.Neon,
			CFrame = head.CFrame * CFrame.new(side * s * 0.15, s * 0.05, -s * 0.36),
		})
		newPart(model, { -- leg
			Name = "Leg",
			Size = Vector3.new(s * 0.3, s * 0.4, s * 0.3),
			Color = Color3.fromRGB(70, 50, 35),
			CFrame = body.CFrame * CFrame.new(side * s * 0.25, -s * 0.6, 0),
		})
	end
	-- a big goofy nose
	newPart(model, {
		Transparency = skin and 1 or 0,
		Name = "Nose",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * s * 0.2,
		Color = stats.Color:Lerp(Color3.new(0, 0, 0), 0.25),
		CFrame = head.CFrame * CFrame.new(0, -s * 0.08, -s * 0.36),
	})
	if look == "Golem" then
		-- glowing lava cracks
		newPart(model, { Name = "Core", Shape = Enum.PartType.Ball, Size = Vector3.one * s * 0.45, Color = Color3.fromRGB(255, 120, 30),
			Material = Enum.Material.Neon, CFrame = body.CFrame * CFrame.new(0, 0, -s * 0.3) })
		Instance.new("Fire", body).Size = s
	elseif look == "Knight" then
		newPart(model, { Name = "Visor", Size = Vector3.new(s * 0.5, s * 0.08, 0.2), Color = Color3.fromRGB(255, 120, 40),
			Material = Enum.Material.Neon, CFrame = head.CFrame * CFrame.new(0, s * 0.05, -s * 0.36) })
		newPart(model, { Name = "Shield", Size = Vector3.new(0.3, s * 0.8, s * 0.6), Color = Color3.fromRGB(110, 100, 120),
			Material = Enum.Material.Metal, CFrame = body.CFrame * CFrame.new(-s * 0.65, 0, -s * 0.2) })
	elseif look == "Imp" then
		Instance.new("Fire", head).Size = s * 0.8
	elseif s >= 4 then
		newPart(model, { -- club
			Name = "Club",
			Size = Vector3.new(s * 0.25, s * 0.25, s * 1.1),
			Color = Color3.fromRGB(100, 70, 40),
			Material = Enum.Material.Wood,
			CFrame = body.CFrame * CFrame.new(s * 0.7, s * 0.1, -s * 0.3) * CFrame.Angles(math.rad(30), 0, 0),
		})
	end
	if stats.Loot then
		local bag = newPart(model, {
			Name = "Bag",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * s * 1.1,
			Color = Color3.fromRGB(140, 100, 60),
			Material = Enum.Material.Fabric,
			CFrame = body.CFrame * CFrame.new(0, s * 0.3, s * 0.7),
		})
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromRGB(120, 230, 255)
		sparkles.Parent = bag
	end
	if stats.Boss then
		for i = 0, 4 do -- crown spikes
			local angle = i / 5 * math.pi * 2
			newPart(model, {
				Name = "Crown",
				Size = Vector3.new(s * 0.12, s * 0.25, s * 0.12),
				Color = Color3.fromRGB(255, 200, 40),
				Material = Enum.Material.Neon,
				CFrame = head.CFrame * CFrame.new(math.cos(angle) * s * 0.25, s * 0.38, math.sin(angle) * s * 0.25),
			})
		end
		-- a cape
		newPart(model, {
			Name = "Cape",
			Size = Vector3.new(s * 0.9, s * 1.1, 0.2),
			Color = Color3.fromRGB(170, 30, 50),
			Material = Enum.Material.Fabric,
			CFrame = body.CFrame * CFrame.new(0, -s * 0.05, s * 0.45),
		})
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(200, 120, 255)
		light.Range = 20
		light.Parent = body
	end

	return model, EnemyService.HealthBar(model, head, stats), head, skin
end

-- mods (optional, harder difficulties: shared/Twists): { Elite = true, Affixes = { ... } } turn this one Elite and
-- give it the Mythic tier's affixes (its own copy of the stats)
-- route = which road it walks (Config.Paths; road 1 when left out). (A number in mods' place is taken as the route.)
function EnemyService.Spawn(name, healthMultiplier, startDistance, mods, route)
	if type(mods) == "number" then
		mods, route = nil, mods
	end
	local stats, twistHealth = Twists.Stats(name, mods)
	healthMultiplier = (healthMultiplier or 1) * twistHealth
	local model, fill, head, skin = makeGoblin(name, stats)
	-- a soft dark blob under the feet: separates the monster from the grass on a phone even with shadows off
	-- (no Highlight outlines: they crash weak phones, 6A)
	local blob = newPart(model, { Name = "Blob", Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.1, stats.Size * 1.5 * LOOK_SCALE, stats.Size * 1.5 * LOOK_SCALE),
		CFrame = model:GetPivot() * CFrame.new(0, -stats.Size * 0.74 + 0.07, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = Color3.fromRGB(25, 30, 20), Material = Enum.Material.SmoothPlastic, Transparency = 0.55, CastShadow = false })
	blob.CanQuery = false
	-- a flyer rides Config.Flying.Height over the road: no blob on its feet up there
	local lift = stats.Flying and Config.Flying.Height or 0
	if stats.Flying then
		blob.Transparency = 1
	end
	local hp = math.floor(stats.Health * (healthMultiplier or 1))
	model:SetAttribute("Health", hp)
	model:SetAttribute("MaxHealth", hp)
	route = routes[route or 1] and route or 1
	model:PivotTo(CFrame.new(positionAt(startDistance or 0, route) + Vector3.new(0, stats.Size * 0.74 + Ground.Feet + lift, 0)))
	model.Parent = workspace:FindFirstChild("Enemies") or workspace
	local enemy = {
		name = name,
		model = model,
		fill = fill,
		head = head,
		skin = skin,
		stats = stats,
		health = hp,
		maxHealth = hp,
		distance = startDistance or 0,
		route = route,
		healthMultiplier = healthMultiplier or 1,
		position = routeOf(route).points[1],
		slowUntil = 0,
		slowFactor = 1,
		frozenUntil = 0,
		burnUntil = 0,
		burnDps = 0,
		burnPlayer = nil, -- who lit the burn (a pet's or hero's), so a burn kill counts for them
		flashUntil = 0,
		saidHurt = false,
		nextQuote = Clock.now + 3,
		dead = false,
		rigged = model:GetAttribute("Rigged") == true,
		lift = lift, -- studs over the road (flyers)
		liftBase = lift, -- where it flies when nothing holds it down (EnemyService.PullDown)
		spawnedAt = Clock.now,
	}
	table.insert(active, enemy)
	if stats.Veil then
		-- Veiled: see-through until a Hex Lantern's light (or a hero's hit) shows it (Config.Veil)
		enemy.veilParts = {}
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				enemy.veilParts[d] = d.Transparency
			end
		end
		enemy.shown = true
		EnemyService.SetShown(enemy, false)
	end

	if stats.Boss then
		Effects.Bubble(head, Memes.Pick(Memes.Boss), Color3.fromRGB(120, 20, 120), 3)
	elseif stats.Loot then
		Effects.Bubble(head, Memes.Pick(Memes.Loot), Color3.fromRGB(150, 110, 0))
	elseif math.random() < 0.18 then
		Effects.Bubble(head, Memes.Pick(Memes.Spawn))
	end
	return enemy
end

local function kill(enemy, player, tower)
	if enemy.dead then
		return
	end
	enemy.dead = true
	if tower and not player then
		-- (a mastery problem must never stop a goblin from dying)
		local ok, err = pcall(EnemyService.OnTowerKill, enemy, tower)
		if not ok then
			warn("tower mastery:", err)
		end
	end
	local center = enemy.position + Vector3.new(0, enemy.stats.Size / 2, 0)
	Effects.Burst(center, enemy.stats.Size * 1.2, enemy.stats.Color, 0.3)
	if enemy.stats.Ward then
		-- the Queen's anchor: no payout, BossService frees the defender it held
		Sound.Play("GoblinDie", center)
		EnemyService.OnWardBroken(enemy, player)
		return
	end
	if enemy.stats.Boss then
		Effects.Burst(center, 30, Color3.fromRGB(255, 220, 90), 1.2, 0.2)
		Sound.Play("BossDie", center)
		Sound.Play("Explosion", center)
	else
		Sound.Play("GoblinDie", center)
	end
	EnemyService.OnKilled(enemy, player)
	-- Spore Cloud (Venom Bloom branch): a poisoned monster that dies poisons what stands near it
	local spread = enemy.poisonSpread
	if spread and enemy.poisonUntil and Clock.now < enemy.poisonUntil then
		local caught = 0
		for _, other in EnemyService.InRange(enemy.position, spread.Radius) do
			if other ~= enemy and not other.dead and not other.stats.Ward then
				caught += 1
				for _ = 1, spread.Stacks do
					EnemyService.Poison(other, enemy.poisonDps, enemy.poisonTime or 5, enemy.poisonMax or spread.Stacks, enemy.poisonBy, enemy.rotted, spread)
				end
			end
		end
		if caught > 0 then
			Effects.Ring(enemy.position + Vector3.new(0, 0.3, 0), spread.Radius, Color3.fromRGB(150, 220, 70), 0.4)
		end
	end
	-- slimes split into smaller slimes
	local split = enemy.stats.SplitInto
	if split and Config.Enemies[split] then
		for i = 1, enemy.stats.SplitCount or 2 do
			local bit = EnemyService.Spawn(split, enemy.healthMultiplier, math.max(0, enemy.distance - i * 2), nil, enemy.route)
			bit.position = enemy.position
		end
	end
end

-- player is optional: who hit it (the hero), for xp.
-- showNumber shows a floating damage number.
-- from is optional: where the blow came from (the hero, the tower, the blast), so a rigged monster rocks away from it
-- tower is optional: the tower record that hit it (TowerService), so a killing hit counts for its mastery.
-- owner is optional: the hero whose own tool hit it (the Engineer's turret): counts as that hero's hit on a Captain.
function EnemyService.Damage(enemy, amount, player, showNumber, crit, from, tower, owner)
	if enemy.dead then
		return
	end
	-- a Goblin Captain (GameService, Config.Captain): the defenders barely scratch it, heroes do full damage, and every
	-- hero who hit it is remembered for a Boon
	if enemy.captain then
		local hero = player or owner
		if hero then
			enemy.captain[hero] = true
		elseif amount > 0 then
			amount *= Config.Captain.TowerShare
		end
	end
	-- the Shadow Queen's anchor (BossService) counts hero hits, not damage; the defenders can't hit it
	if enemy.stats.Ward then
		if not player or amount < 1 then
			return
		end
		amount = 1
	end
	-- the raid boss behind its Seals' shield (RaidService): nothing gets through; a heroes' hit says why, now and then
	if enemy.shielded then
		if player and amount >= 1 and Clock.now >= (enemy.shieldSaidAt or 0) then
			enemy.shieldSaidAt = Clock.now + 1.5
			Effects.Text(enemy.position + Vector3.new(0, enemy.stats.Size * 1.4, 0), "Shielded: break the Seals",
				Color3.fromRGB(255, 220, 150), 0.9)
		end
		return
	end
	-- armor takes a flat bite out of every hit (but never more than 75%)
	local armor = enemy.stats.Armor
	if enemy.crackedUntil and Clock.now < enemy.crackedUntil then
		armor = nil -- cracked by the King's Cleaver: full damage from everyone for a moment
	end
	if enemy.openUntil and Clock.now < enemy.openUntil then
		armor = nil -- the Molten Golem's core is open (BossService)
	end
	if tower and tower.ignoreArmor then
		armor = nil -- a defender whose hits ignore armor (Config ArmorPierce: Boulder Catapult, Ballista Piercer, Iron Caltrops)
	end
	if enemy.rotted and enemy.poisonUntil and Clock.now < enemy.poisonUntil then
		armor = nil -- poisoned by a Venom Bloom on its Rot branch: no armor while the poison lasts
	end
	-- marked by the Nightglass Blades: more damage from the defenders (no player) for a moment
	if not player and enemy.markedUntil and Clock.now < enemy.markedUntil then
		amount *= 1 + (enemy.markBonus or 0)
	end
	if armor and amount >= 1 then
		amount = math.max(amount - armor, amount * 0.25)
	end
	-- in a Hex Lantern's light: more damage from everyone
	if enemy.hex and enemy.hex > 1 then
		amount *= enemy.hex
	end
	-- a hero's hit shows a Veiled monster to everyone for a moment
	if player and enemy.veilParts then
		enemy.shownUntil = Clock.now + Config.Veil.HitShow
	end
	-- a boss that staggered out of a broken charge takes more damage for a moment (BossService)
	if enemy.weakUntil and Clock.now < enemy.weakUntil then
		amount *= enemy.weakMult or 1.5
	end
	-- heroes hitting a boss during its charge wind-up: enough hits break the charge
	local charging = enemy.charging
	if charging and player and amount >= 1 then
		charging.hits += 1
		if charging.hits >= enemy.stats.Charge.BreakHits then
			enemy.charging = nil
			enemy.weakUntil = Clock.now + enemy.stats.Charge.WeakTime
			enemy.weakMult = enemy.stats.Charge.Weak
			enemy.knockLeft = (enemy.knockLeft or 0) + enemy.stats.Charge.Knock
			enemy.hitStopUntil = math.max(enemy.hitStopUntil or 0, Clock.now + 0.6)
			enemy.nextCharge = Clock.now + enemy.stats.Charge.Every
			enemy.nextSlam = math.max(enemy.nextSlam or 0, enemy.weakUntil + 1) -- the opening stays safe
			EnemyService.OnChargeEnd(enemy, charging.target, true, player)
		end
	end
	-- a pet's Mark (PetMoves): the next real hit is a sure crit, and the mark goes away
	if enemy.petMark and amount >= 1 then
		if not crit then
			amount *= 2
			crit = true
		end
		showNumber = true
		enemy.petMark:Destroy()
		enemy.petMark = nil
	end
	-- the raid boss stops at its next Seal mark (RaidService raises the shield there): no hit skips past it
	if enemy.shieldFloor and enemy.health - amount < enemy.shieldFloor then
		amount = math.max(0, enemy.health - enemy.shieldFloor)
	end
	enemy.health -= amount
	if amount > 0 then
		enemy.lastHitAt = Clock.now -- (Mythic Regrowth heals only a monster nobody is hitting)
	end
	enemy.model:SetAttribute("Health", enemy.health)
	enemy.fill.Size = UDim2.fromScale(math.max(enemy.health / enemy.maxHealth, 0), 1)
	local bar = enemy.model:FindFirstChild("HealthBar")
	if bar and not bar.Enabled then
		bar.Enabled = true
	end
	if amount >= 1 then
		enemy.flashUntil = Clock.now + 0.08 -- quick white flash
		if enemy.rigged then
			if from then
				enemy.model:SetAttribute("HitFromX", from.X)
				enemy.model:SetAttribute("HitFromZ", from.Z)
			end
			enemy.model:SetAttribute("HitAt", workspace:GetServerTimeNow()) -- MonsterAnim rocks it back, away from "from"
		end
	end
	if showNumber then
		local big = amount >= 60 or crit
		local color = crit and Color3.fromRGB(255, 230, 60) or big and Color3.fromRGB(255, 120, 60) or Color3.fromRGB(255, 255, 255)
		Effects.Text(enemy.position + Vector3.new(math.random() * 2 - 1, enemy.stats.Size * 1.3, 0),
			(crit and "CRIT " or "") .. tostring(math.floor(amount)), color, big and 1.4 or 0.8)
	end
	if enemy.stats.Dummy and enemy.health <= 0 then
		enemy.health = enemy.maxHealth -- the training knight never falls
		enemy.model:SetAttribute("Health", enemy.health)
		enemy.fill.Size = UDim2.fromScale(1, 1)
	end
	if enemy.health <= 0 then
		kill(enemy, player, tower)
	elseif not enemy.saidHurt and enemy.health < enemy.maxHealth * 0.35 then
		enemy.saidHurt = true
		if math.random() < 0.25 and not enemy.stats.Boss then
			Effects.Bubble(enemy.head, Memes.Pick(Memes.Hurt), Color3.fromRGB(160, 30, 30), 1.8)
		end
	end
end

-- the enemy is hitting something (a hero in its way; the barricade branch: the barricade it bashes): MonsterAnim
-- plays the attack while this is on. Written only when it changes.
function EnemyService.SetBashing(enemy, on)
	on = on == true
	if (enemy.bashingShown or false) ~= on then
		enemy.bashingShown = on
		enemy.model:SetAttribute("Bashing", on)
	end
end

-- its row in the pile at a wall (the barricade branch sets e.pileRow: 0 = the front row, nil when not at a wall):
-- MonsterAnim lets the rows behind reach over the ones in front. Written only when it changes.
function EnemyService.SetPileRow(enemy, row)
	if enemy.pileRowShown ~= row then
		enemy.pileRowShown = row
		enemy.model:SetAttribute("PileRow", row)
	end
end

-- pushes an enemy back along the path, eased (Config.Knockback). Tower defense rule (Lemp 2026-12-01: a hero at the
-- entrance spamming the sword kept monsters out for good): every push makes the next one weaker (Resist), the monster
-- shrugs that off again over a few seconds, bosses are never pushed by heroes or pets, and a monster walks again
-- while the last bit of a push is still settling. Hero hits slow the path, the defenders hold it.
function EnemyService.Knockback(enemy, studs, cap)
	if enemy.dead or not studs or studs <= 0 or enemy.stats.Boss then
		return
	end
	local rules = Config.Knockback
	local now = Clock.now
	local resist = math.max(0, (enemy.knockResist or 0) - (now - (enemy.knockAt or now)) * rules.RecoverPerSecond)
	studs *= 1 - resist
	enemy.knockResist = math.min(1, resist + rules.ResistPerPush)
	enemy.knockAt = now
	-- (cap: a Gale Totem's gust may push further than a hero's hits ever add up to)
	enemy.knockLeft = math.min(cap or rules.MaxStuds, (enemy.knockLeft or 0) + studs)
end

-- a tiny freeze on heavy hits so they feel solid; never back to back (fast weapons can't chain it into a wall)
function EnemyService.HitStop(enemy, seconds)
	local now = Clock.now
	if now < (enemy.hitStopUntil or 0) + Config.Knockback.HitStopGap then
		return
	end
	enemy.hitStopUntil = now + (seconds or 0.07)
end

-- one frame of push and hit-stop: moves the enemy back and returns the walk speed it may still use (the AutoTest
-- runs this same step for KnockbackHold)
function EnemyService.KnockStep(e, dt, speed, now)
	if e.knockLeft and e.knockLeft > 0.01 then
		-- knockback: ease backwards (1 - exp(-k*dt), about 0.28 s to settle)
		local move = e.knockLeft * (1 - math.exp(-12 * dt))
		e.knockLeft -= move
		e.distance = math.max(0, e.distance - move)
		if e.knockLeft > Config.Knockback.WalkBelow then
			speed = 0
		end
	end
	if now < (e.hitStopUntil or 0) then
		speed = 0
	end
	return speed
end

-- set by GameService: a boss slam hits heroes and stuns defenders near it
EnemyService.OnBossSlam = function(_position, _radius) end
-- set by BossService: a boss's charge at a defender (stats.Charge): who it aims at, the tell, and the end of it
EnemyService.PickChargeTarget = function(_enemy, _range) return nil end
EnemyService.OnChargeTell = function(_enemy, _target, _seconds) end
EnemyService.OnChargeEnd = function(_enemy, _target, _broken, _by) end
-- set by BossService: the Molten Golem's and the Shadow Queen's jobs, run every frame for every boss. Returns how
-- fast the boss walks now (1 = normal, 0 = stands still).
EnemyService.BossJobs = function(_enemy, _now) return 1 end
EnemyService.OnWardBroken = function(_ward, _by) end

function EnemyService.Slow(enemy, factor, seconds)
	local now = Clock.now
	if factor <= enemy.slowFactor or now > enemy.slowUntil then
		enemy.slowFactor = factor
	end
	enemy.slowUntil = math.max(enemy.slowUntil, now + seconds)
end

function EnemyService.Freeze(enemy, seconds)
	enemy.frozenUntil = math.max(enemy.frozenUntil, Clock.now + seconds)
end

-- is it in the air right now? (a flyer that no Gale Totem holds down)
function EnemyService.Flies(enemy)
	return enemy.stats.Flying ~= nil and enemy.stats.Flying ~= false
		and not (enemy.groundedUntil ~= nil and Clock.now < enemy.groundedUntil)
end

-- a Gale Totem pulls a flyer down (Config.Towers.GaleTotem): for `seconds` it hangs just over the road
-- (Config.Grounded.Height) and the ground-only defenders may hit it. Returns true when it was up in the air until now
function EnemyService.PullDown(enemy, seconds)
	if enemy.dead or not enemy.stats.Flying then
		return false
	end
	local wasUp = EnemyService.Flies(enemy)
	enemy.groundedUntil = math.max(enemy.groundedUntil or 0, Clock.now + seconds)
	return wasUp
end

-- a Guard Post's guard holds it (Config.Towers.GuardPost): it stands still for `seconds`. Never a boss, never a
-- flyer in the air; returns whether it is held now
function EnemyService.Hold(enemy, seconds)
	if enemy.dead or enemy.stats.Boss or enemy.stats.Dummy or enemy.stats.Ward or EnemyService.Flies(enemy) then
		return false
	end
	enemy.heldUntil = Clock.now + seconds
	return true
end

function EnemyService.Release(enemy)
	enemy.heldUntil = nil
end

-- player: whose pet or hero lit it (nil for a tower: it keeps an earlier owner, so a pet's or hero's burn still counts)
-- tower: the tower record that lit it (TowerService), so a burn kill no player owns counts for that tower's mastery
function EnemyService.Burn(enemy, dps, seconds, player, tower)
	if enemy.stats.FireImmune then
		return
	end
	enemy.burnBy = tower or enemy.burnBy
	enemy.burnDps = math.max(enemy.burnDps, dps)
	enemy.burnUntil = math.max(enemy.burnUntil, Clock.now + seconds)
	enemy.burnPlayer = player or enemy.burnPlayer
end

-- Shatter (Frost Crystal branch): the monster takes `bonus` more damage from defenders for a while. It shares the
-- Nightglass Blades' mark (the bigger bonus counts).
function EnemyService.Brittle(enemy, bonus, seconds)
	local now = Clock.now
	if not enemy.markedUntil or now >= enemy.markedUntil or bonus >= (enemy.markBonus or 0) then
		enemy.markBonus = bonus
	end
	enemy.markedUntil = math.max(enemy.markedUntil or 0, now + seconds)
end

-- Poison (the Venom Bloom): each call adds a stack, up to maxStacks; every stack eats `dps` a second until `seconds`
-- after the last hit. Ticks are small, so armor never bites them (like a burn); bosses take Config.PoisonBossShare.
-- rot = true: no armor while poisoned. spread = { Radius, Stacks }: on death its neighbours are poisoned too.
function EnemyService.Poison(enemy, dps, seconds, maxStacks, tower, rot, spread)
	if enemy.dead or enemy.stats.Ward then
		return
	end
	enemy.poisonStacks = math.min((Clock.now < (enemy.poisonUntil or 0) and enemy.poisonStacks or 0) + 1, maxStacks or 1)
	enemy.poisonDps = math.max(Clock.now < (enemy.poisonUntil or 0) and enemy.poisonDps or 0, dps)
	enemy.poisonUntil = Clock.now + seconds
	enemy.poisonTime = seconds
	enemy.poisonMax = maxStacks or 1
	enemy.poisonBy = tower or enemy.poisonBy
	enemy.rotted = rot or enemy.rotted
	enemy.poisonSpread = spread or enemy.poisonSpread
end

-- how fast it walks right now, studs a second of game time (the Boulder Catapult leads its throw by this)
function EnemyService.SpeedOf(enemy)
	local now = Clock.now
	if (enemy.frozenUntil and now < enemy.frozenUntil) or (enemy.heldUntil and now < enemy.heldUntil) then
		return 0
	end
	local speed = enemy.stats.Speed * (enemy.speedMult or 1) * (enemy.enraged and 1.4 or 1)
	if enemy.slowUntil and now < enemy.slowUntil then
		speed *= enemy.slowFactor or 1
	end
	if enemy.wall then
		return 0
	end
	return speed
end

-- where a shot at this enemy should land: `f` of its height up, plus a flyer's height over the road
function EnemyService.Aim(enemy, f)
	return enemy.position + Vector3.new(0, enemy.stats.Size * (f or 0.6) + (enemy.lift or 0), 0)
end

-- Veiled monsters (Config.Veil): shown (solid, every defender can aim at it) or hidden (see-through, defenders skip it)
function EnemyService.SetShown(enemy, shown)
	if enemy.shown == shown or not enemy.veilParts then
		return
	end
	enemy.shown = shown
	enemy.model:SetAttribute("Veiled", not shown)
	for part, base in enemy.veilParts do
		if part.Parent then
			part.Transparency = shown and base or math.max(base, Config.Veil.Hidden)
		end
	end
end

-- the Hex Lanterns' light (TowerService): [key] = { Position, Radius, Hex }. Inside one a Veiled monster is shown and
-- every monster takes Hex x damage (the best lantern counts). Worked out once a frame in Start.
EnemyService.Revealers = {}

function EnemyService.GetActive()
	return active
end

-- enemies within `radius` of a point, the one closest to the portal first (on any road)
-- bodies = true: count from the enemy's body, not its middle (a sword reaches a big boss's belly; the batch film
-- showed a hero swinging beside the Goblin King and missing, because his middle was out of reach)
function EnemyService.InRange(position, radius, bodies)
	local found = {}
	local flat = Vector3.new(position.X, 0, position.Z)
	for _, e in active do
		local reach = radius + (bodies and e.stats.Size * 0.5 or 0)
		if not e.dead and (Vector3.new(e.position.X, 0, e.position.Z) - flat).Magnitude <= reach then
			table.insert(found, e)
		end
	end
	table.sort(found, function(a, b)
		return EnemyService.Left(a) < EnemyService.Left(b)
	end)
	return found
end

-- the same for defenders: the Shadow Queen's anchors are left out (only heroes can break them), and so are Veiled
-- monsters no lantern shows and, for the defenders in Config.Flying.GroundOnly (towerType), flyers
-- sees = true: a defender that sees Veiled monsters by itself (Ranger Hawkeye, a Scout Drum's neighbours)
function EnemyService.TowerTargets(position, radius, towerType, sees)
	local found = EnemyService.InRange(position, radius)
	local ground = towerType and Config.Flying.GroundOnly[towerType]
	for i = #found, 1, -1 do
		local e = found[i]
		if e.stats.Ward or (e.veilParts and not e.shown and not sees) or (ground and EnemyService.Flies(e)) then
			table.remove(found, i)
		end
	end
	return found
end

-- removes every enemy (they leave the list on the next frame)
function EnemyService.Clear()
	for _, e in active do
		e.dead = true
		e.model:Destroy()
	end
end

-- enemies of the run (the Outpost's training knight and the Queen's anchors don't count)
function EnemyService.Count(aliveOnly)
	local n = 0
	for _, e in active do
		if not e.stats.Dummy and not e.stats.Ward and not (aliveOnly and e.dead) then
			n += 1
		end
	end
	return n
end

-- the training knight at a spot on the ground, facing `look` (Config.Enemies.TrainingKnight)
function EnemyService.SpawnDummy(position, look)
	local e = EnemyService.Spawn("TrainingKnight", 1, 0)
	local stats = e.stats
	e.position = position
	e.model:PivotTo(CFrame.lookAt(position + Vector3.new(0, stats.Size * 0.74 + Ground.Feet, 0),
		position + Vector3.new(look.X, stats.Size * 0.74 + Ground.Feet, look.Z)))
	return e
end

-- a monster that stands at a spot off the path (the Shadow Queen's anchor), facing `look`
function EnemyService.SpawnAt(name, position, look)
	local e = EnemyService.Spawn(name, 1, 0)
	local stats = e.stats
	e.position = position
	e.model:PivotTo(CFrame.lookAt(position + Vector3.new(0, stats.Size * 0.74 + Ground.Feet, 0),
		position + Vector3.new(look.X, stats.Size * 0.74 + Ground.Feet, look.Z)))
	local bar = e.model:FindFirstChild("HealthBar")
	if bar then
		bar.Enabled = true -- (its bar counts the hits still needed: show it from the start)
	end
	return e
end

local WHITE = Color3.new(1, 1, 1)

-- path defenders (the Oak Barricade, TowerService): enemies that walk into one pile up in tight rows in front of it,
-- and every one of them smashes it (the front row at full strength, the rows behind at Config.Barricade.PileShare).
-- Per enemy: e.wall, e.blockSlot (1 = first in the pile), e.pileRow (0 = front row), e.bashing (true while smashing).
-- [key] = { Key = key, Distance = studs along the path, At = { [road] = studs along that road } for every road it
-- stands on (a wall on the shared stretch of two roads stops both; missing = road 1 only), Depth = half its thickness,
-- OnHit = function(enemy, dt) }. Flying enemies (maps 4 and 5) pass over.
EnemyService.Blockers = {}
local BARRICADE = Config.Barricade

local function wallOf(e)
	local wall = e.wall
	if wall and EnemyService.Blockers[wall.Key] == wall then
		return wall
	end
	e.wall = nil
	return nil
end

-- the row of an enemy in `slot` of a wall's pile (0 = the front row, against the wall)
local function rowOf(slot)
	return (slot - 1) // BARRICADE.Abreast
end

-- where an enemy in `slot` waits in front of a wall: the front row against it, the next rows packed tight behind
-- where a wall stands on road r (nil: not on that road)
local function wallAt(wall, r)
	if wall.At then
		return wall.At[r or 1]
	end
	return (r or 1) == 1 and wall.Distance or nil
end
EnemyService.WallAt = wallAt

local function stopFor(wall, e, slot)
	return (wallAt(wall, e.route) or math.huge) - wall.Depth - e.stats.Size * 0.45 - rowOf(slot) * BARRICADE.RowDepth
end

-- its side offset in the pile: Abreast per row, every second row shifted by half a gap, plus its own small jitter
local function pileSide(e, slot)
	local row = rowOf(slot)
	local col = (slot - 1) % BARRICADE.Abreast - (BARRICADE.Abreast - 1) / 2 + (row % 2 == 1 and 0.5 or 0)
	if not e.pileJitter then
		e.pileJitter = (math.random() * 2 - 1) * BARRICADE.Jitter
	end
	return col * BARRICADE.SideGap + e.pileJitter
end

-- the first wall ahead of an enemy that is at `distance` on road r (nil when none)
local function wallAhead(distance, r)
	local best, bestAt = nil, nil
	for _, wall in EnemyService.Blockers do
		local at = wallAt(wall, r)
		if at and at >= distance - 0.05 and (not best or at < bestAt) then
			best, bestAt = wall, at
		end
	end
	return best
end

function EnemyService.Start()
	RunService.Heartbeat:Connect(function(realDt)
		local dt = realDt * Clock.scale
		local now = Clock.now
		-- the Hex Lanterns' light: which Veiled monsters are shown, and the hex on everyone in it
		local lamps = next(EnemyService.Revealers) ~= nil
		for _, e in active do
			if not e.dead and (lamps or e.hex or e.veilParts) then
				local hex, lit = nil, false
				local flat = Vector3.new(e.position.X, 0, e.position.Z)
				for _, lamp in EnemyService.Revealers do
					if (Vector3.new(lamp.Position.X, 0, lamp.Position.Z) - flat).Magnitude <= lamp.Radius then
						lit = true
						hex = math.max(hex or 1, lamp.Hex or 1)
					end
				end
				e.hex = hex
				if e.veilParts then
					EnemyService.SetShown(e, lit or (e.shownUntil ~= nil and now < e.shownUntil))
				end
			end
		end
		-- the queues at the walls: whoever already waits keeps their place (front first), newcomers join the back
		local waiting = {}
		for _, wall in EnemyService.Blockers do
			wall.count = 0
		end
		for _, e in active do
			if not e.dead and wallOf(e) then
				table.insert(waiting, e)
			end
		end
		table.sort(waiting, function(a, b)
			return EnemyService.Left(a) < EnemyService.Left(b)
		end)
		for _, e in waiting do
			e.wall.count += 1
			e.blockSlot = e.wall.count
		end
		for i = #active, 1, -1 do
			local e = active[i]
			if not e.dead and now < e.burnUntil then
				-- (a player who has left gets no credit: the burn then counts as the defenders', and for the tower's
				-- mastery when a tower lit it)
				local owner = e.burnPlayer
				EnemyService.Damage(e, e.burnDps * dt, owner and owner.Parent and owner or nil, nil, nil, nil, e.burnBy)
			end
			if not e.dead and e.poisonUntil then
				if now < e.poisonUntil then
					EnemyService.Damage(e, e.poisonDps * e.poisonStacks * dt * (e.stats.Boss and Config.PoisonBossShare or 1), nil, nil, nil, nil, e.poisonBy)
				else
					e.poisonUntil, e.poisonStacks = nil, 0
				end
			end
			-- Mythic Regrowth (Config.MythicAffixes): heals while nobody has hit it for a moment
			local regen = e.stats.Regen
			if regen and not e.dead and e.health < e.maxHealth and now - (e.lastHitAt or e.spawnedAt or now) >= regen.After then
				e.health = math.min(e.maxHealth, e.health + e.maxHealth * regen.PerSecond * dt)
				e.model:SetAttribute("Health", e.health)
				e.fill.Size = UDim2.fromScale(math.max(e.health / e.maxHealth, 0), 1)
			end
			if e.dead then
				table.remove(active, i)
				-- a short fall instead of vanishing (6A: nothing just pops): the body topples backwards over 0.3 s,
				-- sinks a little, a small dust ring, then it is gone. Bosses keep their own big burst.
				local model = e.model
				local health = model:FindFirstChild("HealthBar")
				if health then
					health:Destroy()
				end
				local start = model:GetPivot()
				local s = e.stats.Size
				local t0 = os.clock()
				Effects.Ring(e.position + Vector3.new(0, 0.2, 0), s * 0.9, Color3.fromRGB(190, 175, 150), 0.3)
				if e.rigged then
					-- MonsterAnim plays the fall on the bones (knees give, forward onto the face, 0.6 s); the body
					-- stays where it fell until then
					model:SetAttribute("Dead", true)
					task.delay(0.7, function()
						model:Destroy()
					end)
					continue
				end
				local fall
				fall = RunService.Heartbeat:Connect(function()
					local t = math.min(1, (os.clock() - t0) / 0.3)
					local ease = 1 - (1 - t) ^ 3
					if model.Parent then
						model:PivotTo(start * CFrame.new(0, -s * 0.35 * ease, 0) * CFrame.Angles(math.rad(75) * ease, 0, 0))
					end
					if t >= 1 then
						fall:Disconnect()
						model:Destroy()
					end
				end)
				continue
			end
			if e.stats.Dummy or e.stats.Ward then
				e.knockLeft = 0 -- the training knight and the Queen's anchors stand where they were put (SpawnAt)
				continue
			end

			local before = e.distance
			local speed = e.stats.Speed * (e.speedMult or 1) * (e.enraged and 1.4 or 1)
			speed = EnemyService.KnockStep(e, dt, speed, now)
			-- bosses: get angry at half health, and slam the ground every few seconds
			if e.stats.Boss then
				if not e.enraged and e.health < e.maxHealth * 0.5 then
					e.enraged = true
					e.nextSlam = math.min(e.nextSlam or now, now + 1.5)
					Effects.Text(e.position + Vector3.new(0, e.stats.Size * 1.6, 0), "ENRAGED!", Color3.fromRGB(255, 80, 80), 1.6)
					Sound.Play("PortalHit", e.position)
				end
				-- the charge at a defender (stats.Charge, BossService draws it): stands still while winding up
				local charge = e.stats.Charge
				if charge then
					e.nextCharge = e.nextCharge or (now + charge.First)
					if e.charging then
						speed = 0
						if now >= e.charging.endsAt then
							local done = e.charging
							e.charging = nil
							e.nextCharge = now + charge.Every
							EnemyService.OnChargeEnd(e, done.target, false, nil)
						end
					elseif now >= e.nextCharge and not e.slamming and not e.busy then
						local target = EnemyService.PickChargeTarget(e, charge.Range)
						if target then
							e.charging = { target = target, endsAt = now + charge.Windup, hits = 0 }
							e.nextSlam = math.max(e.nextSlam or now, now + charge.Windup + 1.5) -- no slam in the middle
							EnemyService.OnChargeTell(e, target, charge.Windup)
						else
							e.nextCharge = now + 2 -- nothing in reach yet: look again soon
						end
					end
				end
				-- the Molten Golem's vent and magma throw, the Shadow Queen's chain (BossService); e.busy while one runs
				speed *= EnemyService.BossJobs(e, now)
				e.nextSlam = e.nextSlam or (now + 5)
				if now >= e.nextSlam and not e.slamming and not e.charging and not e.busy then
					e.slamming = true
					local spot = e.position
					local radius = 14
					-- the warning: a red circle 0.9 s before the hit, escapable by stepping out
					Effects.Ring(spot + Vector3.new(0, 0.3, 0), radius, Color3.fromRGB(255, 40, 40), 0.9)
					task.delay(0.9, function()
						e.slamming = false
						e.slamRecoverUntil = Clock.now + 0.7 -- (stands while it rises from the smash; MonsterMoves.Slam)
						e.nextSlam = Clock.now + (e.enraged and 3.5 or 6)
						if e.dead then
							return
						end
						Effects.Shockwave(spot, radius, Color3.fromRGB(255, 120, 80))
						Sound.Play("Explosion", spot)
						EnemyService.OnBossSlam(spot, radius)
					end)
				end
				if e.slamming or (e.slamRecoverUntil and now < e.slamRecoverUntil) then
					speed = 0 -- it stops to wind up the slam, and to rise from it
				end
				-- what the boss is winding up, for MonsterAnim's tells (written only when it changes)
				local tell = e.slamming and "slam" or e.charging and "charge" or e.tellJob or ""
				if e.rigged and e.tellShown ~= tell then
					e.tellShown = tell
					e.model:SetAttribute("Tell", tell)
				end
			end
			if now < e.frozenUntil then
				speed = 0
			elseif now < e.slowUntil then
				speed *= e.slowFactor
			else
				e.slowFactor = 1
			end
			if e.heldUntil and now < e.heldUntil then
				speed = 0 -- a guard holds it (EnemyService.Hold)
			end
			e.distance += speed * dt
			-- shadows teleport forward now and then
			local blink = e.stats.Blink
			if blink and speed > 0 then
				e.nextBlink = e.nextBlink or (now + blink.Every)
				if now >= e.nextBlink then
					e.nextBlink = now + blink.Every
					Effects.Burst(e.position + Vector3.new(0, e.stats.Size * 0.5, 0), e.stats.Size, Color3.fromRGB(140, 80, 220), 0.3)
					e.distance += blink.Distance
				end
			end
			-- a wall on the path: stop at your place in the pile and smash it (a Shade can't blink past it)
			e.bashing = false
			e.pileRow = nil
			if not e.stats.Flying then
				local wall = wallOf(e)
				if not wall then
					wall = wallAhead(before, e.route)
					if wall then
						local stop = stopFor(wall, e, wall.count + 1)
						if e.distance >= stop then
							wall.count += 1
							e.wall, e.blockSlot = wall, wall.count
						end
					end
				end
				wall = wallOf(e)
				if wall then
					local stop = stopFor(wall, e, e.blockSlot)
					if e.distance >= stop then
						e.distance = stop
						local row = rowOf(e.blockSlot)
						e.pileRow = row
						e.bashing = true
						wall.OnHit(e, dt * (row == 0 and 1 or BARRICADE.PileShare))
					end
				end
			end
			-- spread across the path in the pile; when the wall breaks, drift back to the middle slowly so the pile runs
			-- on down the trail as one blob (1 - exp(-k*dt))
			local slot = e.wall and e.blockSlot or nil
			local sideTarget = slot and pileSide(e, slot) or 0
			local ease = slot and 8 or BARRICADE.BlobEase
			e.sideNow = (e.sideNow or 0) + (sideTarget - (e.sideNow or 0)) * (1 - math.exp(-ease * dt))
			-- the Shadow Queen calls helpers
			local summon = e.stats.Summon
			if summon then
				e.nextSummon = e.nextSummon or (now + summon.Every)
				if now >= e.nextSummon then
					e.nextSummon = now + summon.Every
					if e.rigged then
						e.model:SetAttribute("SummonAt", workspace:GetServerTimeNow()) -- MonsterAnim: the summon tell
					end
					for i = 1, summon.Count do
						EnemyService.Spawn(summon.Enemy, e.healthMultiplier, math.max(0, e.distance - i * 3), nil, e.route)
					end
					Effects.Ring(e.position + Vector3.new(0, 0.5, 0), 10, Color3.fromRGB(160, 80, 255), 0.5)
				end
			end

			if e.distance >= routeOf(e.route).length then
				-- it reached the portal
				e.dead = true
				if e.stats.Damage > 0 and math.random() < 0.3 then
					Effects.Text(Config.Path[#Config.Path] + Vector3.new(0, 8, 0), Memes.Pick(Memes.Leak), Color3.fromRGB(255, 120, 120), 1.2)
				end
				EnemyService.OnLeaked(e)
				e.model:Destroy()
				table.remove(active, i)
			else
				local pos, dir = positionAt(e.distance, e.route)
				e.position = pos
				local s = e.stats.Size
				-- little hop while walking (rigged monsters walk on their own legs: MonsterAnim)
				local hop = e.rigged and 0 or math.abs(math.sin(e.distance * 0.8)) * 0.3 * s / 3
				-- the Loot Goblin zig-zags, the king stomps
				local side = Vector3.zero
				if e.stats.Loot then
					side = Vector3.new(-dir.Z, 0, dir.X) * math.sin(e.distance * 0.35) * 2.5
				end
				if math.abs(e.sideNow or 0) > 0.05 then
					side += Vector3.new(-dir.Z, 0, dir.X) * e.sideNow
				end
				if side.Magnitude > 0.05 then
					-- off the middle of the path: stand on the ground where it really is (the kerb is higher)
					local x, z = pos.X + side.X, pos.Z + side.Z
					pos = Vector3.new(pos.X, (Ground.At(x, z)), pos.Z)
				end
				-- turn smoothly at corners, waddle from foot to foot, lean into the walk (solid models, no skeleton)
				-- (a rigged boss turns slower: its feet step round instead of sliding, MonsterAnim)
				local turnRate = (e.rigged and e.stats.Boss) and 3.5 or 9
				e.facing = e.facing and e.facing:Lerp(dir, math.min(1, dt * turnRate)) or dir
				if e.facing.Magnitude < 0.01 then
					e.facing = dir
				end
				local step = e.distance * 0.8
				local moving = speed > 0 and 1 or 0
				local waddle = (e.stats.Look == "Slime" or e.rigged) and 0 or math.sin(step) * 0.13 * moving
				local lean = e.rigged and 0 or e.stats.Look == "Shade" and -0.18 or -0.07 * moving
				if e.bashing and not e.rigged then
					-- (rigged monsters swing with their own bones: no whole-body lean on top)
					-- hitting the wall: a forward chop about once a second, each enemy on its own beat
					lean = -0.07 - 0.24 * math.max(0, math.sin(now * 6.5 + (e.blockSlot or 0) * 1.3))
				end
				-- tilting swings the model's lower edge down: lift by exactly that, so feet stay Ground.Feet over the ground
				local tilt = (e.model:GetAttribute("FootHalfWidth") or s * 0.4) * math.abs(math.sin(waddle))
					+ (e.model:GetAttribute("FootHalfDepth") or s * 0.4) * math.abs(math.sin(lean))
				e.hop = hop
				-- (a flyer rides over the road with a slow bob of its own)
				if (e.liftBase or 0) > 0 then
					-- (a Gale Totem's hold: down to just over the road and back up, eased)
					local want = (e.groundedUntil and now < e.groundedUntil) and Config.Grounded.Height or e.liftBase
					e.lift += (want - e.lift) * (1 - math.exp(-7 * dt))
				end
				local fly = (e.lift or 0) > 0 and e.lift + math.sin(now * 2.1 + e.maxHealth) * 0.35 or 0
				local up = Vector3.new(0, s * 0.74 + hop + tilt + Ground.Feet + fly, 0)
				e.model:PivotTo(CFrame.lookAt(pos + up + side, pos + up + side + e.facing.Unit) * CFrame.Angles(lean, 0, waddle))

				-- boss says things from time to time
				if e.stats.Boss and now > e.nextQuote then
					e.nextQuote = now + 7
					Effects.Bubble(e.head, Memes.Pick(Memes.Boss), Color3.fromRGB(120, 20, 120), 3)
				end

				-- white when hit, blue when frozen, orange when burning
				local tint = e.stats.Color
				if now < e.flashUntil then
					tint = WHITE
				elseif now < e.frozenUntil then
					tint = Color3.fromRGB(150, 220, 255)
				elseif now < e.burnUntil then
					tint = e.stats.Color:Lerp(Color3.fromRGB(255, 120, 30), 0.5)
				elseif now < e.slowUntil then
					tint = e.stats.Color:Lerp(Color3.fromRGB(120, 200, 255), 0.4)
				elseif e.poisonUntil and now < e.poisonUntil then
					tint = e.stats.Color:Lerp(Color3.fromRGB(140, 220, 60), 0.45) -- green when poisoned (Venom Bloom)
				end
				if e.tint ~= tint then
					e.tint = tint
					e.model.Body.Color = tint
					e.head.Color = tint
					if e.skin then
						for _, part in ipairs(e.skin) do
							part.Color = tint
						end
						-- painted models can't go "whiter", so a hit makes them pop bigger for a moment instead;
						-- freeze, burn and slow tint the paint
						if e.skin.painted then
							local effect = tint ~= e.stats.Color and tint ~= WHITE
							for part, base in e.skin.painted do
								part.Color = effect and base:Lerp(tint, 0.55) or base
							end
							local pop = tint == WHITE and 1.12 or 1
							if e.pop ~= pop then
								e.pop = pop
								e.model:ScaleTo(pop)
							end
						end
					end
				end
			end
		end
	end)
end

return EnemyService
