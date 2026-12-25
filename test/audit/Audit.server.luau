-- Asset audit (test/audit.project.json, scripts/asset_audit.py): measures every live model's real mesh and every placed
-- model of the Outpost, the maps, the Trading Plaza in the Studio log, so skewed,
-- off-centre, floating and sunk pieces are found by numbers (Lemp 2026-12-25: "fix everything that is not where it
-- should be ... if its slighty skew"). Reads only, changes nothing.
local Players = game:GetService("Players")
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local ArtService = require(Server.ArtService)
local plainModel = ArtService.Model
-- (every clone keeps the name of the model it came from)
ArtService.Model = function(name)
	local m = plainModel(name)
	if m and not m:GetAttribute("ArtName") then
		m:SetAttribute("ArtName", name)
	end
	return m
end
local Art = require(ReplicatedStorage.Shared.Art)
local Config = require(ReplicatedStorage.Shared.Config)
local GameService = require(Server.GameService)
local DataService = require(Server.DataService)
local State = require(Server.State)
local parts = ReplicatedStorage:GetAttribute("AuditParts") or "places"
local only = ReplicatedStorage:GetAttribute("AuditOnly")

local function log(...)
	print("[AUDIT]", ...)
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
while not DataService.Get(player) do
	task.wait(0.2)
end
local deadline = os.clock() + 60
repeat
	task.wait(0.2)
until (State.Get("State") == "Lobby" and player.Character) or os.clock() > deadline
local waiting = os.clock() + 150
for name, id in Art.Models do
	while id ~= "" and not plainModel(name) and os.clock() < waiting do
		task.wait(0.2)
	end
end
-- the meshes themselves, as numbers ----------------------------------------------------------------------------------
-- all points of a model in its own box (x right, y up, z back, studs of the uploaded size):
--   foot   the middle and size of what touches the ground (the lowest 4 % of the height)
--   tilt   how far the ground plane of the foot leans, in degrees (the lowest point of each of 12 directions)
--   yaw    how far the foot and the whole outline are turned from the model's own front, in degrees (the turn with the
--          smallest rectangle round it), and how much smaller that rectangle is than the unturned one
--   lean   the middle of the top fifth against the middle of the foot, as shares of the height
if string.find(parts, "meshes") then
	local names = {}
	for name, id in Art.Models do
		if id ~= "" and plainModel(name) and (not only or string.find("," .. only .. ",", "," .. name .. ",", 1, true)) then
			table.insert(names, name)
		end
	end
	table.sort(names)
	local function turned(points)
		local best, at, plain = math.huge, 0, 0
		for deg = -44, 45 do
			local c, s = math.cos(math.rad(deg)), math.sin(math.rad(deg))
			local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
			for _, p in points do
				local x, z = p.X * c - p.Z * s, p.X * s + p.Z * c
				x0, x1, z0, z1 = math.min(x0, x), math.max(x1, x), math.min(z0, z), math.max(z1, z)
			end
			local area = (x1 - x0) * (z1 - z0)
			if deg == 0 then
				plain = area
			end
			if area < best then
				best, at = area, deg
			end
		end
		return at, best / math.max(plain, 1e-9)
	end
	local function hull(points)   -- (only the outermost points in 180 directions: enough for the rectangles)
		local out, seen = {}, {}
		for i = 0, 179 do
			local d = Vector3.new(math.cos(i * math.pi / 90), 0, math.sin(i * math.pi / 90))
			local far, who = -math.huge, nil
			for _, p in points do
				local v = p:Dot(d)
				if v > far then
					far, who = v, p
				end
			end
			if who and not seen[who] then
				seen[who] = true
				table.insert(out, who)
			end
		end
		return out
	end
	local bad = 0
	for _, name in names do
		local m = plainModel(name)
		local box, size = m:GetBoundingBox()
		local points, faces, parts2 = {}, 0, {}
		for _, p in m:GetDescendants() do
			if p:IsA("MeshPart") then
				table.insert(parts2, p.Name)
				local ok, em = pcall(function()
					return AssetService:CreateEditableMeshAsync(Content.fromUri(p.MeshId))
				end)
				if ok and em then
					local lo, hi, raw = Vector3.one * math.huge, -Vector3.one * math.huge, {}
					for _, v in em:GetVertices() do
						local q = em:GetPosition(v)
						lo, hi = lo:Min(q), hi:Max(q)
						table.insert(raw, q)
					end
					faces += #em:GetFaces()
					em:Destroy()
					local mid, ext = (lo + hi) / 2, hi - lo
					local k = p.Size / Vector3.new(math.max(ext.X, 1e-6), math.max(ext.Y, 1e-6), math.max(ext.Z, 1e-6))
					local cf = box:ToObjectSpace(p.CFrame)
					for _, q in raw do
						table.insert(points, cf * ((q - mid) * k))
					end
				else
					bad += 1
					if bad < 5 then
						log("no mesh", name, p.Name, em)
					end
				end
			end
		end
		if #points > 0 then
			local h = size.Y
			local function slice(from, to)
				local lo, hi, list = Vector3.one * math.huge, -Vector3.one * math.huge, {}
				for _, q in points do
					local t = (q.Y + h / 2) / h
					if t >= from and t <= to then
						lo, hi = lo:Min(q), hi:Max(q)
						table.insert(list, q)
					end
				end
				return (lo + hi) / 2, hi - lo, list
			end
			local fm, fs, foot = slice(0, 0.04)
			local tm = slice(0.8, 1)
			-- the ground plane: the lowest point in each of 12 directions, from the wider foot (the lowest 15 %)
			local _, _, low = slice(0, 0.15)
			local rx, rz = 0, 0
			for _, q in low do
				rx, rz = math.max(rx, math.abs(q.X - fm.X)), math.max(rz, math.abs(q.Z - fm.Z))
			end
			local dirs = {}
			for _, q in low do
				local dx, dz = q.X - fm.X, q.Z - fm.Z
				if (dx / math.max(rx, 1e-6)) ^ 2 + (dz / math.max(rz, 1e-6)) ^ 2 > 0.3 then
					local i = math.floor((math.atan2(dz, dx) + math.pi) / (2 * math.pi) * 12) % 12 + 1
					if not dirs[i] or q.Y < dirs[i].Y then
						dirs[i] = q
					end
				end
			end
			local sxx, szz, sxz, sxy, szy, n, sx, sz, sy = 0, 0, 0, 0, 0, 0, 0, 0, 0
			for _, q in dirs do
				n, sx, sz, sy = n + 1, sx + q.X, sz + q.Z, sy + q.Y
			end
			for _, q in dirs do
				local x, z, y = q.X - sx / n, q.Z - sz / n, q.Y - sy / n
				sxx, szz, sxz, sxy, szy = sxx + x * x, szz + z * z, sxz + x * z, sxy + x * y, szy + z * y
			end
			local det = sxx * szz - sxz * sxz
			local a, b = 0, 0
			if n >= 6 and det > 1e-9 then
				a, b = (sxy * szz - szy * sxz) / det, (szy * sxx - sxy * sxz) / det
			end
			local fy, fr = turned(hull(foot))
			local wy, wr = turned(hull(points))
			log(string.format("MESH %s size %.3f %.3f %.3f points %d faces %d foot %.3f %.3f width %.3f %.3f tilt %.2f %.2f n %d yawfoot %d %.3f yawall %d %.3f lean %.3f %.3f parts %s",
				name, size.X, size.Y, size.Z, #points, faces, fm.X, fm.Z, fs.X, fs.Z, math.deg(math.atan(a)), math.deg(math.atan(b)), n, fy, fr, wy, wr,
				(tm.X - fm.X) / h, (tm.Z - fm.Z) / h, table.concat(parts2, ",")))
		else
			log("MESH", name, "no points", table.concat(parts2, ","))
		end
		task.wait()
	end
	log("meshes done", #names, "failed parts", bad)
end

-- what stands where -----------------------------------------------------------------------------------------------
-- every model that came from ArtService, with the ground measured under its box (6 x 6 rays, down from its middle)
local function survey(where, root)
	local list = {}
	for _, m in root:GetDescendants() do
		local name = m:IsA("Model") and m:GetAttribute("ArtName")
		if name and m:FindFirstChildWhichIsA("BasePart", true) then
			local box, size = m:GetBoundingBox()
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			local skip = { m }
			for _, p in Players:GetPlayers() do
				table.insert(skip, p.Character)
			end
			params.FilterDescendantsInstances = skip
			local ground = {}
			for i = 0, 5 do
				for k = 0, 5 do
					local at = box * Vector3.new((i / 5 - 0.5) * size.X, 0, (k / 5 - 0.5) * size.Z)
					local bottom = box.Position.Y - size.Y / 2
					local from = Vector3.new(at.X, bottom + math.min(size.Y * 0.5, 3), at.Z)
					local hit = workspace:Raycast(from, Vector3.new(0, -40, 0), params)
					table.insert(ground, hit and math.round((bottom - hit.Position.Y) * 1000) / 1000 or 999)
				end
			end
			local solid = false
			for _, p in m:GetDescendants() do
				solid = solid or p:IsA("BasePart") and p.CanCollide
			end
			table.insert(list, name)
			local r = {}
			for i, g in ground do
				r[i] = g == 999 and "x" or string.format("%.2f", g)
			end
			local up, front = box.UpVector, box.LookVector
			local at = box.Position
			log(string.format("PLACE %s %s at %.2f %.2f %.2f size %.2f %.2f %.2f up %.3f %.3f %.3f yaw %.1f solid %s ground %s path %s", where, name,
				at.X, at.Y, at.Z, size.X, size.Y, size.Z, up.X, up.Y, up.Z, math.deg(math.atan2(-front.X, -front.Z)), solid and "1" or "0",
				table.concat(r, ","), string.gsub(string.sub(m:GetFullName(), 11), " ", "_")))
			if #list % 40 == 0 then
				task.wait()
			end
		end
	end
	log("surveyed", where, #list)
end

if string.find(parts, "places") then
	if ReplicatedStorage:FindFirstChild("PlazaPreview") then
		task.wait(8)
		survey("Plaza", workspace)
	else
		task.wait(4)
		survey("Outpost", workspace)
		for _, mapId in Config.MapOrder do
			local ready = os.clock() + 30
			while State.Get("State") ~= "Lobby" and os.clock() < ready do
				task.wait(0.25)
			end
			State.Set("Map", mapId)
			GameService.StartRun()
			task.wait(10)
			survey(mapId, workspace)
			GameService.EndGame(false)
			GameService.ToOutpost()
			task.wait(2)
		end
	end
end
log("DONE")
task.wait(1)
pcall(function()
	game:GetService("StudioTestService"):EndTest("audit done")
end)
