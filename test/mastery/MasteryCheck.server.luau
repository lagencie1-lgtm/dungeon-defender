-- Studio check for the tower mastery banners (test/mastery.project.json, scripts/studio_test.ps1 -Tag MASTERY):
-- builds each banner LOCALLY as an EditableMesh from its triangles (BannerMesh_<tier>, made by
-- art/blender/mastery_dump.py; nothing is uploaded), hands it to the game as the tier's mark model, then places every
-- tower type, unlocks the tiers with the dev grant's kill counter and walks the levels. For every tower look it logs
-- where the game put the mark (its box relative to the tower's spot) and the look's parts it touches
-- (GetPartsInPart, at the looks' own collision shapes).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local AssetService = game:GetService("AssetService")

local function log(...)
	print("[MASTERY]", ...)
end

task.wait(4)
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local GameService = require(Server.GameService)
local TowerService = require(Server.TowerService)
local DataService = require(Server.DataService)
local ArtService = require(Server.ArtService)
local State = require(Server.State)
local Config = require(ReplicatedStorage.Shared.Config)
local Art = require(ReplicatedStorage.Shared.Art)
local MapOutline = require(ReplicatedStorage.Shared.MapOutline)

local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
for _ = 1, 40 do
	if DataService.Get(player) then
		break
	end
	task.wait(0.5)
end
local p = DataService.Get(player)
p.Owned.Towers.StormObelisk = true
p.Owned.Towers.Ballista = true
p.TowerKills = {}
DataService.Publish(player)

-- the banners, built here from their triangles
local function buildBanner(tier, colour)
	local data = require(script.Parent:FindFirstChild("BannerMesh_" .. tier))
	local em = AssetService:CreateEditableMesh()
	local ids = {}
	for i = 1, #data.Verts, 3 do
		table.insert(ids, em:AddVertex(Vector3.new(data.Verts[i], data.Verts[i + 1], data.Verts[i + 2])))
	end
	for i = 1, #data.Tris, 3 do
		em:AddTriangle(ids[data.Tris[i]], ids[data.Tris[i + 1]], ids[data.Tris[i + 2]])
	end
	local part = AssetService:CreateMeshPartAsync(Content.fromObject(em), { CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition })
	part.Name = "Banner"
	part.Color = colour
	part.Anchored = true
	local model = Instance.new("Model")
	model.Name = "mastery_" .. tier
	part.Parent = model
	model.PrimaryPart = part
	return model
end

local folder = ServerStorage:FindFirstChild("ArtModels") or Instance.new("Folder")
folder.Name = "ArtModels"
folder.Parent = ServerStorage
for _, tier in { { "veteran", Color3.fromRGB(70, 90, 170) }, { "champion", Color3.fromRGB(230, 180, 60) } } do
	-- (once uploaded, the real model and its paint are used: the local mesh is only for before the upload)
	local uploaded = (Art.Models["mastery_" .. tier[1]] or "") ~= "" and ArtService.WaitModel("mastery_" .. tier[1], 30)
	if uploaded then
		local painted = 0
		for _, part in uploaded:GetDescendants() do
			if part:IsA("MeshPart") and part.TextureID ~= "" then
				painted += 1
			end
		end
		log("uploaded banner", tier[1], "loaded, painted parts", painted)
		continue
	end
	local ok, model = pcall(buildBanner, tier[1], tier[2])
	log("built banner", tier[1], ok, ok and "" or tostring(model))
	if ok then
		local old = folder:FindFirstChild(model.Name)
		if old then
			old:Destroy()
		end
		model.Parent = folder
		Art.Models["mastery_" .. tier[1]] = "local" -- (Mastery.Shown: the tier counts as in the game for this test)
	end
end

-- every tower look loaded
for _, towerType in Config.TowerOrder do
	for _, entry in TowerService.LevelLooks[towerType] or {} do
		log("look", entry.Name, ArtService.WaitModel(entry.Name, 30) ~= nil)
	end
end

for _ = 1, 60 do
	if State.Get("State") == "Lobby" then
		break
	end
	task.wait(0.5)
end
State.Set("Map", "CursedForest")
State.Set("Mode", "Campaign")
State.Set("Difficulty", "Normal")
GameService.StartRun()
task.wait(2)

local spot = MapOutline.Start.Forest.FirstSpot
local function report(model, towerType, level)
	local mark = model:FindFirstChild("MasteryMark")
	local look = model:FindFirstChild("Look")
	if not mark then
		log(towerType, "level", level, "tier", model:GetAttribute("Mastery"), "NO MARK")
		return
	end
	local at = model.PrimaryPart and model.PrimaryPart.Position or spot
	local base = model:FindFirstChild("Base")
	local cf, size = mark:GetBoundingBox()
	local lo, hi = cf.Position - size / 2, cf.Position + size / 2
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { look }
	local touched = {}
	for _, part in mark:GetDescendants() do
		if part:IsA("BasePart") and look then
			for _, hit in workspace:GetPartsInPart(part, params) do
				touched[hit.Name] = true
			end
		end
	end
	local names = {}
	for n in touched do
		table.insert(names, n)
	end
	local ground = base and (base.Position.Y + base.Size.Y / 2 - 0.55) or at.Y
	local origin = Vector3.new(at.X, ground, at.Z)
	local textured = 0
	for _, part in mark:GetDescendants() do
		if part:IsA("MeshPart") and part.TextureID ~= "" then
			textured += 1
		end
	end
	log(string.format("%s level %d tier %d, painted parts %d: mark box %s .. %s (from the spot), touches [%s]", towerType, level,
		model:GetAttribute("Mastery") or 0, textured, tostring(lo - origin), tostring(hi - origin), table.concat(names, ",")))
end

for _, towerType in Config.TowerOrder do
	State.Set("Gold", 100000)
	p.TowerKills[towerType] = 0
	local ok, why = TowerService.Place(player, towerType, spot)
	if not ok then
		log(towerType, "not placed:", why)
		continue
	end
	local model
	for _, m in workspace.Towers:GetChildren() do
		if m:GetAttribute("TowerType") == towerType then
			model = m
		end
	end
	for tierKills, tier in { [1] = 500, [2] = 2500 } do
		TowerService.AddKills(player, towerType, tier - (p.TowerKills[towerType] or 0))
		task.wait(0.3)
		report(model, towerType, 1)
		for level = 2, #Config.Towers[towerType].Levels do
			State.Set("Gold", 100000)
			TowerService.Upgrade(player, model, Config.DefaultBranch(towerType))
			task.wait(0.5)
			report(model, towerType, level)
		end
		if tierKills == 1 then
			-- back to level 1 for the next tier: sell and place again (the new tower starts with the earned tier)
			TowerService.Sell(player, model)
			task.wait(0.3)
			State.Set("Gold", 100000)
			TowerService.Place(player, towerType, spot)
			for _, m in workspace.Towers:GetChildren() do
				if m:GetAttribute("TowerType") == towerType then
					model = m
				end
			end
		end
	end
	TowerService.Sell(player, model)
	task.wait(0.3)
end
log("DONE")
