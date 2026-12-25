-- Asset gallery (test/gallery.project.json, scripts/asset_gallery.py): every live model with its live paint, loaded by
-- the game's own ArtService, in a run's own light. Each model is shown twice: four copies turned by 90 degrees
-- ("sides") and once at its game size beside the hero from the run camera ("phone"). Then the hero in each faction
-- set and pages of the live icons. The client draws a small bar code of the view's number, so the pictures are matched
-- by what is in them, not by time.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local ArtService = require(Server.ArtService)
-- which models the game really asks for (recorded from the first moment)
local used = {}
local plainModel = ArtService.Model
ArtService.Model = function(name)
	used[name] = true
	return plainModel(name)
end
local Art = require(ReplicatedStorage.Shared.Art)
local Config = require(ReplicatedStorage.Shared.Config)
local GameService = require(Server.GameService)
local DataService = require(Server.DataService)
local TowerService = require(Server.TowerService)
local State = require(Server.State)
local cue = ReplicatedStorage:WaitForChild("GalleryCue")

local function log(...)
	print("[GALLERY]", ...)
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
while not DataService.Get(player) do
	task.wait(0.2)
end
local done = {}
cue.OnServerEvent:Connect(function(_, what)
	done[what] = true
end)
local function await(what, limit)
	local deadline = os.clock() + limit
	while not done[what] and os.clock() < deadline do
		task.wait(0.05)
	end
	done[what] = nil
end
local deadline = os.clock() + 45
repeat
	task.wait(0.2)
until (State.Get("State") == "Lobby" and player.Character) or os.clock() > deadline

-- game heights ---------------------------------------------------------------------------------------------------
local HEIGHT = {}
for _, set in TowerService.LevelLooks do
	for _, e in set do
		HEIGHT[e.Name] = e.Height
	end
end
for _, set in TowerService.BranchLooks do
	for _, e in set do
		HEIGHT[e.Name] = e.Height
	end
end
for _, s in Config.Enemies do
	local h = (s.Size or 3) * 1.95 * 1.35
	local base = s.OwnModel or s.Model or ("enemy_" .. string.lower(s.Look or "Goblin"))
	if not HEIGHT[base] or not s.Boss then
		HEIGHT[base] = h
		HEIGHT[base .. "_rigged"] = h
	end
end
local function scan(t, seen)
	if type(t) ~= "table" or seen[t] then
		return
	end
	seen[t] = true
	if type(t.Model) == "string" and type(t.Height) == "number" then
		HEIGHT[t.Model] = math.max(HEIGHT[t.Model] or 0, t.Height)
	end
	for _, v in t do
		scan(v, seen)
	end
end
scan(require(ReplicatedStorage.Shared.HubLayout), {})
scan(require(ReplicatedStorage.Shared.PlazaLayout), {})
HEIGHT.map_portal, HEIGHT.map_gate, HEIGHT.map_rift, HEIGHT.map_camp = 22, 20, 20, 20
local function heightOf(name)
	if HEIGHT[name] then
		return HEIGHT[name]
	end
	if string.sub(name, 1, 4) == "pet_" then
		return 2.3
	end
	if string.sub(name, 1, 6) == "tower_" then
		return HEIGHT[(string.gsub(name, "_%l+$", ""))]
	end
	return nil
end

-- the stage --------------------------------------------------------------------------------------------------------
local BAY = 170
local ORIGIN = Vector3.new(-900, 420, 0)
local stage
local function bay(i)
	return ORIGIN + Vector3.new(i * BAY, 0, 0)
end
local MATERIAL = { CursedForest = Enum.Material.Grass, MagmaFortress = Enum.Material.Basalt, CrystalCaves = Enum.Material.Slate }
local COLOR = { CursedForest = Color3.fromRGB(96, 128, 62), MagmaFortress = Color3.fromRGB(74, 66, 66), CrystalCaves = Color3.fromRGB(82, 84, 112) }
local PER = 10
local function buildStage(mapId)
	if stage then
		stage:Destroy()
	end
	stage = Instance.new("Folder")
	stage.Name = "Gallery"
	stage.Parent = workspace
	for i = 0, 2 do   -- (one wide floor: no edge in any view)
		local f = Instance.new("Part")
		f.Anchored = true
		f.Size = Vector3.new(2040, 4, 1600)
		f.Position = ORIGIN + Vector3.new(i * 2040, -2, 0)
		f.Material = MATERIAL[mapId]
		f.Color = COLOR[mapId]
		f.TopSurface = Enum.SurfaceType.Smooth
		f.Parent = stage
	end
end
-- (cycle 20: the judge saw flat white stones) the glowing part of a hero's piece in the colour HeroService gives it
local function stoneColor(name)
	if not string.find(name, "gear_", 1, true) then
		return nil
	end
	for _, set in require(ReplicatedStorage.Shared.GearLooks).Sets do
		if string.find(name, "_" .. string.lower(set.Id), 1, true) then
			return set.Color
		end
	end
	return Config.Swords[1].Color
end
local function put(name, at, yaw, height)
	local m = plainModel(name):Clone()
	local _, size = m:GetBoundingBox()
	if height then
		m:ScaleTo(m:GetScale() * height / size.Y)
	end
	for _, d in m:GetDescendants() do   -- (a trial piece's local mesh is as big as its part)
		if d:IsA("SpecialMesh") and d.Name == "TrialMesh" then
			d.Scale = d.Parent.Size / d:GetAttribute("Raw")
		end
	end
	local box, s = m:GetBoundingBox()
	local feet = CFrame.new(box.Position - Vector3.new(0, s.Y / 2, 0))
	m:PivotTo(CFrame.new(at) * CFrame.Angles(0, yaw, 0) * feet:Inverse() * m:GetPivot())
	local shine = stoneColor(name)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			if shine and p.Name == "c_255_255_255" then
				p.Color = shine
				p.Material = ReplicatedStorage:GetAttribute("GalleryLive") and Enum.Material.Neon
					or require(ReplicatedStorage.Shared.GearLooks).StoneMaterial(name, p.Size)
			end
		end
	end
	return m, s
end

local code = 0
local function view(name, kind, from, to, fov, extra)
	code += 1
	log("VIEW", code, name, kind)
	cue:FireClient(player, "view", code, CFrame.lookAt(from, to), fov, extra)
	await(code, 40)
end

local pitch = math.rad(Config.RunCamera.Pitch)
local only = ReplicatedStorage:GetAttribute("GalleryOnly")   -- (names with commas between: only these models)
local parts = ReplicatedStorage:GetAttribute("GalleryParts") or "models sets icons"

local function heroAt(at, look)
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if root then
		root.Anchored = true
		root.CFrame = CFrame.lookAt(at + Vector3.new(0, 3, 0), at + Vector3.new(0, 3, 0) + look)
	end
end

local function shoot(names)
	local folder = Instance.new("Folder")
	folder.Parent = stage
	local plan = {}
	for i, name in names do
		-- (two bays a model: the row of four sides, every model drawn 10 studs big so haze and light are the same for
		-- all; and the model at its game size beside the hero)
		local c, c2 = bay(2 * i - 2), bay(2 * i - 1)
		local h = heightOf(name)
		local _, raw = plainModel(name):GetBoundingBox()
		local big = 10 * raw.Y / math.max(raw.X, raw.Y, raw.Z)
		local _, s = put(name, c, 0, big)
		local reach = math.max(1, Vector2.new(s.X, s.Z).Magnitude)
		local gap = reach * 0.86 + s.Y * 0.06
		for k = 0, 3 do
			local m = put(name, c + Vector3.new((1.5 - k) * gap, 0, 0), k * math.pi / 2, big)
			m.Parent = folder
		end
		if h and h < 15 then
			local _, gs = put(name, c2, 0, h)
			local r = Vector2.new(gs.X, gs.Z).Magnitude / 2
			local single = put(name, c2 + Vector3.new(-3.5 - r * 0.8, 0, math.max(0, r - 3) * 1.4), math.rad(-20), h)
			single.Parent = folder
		end
		plan[i] = { name = name, c = c, c2 = c2, s = s, gap = gap, reach = reach, phone = h ~= nil and h < 15 }
	end
	cue:FireClient(player, "load")
	await("loaded", 25)
	task.wait(ReplicatedStorage:GetAttribute("GalleryWait") or 1.5)
	for _, p in plan do
		local fov = 26
		local width = p.gap * 3 + p.reach
		local target = p.c + Vector3.new(0, p.s.Y * 0.46, 0)
		view(p.name, "sides", target, target + Vector3.zAxis, fov, { width = width, height = p.s.Y + p.reach * 0.35, depth = p.reach / 2, target = target })
		if not p.phone then
			continue
		end
		local hero = p.c2
		heroAt(hero, Vector3.new(0, 0, -1))
		task.wait(0.15)
		local aim = hero + Vector3.new(0, Config.RunCamera.AimHeight, 0)
		view(p.name, "phone", aim + Vector3.new(0, math.sin(pitch), -math.cos(pitch)) * Config.RunCamera.Distance, aim, 70)
	end
	folder:Destroy()
end

local function light(mapId)
	local ready = os.clock() + 25
	while State.Get("State") ~= "Lobby" and os.clock() < ready do
		task.wait(0.25)
	end
	State.Set("Map", mapId)
	GameService.StartRun()
	task.wait(9)
	State.Set("BuildMax", 100000)
	log("map", mapId, "current", Config.CurrentMap)
end
local function leave()
	GameService.EndGame(false)
	GameService.ToOutpost()
	task.wait(2)
end

-- every model that can be asked for: wait for all of them
local missing, waiting = {}, os.clock() + 150
for name, id in Art.Models do
	if id ~= "" then
		while not plainModel(name) and os.clock() < waiting do
			task.wait(0.2)
		end
		if not plainModel(name) then
			table.insert(missing, name)
		end
	end
end
log("missing models:", table.concat(missing, " "))

-- trial pieces (scripts/asset_gallery.py --trials): not uploaded, read from Studio's own content folder. Either a whole
-- new mesh, or a new paint on a live model ("like" without "mesh"). Shown exactly like the live ones.
local trials = ReplicatedStorage:GetAttribute("GalleryTrials")
local all = {}
if trials then
	local live = plainModel
	local made, wornTrials = {}, {}
	for _, t in game:GetService("HttpService"):JSONDecode(trials) do
		local m
		if t.mesh then
			m = Instance.new("Model")
			local function piece(name, id, size, at, paint)
				local p = Instance.new("Part")
				p.Name = name
				p.Size = Vector3.new(size[1], size[2], size[3])
				p.Color = Color3.new(1, 1, 1)
				p.Material = Enum.Material.Fabric   -- (as ArtService makes every painted part)
				p.Anchored = true
				p.CFrame = CFrame.new(Vector3.new(at and at[1] or 0, at and at[2] or 0, at and at[3] or 0))
				p.Parent = m
				local mesh = Instance.new("SpecialMesh")
				mesh.Name = "TrialMesh"
				mesh.MeshType = Enum.MeshType.FileMesh
				mesh.MeshId = id
				mesh.TextureId = paint
				mesh:SetAttribute("Raw", p.Size)
				mesh.Parent = p
			end
			piece("Body", t.mesh, t.size, t.at, t.texture)
			if t.glow then   -- (the glowing part is a part of its own, as in an uploaded model)
				piece("c_255_255_255", t.glow, t.glowsize, t.glowat, "")
			end
		else
			m = live(t.like):Clone()
			for _, p in m:GetDescendants() do
				if p:IsA("MeshPart") and p.TextureID ~= "" then
					p.TextureID = t.texture or p.TextureID
					if t.material then   -- (the same model with another surface: how much the sun shines on it)
						p.Material = Enum.Material[t.material]
					end
				end
			end
		end
		m.Name = t.name
		made[t.name] = m
		if t.worn then
			wornTrials[t.worn] = m
		end
		HEIGHT[t.name] = heightOf(t.like) and heightOf(t.like) * (t.tall or 1)   -- (tall: a lower wall than the live one stays lower)
		table.insert(all, t.name)
	end
	plainModel = function(name)
		return made[name] or wornTrials[name] or live(name)   -- (a trial with "worn": the hero wears it too)
	end
end
for name, id in Art.Models do
	if id ~= "" and plainModel(name) and (not only or string.find("," .. only .. ",", "," .. name .. ",", 1, true)) then
		table.insert(all, name)
	end
end
table.sort(all)
if string.find(parts, "used") then   -- (what the maps ask for: built once each)
	for _, mapId in Config.MapOrder do
		light(mapId)
		leave()
	end
	local list = {}
	for name in used do
		table.insert(list, name)
	end
	table.sort(list)
	for i = 1, #list, 30 do
		log("USED", table.concat(list, " ", i, math.min(#list, i + 29)))
	end
end

if string.find(parts, "models") then
	for _, mapId in { "CursedForest", "MagmaFortress", "CrystalCaves" } do
		local names = {}
		for _, name in all do
			local where = string.find(name, "magma") and "MagmaFortress"
				or (string.find(name, "mapkit_.*crystal$") or string.find(name, "cave") or string.find(name, "crystal_cluster$") or string.find(name, "map_rift$")) and "CrystalCaves"
				or "CursedForest"
			if where == mapId then
				table.insert(names, name)
			end
		end
		if #names > 0 then
			light(mapId)
			buildStage(mapId)
			for i = 1, #names, PER do
				shoot(table.move(names, i, math.min(#names, i + PER - 1), 1, {}))
			end
			stage:Destroy()
			stage = nil
			local c = player.Character
			if c and c:FindFirstChild("HumanoidRootPart") then
				c.HumanoidRootPart.Anchored = false
			end
			leave()
		end
	end
end

-- the parts of the live models (names, sizes, places in the model's box): what a rebuilt model must bring along
if string.find(parts, "partlist") then
	for _, name in string.split(only or "", ",") do
		local m = ArtService.Model(name)
		if m then
			local box, size = m:GetBoundingBox()
			log("BOX", name, size)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					log("PART", name, d.Name, "size", d.Size, "at", box:PointToObjectSpace(d.Position), d.Material.Name, d.Color:ToHex(), d.Transparency)
				end
			end
		end
	end
end

if string.find(parts, "sets") then
	light("CursedForest")
	buildStage("CursedForest")
	local GearLooks = require(ReplicatedStorage.Shared.GearLooks)
	local Items = require(ReplicatedStorage.Shared.Items)
	local ids = {}
	for id, set in GearLooks.Sets or Items.Sets or {} do
		table.insert(ids, type(set) == "table" and set.Id or id)
	end
	table.sort(ids)
	log("sets", table.concat(ids, " "))
	for _, id in ids do
		for _, field in { "Sword", "ArmorSkin", "HelmSkin", "BootSkin", "AmuletSkin" } do
			player:SetAttribute("Equipped" .. field, id)
		end
		task.wait(1)
		local at = bay(0)
		heroAt(at, Vector3.new(0, 0, -1))
		cue:FireClient(player, "load")
		await("loaded", 25)
		task.wait(4)
		heroAt(at, Vector3.new(0, 0, -1))
		for _, d in player.Character:GetDescendants() do   -- (local trial meshes as big as their fitted parts)
			if d:IsA("SpecialMesh") and d.Name == "TrialMesh" then
				d.Scale = d.Parent.Size / d:GetAttribute("Raw")
			end
		end
		for _, side in { "Right", "Left" } do   -- (where the avatar's own grip point is in its hand)
			local h = player.Character:FindFirstChild(side .. "Hand")
			local g = h and h:FindFirstChild(side .. "GripAttachment")
			log("HAND", side, h and h.Size, g and g.Position, h and h:IsA("MeshPart") and h.MeshId)
		end
		-- (every worn piece and body part where it really sits, for art/blender/dress.py: the hero put together in Blender)
		local root = player.Character:FindFirstChild("HumanoidRootPart")
		for _, p in player.Character:GetDescendants() do
			if root and p:IsA("BasePart") and p.Transparency < 1 or root and p:IsA("BasePart") and p:GetAttribute("ArmourHidden") then
				local r = root.CFrame:ToObjectSpace(p.CFrame)
				local n = {}
				for i, v in { p.Size.X, p.Size.Y, p.Size.Z, r:GetComponents() } do
					n[i] = string.format("%.4f", v)
				end
				log("WORN", id, p:GetAttribute("Gear") or p.Name, table.concat(n, " "))
			end
		end
		local mid = at + Vector3.new(0, 2.9, 0)
		view(id, "wornfront", mid + Vector3.new(-3.2, 1.6, -7.4), mid, 45)
		view(id, "wornback", mid + Vector3.new(3.2, 1.6, 7.4), mid, 45)
		view(id, "wornside", mid + Vector3.new(8, 1.2, 0), mid, 45)
		view(id, "wornfeet", at + Vector3.new(-2, 2.4, -4.2), at + Vector3.new(0, 1, 0), 45)
		local aim = at + Vector3.new(0, Config.RunCamera.AimHeight, 0)
		local fist = player.Character:FindFirstChild("RightHand")
		if fist then
			view(id, "wornhand", fist.Position + Vector3.new(-2.4, 0.8, -3), fist.Position, 40)
			view(id, "wornhandside", fist.Position + Vector3.new(4, 0.6, 0.4), fist.Position, 40)
		end
		view(id, "wornphone", aim + Vector3.new(0, math.sin(pitch), -math.cos(pitch)) * Config.RunCamera.Distance, aim, 70)
	end
	leave()
end

-- every hero's weapon in the hand, close up
if string.find(parts, "hands") then
	light("CursedForest")
	buildStage("CursedForest")
	local HeroService = require(Server.HeroService)
	local at = bay(0)
	for _, w in { { "Swordmaster", "Longsword" }, { "Swordmaster", "Greatsword" }, { "Swordmaster", "TwinBlades" }, { "RuneMage" }, { "BeastHunter" }, { "Engineer" } } do
		for _, set in { "Classic", "Suncrest" } do
			player:SetAttribute("HeroId", w[1])
			player:SetAttribute("WeaponType", w[2] or "Longsword")
			player:SetAttribute("EquippedSword", set)
			heroAt(at, Vector3.new(0, 0, -1))
			HeroService.RenderAppearance(player.Character, player)
			cue:FireClient(player, "load")
			await("loaded", 25)
			task.wait(3)
			local c = player.Character
			local id = (w[2] or w[1]) .. "_" .. set
			local mid = at + Vector3.new(0, 2.9, 0)
			view(id, "hero", mid + Vector3.new(-3.6, 1.6, -8.4), mid, 45)
			for _, side in w[1] == "BeastHunter" and { "Left" } or w[2] == "TwinBlades" and { "Right", "Left" } or { "Right" } do
				local p = c[side .. "Hand"].Position
				local o = side == "Left" and -1 or 1
				view(id, side .. "front", p + Vector3.new(o * 1.6, 1, -3.4), p, 42)
				view(id, side .. "out", p + Vector3.new(o * 4, 0.5, -0.4), p, 42)
			end
		end
		-- the shop's wooden figure in the same set
		cue:FireClient(player, "shop", "Suncrest")
		task.wait(2)
		local folder = player.PlayerGui:FindFirstChild("ShopPreviewModels")
		local figure = folder and folder:FindFirstChildOfClass("Model")
		if figure and not w[2] or w[2] == "Longsword" and figure then
			local copy = figure:Clone()
			local to = CFrame.new(at + Vector3.new(14, 0, 0))
			for _, p in copy:GetDescendants() do
				if p:IsA("BasePart") then
					p.CFrame = to * p.CFrame
				end
			end
			copy.Parent = workspace
			view(w[1] .. "_shop", "figure", to * Vector3.new(-3.4, 4, -8), to * Vector3.new(0, 2.7, 0), 45)
			copy:Destroy()
		else
			log("no shop figure", w[1])
		end
	end
	leave()
end

if string.find(parts, "icons") then
	local names = {}
	for name, id in Art.Icons do
		if id ~= "" then
			table.insert(names, name)
		end
	end
	for name in Art.Textures do
		if string.sub(name, 1, 3) == "ui_" then
			table.insert(names, name)
		end
	end
	table.sort(names)
	for i = 1, #names, 8 do
		local page = table.move(names, i, math.min(#names, i + 7), 1, {})
		code += 1
		log("VIEW", code, table.concat(page, ","), "icons")
		cue:FireClient(player, "icons", code, page)
		await(code, 20)
	end
end
log("DONE", code)
task.wait(1)
pcall(function()
	game:GetService("StudioTestService"):EndTest("gallery done")
end)
