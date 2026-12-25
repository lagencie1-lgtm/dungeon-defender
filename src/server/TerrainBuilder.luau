-- Real terrain for the battlefields (6A world guide): ground with height and no edge, cliff walls around the
-- play area, a backdrop on the horizon, sunken lava, a bordered path. Gameplay still uses the invisible
-- Ground/Path parts of MapBuilder for clicks; this only shapes what you see.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MaterialService = game:GetService("MaterialService")
local Config = require(ReplicatedStorage.Shared.Config)
local GroundLooks = require(ReplicatedStorage.Shared.GroundLooks)
local MapLayouts = require(script.Parent.MapLayouts)

local TerrainBuilder = {}
local M = Enum.Material

-- Roblox draws a terrain surface 2 studs above the top of a filled block (measured: a block filled to y = 0 shows
-- its ground at y = 2.0; filled to -2 it shows at 0.02). Everything here is written as "top at y", and the game
-- (spawns, the click ground, defenders, enemies) expects flat ground at y = 0, so every fill goes 2 studs lower.
-- Ground.luau measures the real surface for everything that isn't flat.
local SINK = Vector3.new(0, -2, 0)
local sunk = setmetatable({}, {
	__index = function(_, key)
		local real = workspace.Terrain
		if key == "FillBlock" then
			return function(_, cframe, size, material)
				real:FillBlock(cframe + SINK, size, material)
			end
		elseif key == "FillBall" then
			return function(_, center, radius, material)
				real:FillBall(center + SINK, radius, material)
			end
		elseif key == "FillCylinder" then
			return function(_, cframe, height, radius, material)
				real:FillCylinder(cframe + SINK, height, radius, material)
			end
		end
		local value = real[key]
		if type(value) == "function" then
			return function(_, ...)
				return value(real, ...)
			end
		end
		return value
	end,
	__newindex = function(_, key, value)
		workspace.Terrain[key] = value
	end,
})
local function terrain()
	return sunk
end

-- deterministic random so every server builds the same map
local function rngFor(seed)
	return Random.new(seed)
end

-- a cliff wall around the play area: overlapping rock balls, higher towards the outside
local function cliffs(rng, material, topMaterial)
	local t = terrain()
	local half = Config.MapSize / 2
	local function wallAt(x, z)
		local h = rng:NextNumber(14, 30)
		t:FillBall(Vector3.new(x, h * 0.35, z), h * 0.7, material)
		if rng:NextNumber() < 0.35 then
			t:FillBall(Vector3.new(x + rng:NextNumber(-6, 6), h * 0.9, z + rng:NextNumber(-6, 6)), h * 0.35, topMaterial)
		end
	end
	for x = -half.X - 10, half.X + 10, 12 do
		wallAt(x, -half.Y - 16 - rng:NextNumber(0, 8))
		wallAt(x, half.Y + 16 + rng:NextNumber(0, 8))
	end
	for z = -half.Y - 10, half.Y + 10, 12 do
		wallAt(-half.X - 16 - rng:NextNumber(0, 8), z)
		wallAt(half.X + 16 + rng:NextNumber(0, 8), z)
	end
end

-- a cone-shaped mountain far away, made of stacked discs
local function mountain(center, radius, height, material, craterMaterial)
	local t = terrain()
	local steps = 10
	for i = 0, steps - 1 do
		local f = i / steps
		local r = radius * (1 - f) ^ 1.15 + 6
		t:FillCylinder(CFrame.new(center + Vector3.new(0, f * height + height / steps / 2, 0)), height / steps + 1, r, material)
	end
	if craterMaterial then
		t:FillCylinder(CFrame.new(center + Vector3.new(0, height - 2, 0)), 6, radius * 0.14 + 4, craterMaterial)
	end
end

-- Apply the palette even if a variant is unavailable. Reuse valid overrides across maps.
local overridden = {}
local function applyLooks(theme)
	local looks = GroundLooks.Themes[theme]
	local t = terrain()
	for material in overridden do
		if not looks[material] then
			MaterialService:SetBaseMaterialOverride(material, "")
			overridden[material] = nil
		end
	end
	for material, texture in looks do
		local name = "HTD_" .. texture
		local variant = MaterialService:GetMaterialVariant(material, name)
		if variant and overridden[material] ~= name then
			MaterialService:SetBaseMaterialOverride(material, name)
			overridden[material] = name
		end
		local own = GroundLooks.Colors[texture]
		-- This tint is also what low-detail clients see when Roblox omits the image.
		t:SetMaterialColor(material, variant and GroundLooks.Tint(texture, theme) or own)
	end
end

-- wipes the battlefield's terrain only (the Outpost has its own terrain far away and keeps it)
local function clearBattlefield()
	terrain():FillBlock(CFrame.new(0, 100, 0), Vector3.new(980, 280, 980), M.Air)
end

-- away from every road's camp (MapBuilder sets TerrainBuilder.Camps before it builds; `camp` is the first)
local function farFromCamps(pos, camp, reach)
	for _, c in TerrainBuilder.Camps or { camp } do
		if (pos - c).Magnitude <= reach then
			return false
		end
	end
	return true
end

local function farFromPath(pos, margin)
	return Config.DistanceToPath(pos) > Config.PathWidth / 2 + margin
end

-- the band along the field's edge, at the foot of the cliffs. Loose boulders belong there and nowhere else: the
-- floor inside stays clean (reviews/maps/placement-rules.md, rule 1)
local function border(pos)
	local half = Config.MapSize / 2
	return math.abs(pos.X) > half.X - 16 or math.abs(pos.Z) > half.Y - 16
end

-------------------------------------------------------------------------------
-- The designed layout (MapLayouts): raised ground, channels, rock masses and a lane that climbs.
-- Everything stays solid terrain (no caves, no overhangs): Ground.At sees one surface everywhere, so defenders and
-- enemies always stand on what you see.
-------------------------------------------------------------------------------
-- A flat-topped plateau of `top` material. Measured in the terrain lab (scripts/terrain_lab.py), for a block
-- filled 4 high with its edge at x: on grass and the ash floors the ground is 0 at x - 4, 1.0 at x - 1, 2.0 at x and
-- only reaches 4.0 at x + 4 (an 8-stud bevel centred on the edge); the caves' smooth floor is 4.0 at x and falls to 0
-- at x - 4. No rock skirt any more: it only pushed the foot of the slope 3 studs further out. The bevel is covered
-- by the retaining walls' flagstone rim instead (MapBuilder; `layout.WallOut` = how far outside the edge they stand).
-- `p.Round` rounds its corners (hills; built floors stay square).
local function plateau(p, top)
	local t = terrain()
	local w, d = p.X1 - p.X0, p.Z1 - p.Z0
	local cx, cz = (p.X0 + p.X1) / 2, (p.Z0 + p.Z1) / 2
	local r = math.min(p.Round or 0, w / 2 - 1, d / 2 - 1)
	-- the shape: BLOCKS only (a filled disc stands up to 1.5 studs higher than a block filled to the same height,
	-- and shaving the top with an Air block halves it: both measured). Rounded corners are three crossing blocks,
	-- an eight-sided outline that the terrain's own smoothing rounds off.
	local function shape(topY, bottomY, material)
		local mid, height = (topY + bottomY) / 2, topY - bottomY
		if r <= 0 then
			t:FillBlock(CFrame.new(cx, mid, cz), Vector3.new(w, height, d), material)
			return
		end
		t:FillBlock(CFrame.new(cx, mid, cz), Vector3.new(w, height, d - r * 2), material)
		t:FillBlock(CFrame.new(cx, mid, cz), Vector3.new(w - r * 2, height, d), material)
		t:FillBlock(CFrame.new(cx, mid, cz), Vector3.new(w - r * 0.6, height, d - r * 0.6), material)
	end
	-- (a new material only replaces empty voxels: dig the body out of the ground, then fill it)
	shape(p.H, -2, M.Air)
	shape(p.H, -2, top)
end

-- A river, lava stream or canal along a line of points. Built from WHOLE blocks only: thin fills (a 1.6-stud rim,
-- a 2-stud layer of water) do not do what they say on a 4-stud voxel grid. Measured in the terrain lab
-- (scripts/terrain_lab.py): the old recipe of thin discs left a cobble ridge 1.8 studs HIGH and no water at all.
--   banks   the top layer either side of the channel becomes `rim`
--   trench  dug `c.Width` wide, with a `bed` whose surface lies at bedY
--   liquid  filled up to liquidY (water shows exactly where it is filled to; nil = the bed itself is the lava)
local function channel(c, bed, rim, bedY, liquid, liquidY, cutOnly)
	local t = terrain()
	local points = c.Points
	local function all(width, top, bottom, material)
		local mid, height = (top + bottom) / 2, top - bottom
		for i = 1, #points - 1 do
			local a, b = points[i], points[i + 1]
			local centre = (a + b) / 2
			-- each stretch reaches a third of its width past its ends, which closes the bends (the line only turns
			-- gently). No discs at the joints: a filled disc stands higher than a block filled to the same height.
			t:FillBlock(CFrame.lookAt(Vector3.new(centre.X, mid, centre.Z), Vector3.new(b.X, mid, b.Z)),
				Vector3.new(width, height, (b - a).Magnitude + width * 0.66), material)
		end
	end
	if not cutOnly then
		all(c.Width + 6, 2, -4, M.Air)
		all(c.Width + 6, 0, -4, rim)
	end
	all(c.Width, 12, -9, M.Air)
	all(c.Width + 4, bedY, -16, bed)
	if liquid then
		all(c.Width, liquidY + 2, bedY, liquid) -- (+2: a liquid is not lifted like solid ground is)
	end
end

-- the lane: a kerb with the road inside, following the layout's height profile (ramps onto plateaus, dams across
-- channels). One block per run of equal height, so flat stretches are single fills like before.
-- (every road of the map: a second road's own stretch is laid after the first, up to where it joins it)
local function laneOf(layout, kerb, road, points)
	local t = terrain()
	local samples = MapLayouts.LaneProfile(layout, points)
	for _, pass in { { Config.PathWidth + 5, kerb, 0.1 }, { Config.PathWidth, road, 0.2 } } do
		local width, material, lift = pass[1], pass[2], pass[3]
		local i = 1
		while i <= #samples do
			local first = samples[i]
			local j = i
			while samples[j + 1] and samples[j + 1].Segment == first.Segment and samples[j + 1].Y == first.Y do
				j += 1
			end
			local last = samples[j]
			local a, b = points[first.Segment], points[first.Segment + 1]
			local dir = first.Direction
			-- the first and last run of a segment reach half a road past its ends, so corners are whole
			local from = first.Position - dir * ((first.Position - a).Magnitude < 0.01 and width / 2 or 0)
			local to = last.Position + dir * 2
			if (to - a).Magnitude >= (b - a).Magnitude - 0.01 then
				to = b + dir * width / 2
			end
			local mid = (from + to) / 2 + Vector3.new(0, first.Y, 0)
			local length = (to - from).Magnitude
			local along = CFrame.lookAt(mid, mid + dir)
			t:FillBlock(along + Vector3.new(0, 3.5, 0), Vector3.new(width, 13, length), M.Air) -- room over the road
			t:FillBlock(along + Vector3.new(0, lift - 3.1, 0), Vector3.new(width, 6.2, length), material)
			i = j + 1
		end
	end
end

local function lane(layout, kerb, road)
	for _, points in Config.Roads or { Config.Path } do
		laneOf(layout, kerb, road, points)
	end
end

-- a bridge's abutment: solid ground from bank to bank, 18.6 wide (the deck and both parapets stand on it).
-- Where the lane crosses, the lane is laid over it afterwards.
local function abutment(b, material)
	local t = terrain()
	local along = CFrame.lookAt(b.At, b.At + b.Along)
	t:FillBlock(along + Vector3.new(0, 3.5, 0), Vector3.new(18.6, 13, 17), M.Air)
	t:FillBlock(along + Vector3.new(0, -3, 0), Vector3.new(18.6, 6.2, 17), material)
end

-- The rise outside the field's outline (MapOutline, MapLayouts.RiseAt): ground that climbs away from the field in
-- steps, so the battlefield is a valley, a crater or a cave and not a rectangle of floor. Each step has a rock face
-- (its first MapLayouts.Face studs) and a tread of `top` (grass, ash, cave floor) behind it. Built one 4-stud cell
-- at a time on the terrain's own grid (runs of equal height and material are one block), so every step is a whole
-- number of cells and the first one starts exactly on the outline. Nothing on it can be built on: TowerService and
-- the build ghost refuse anything within MapOutline.BuildStop of the outline.
local RISE_REACH = 48 -- how far beyond the old rectangle it is built
local function rise(layout, top, face)
	if not layout.Border then
		return
	end
	local t = terrain()
	local half = Config.MapSize / 2
	local first, last = -half.X - RISE_REACH + 2, half.X + RISE_REACH - 2
	for z = -half.Y - RISE_REACH + 2, half.Y + RISE_REACH - 2, 4 do
		local from, height, material = first, 0, nil
		for x = first, last + 4, 4 do
			local h, kind = 0, nil
			if x <= last then
				local height_, _, isFace = MapLayouts.RiseAt(layout, x, z)
				h, kind = height_, isFace and face or top
			end
			if h ~= height or (h > 0 and kind ~= material) then
				if height > 0 then
					local a, b = from - 2, x - 2
					local block = CFrame.new((a + b) / 2, (height - 2) / 2, z)
					local size = Vector3.new(b - a, height + 2, 4)
					t:FillBlock(block, size, M.Air) -- (a new material only replaces empty voxels)
					t:FillBlock(block, size, material)
				end
				from, height, material = x, h, kind
			end
		end
	end
end

-- The backdrop (map beauty, 2026-12-08): the world goes on beyond the rise. The blind judge gave every map's edges
-- 2-3 of 10: past the rise's last step (about 46 studs out, 30-50 high) the ground fell back to the flat plain, a
-- bare slope against the sky. Two rows of big overlapping hills (balls sunk so only their crowns show) stand on the
-- rise's far edge, higher in the outer row: wooded hills round the Forest's valley, the crater rim round Magma.
-- Rivers keep a way out: no hill within reach of a channel's line carried on past its ends.
-- (round 6, 2026-12-10: the blind judge on every map's edges, take beauty6: "an even ring", "a stack of rock rings",
-- "a backdrop wrapped around an arena". `opts.Gap` = { Bearing, Width } (degrees, 0 = east, 90 = north, as the map
-- tour logs the camera): rows marked `Gap` leave that sector open, so the eye sees past the rim to the far row;
-- `opts.GapFill` is filled down the far row's face in the gap (Magma: a lava fall). A row with `Stagger` gives each
-- hill a shoulder hill beside it at another height, so the skyline steps instead of repeating one crown.)
local function bearingOf(pos)
	return math.deg(math.atan2(-pos.Z, pos.X))
end
local function inGap(gap, pos)
	if not gap then
		return false
	end
	local d = (bearingOf(pos) - gap.Bearing + 540) % 360 - 180
	return math.abs(d) < gap.Width / 2
end
local function backdrop(layout, rng, rows, opts)
	opts = opts or {}
	if not layout.Border then
		return
	end
	local t = terrain()
	local half = Config.MapSize / 2
	-- each channel's line, carried 200 studs on past both ends (where its gorge leaves the field)
	local lines = {}
	for _, c in layout.Channels do
		local p = c.Points
		local first = p[1] + (p[1] - p[2]).Unit * 200
		local last = p[#p] + (p[#p] - p[#p - 1]).Unit * 200
		table.insert(lines, { first, p[1] })
		table.insert(lines, { p[#p], last })
	end
	local function nearRiver(pos, room)
		for _, l in lines do
			local a, b = l[1], l[2]
			local ab = b - a
			local f = math.clamp((pos - a):Dot(ab) / ab:Dot(ab), 0, 1)
			local q = a + ab * f
			if (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(q.X, 0, q.Z)).Magnitude < room then
				return true
			end
		end
		return false
	end
	for _, row in rows do
		-- round the rectangle the rise fills, `row.Out` studs beyond its far edge, a hill every `row.Every` studs
		local hx, hz = half.X + 48 + row.Out, half.Y + 48 + row.Out
		local perimeter = 4 * (hx + hz)
		local count = math.floor(perimeter / row.Every)
		for i = 1, count do
			local f = (i - 1 + rng:NextNumber(-0.3, 0.3)) / count * perimeter
			local x, z
			if f < 2 * hx then
				x, z = -hx + f, -hz
			elseif f < 2 * hx + 2 * hz then
				x, z = hx, -hz + (f - 2 * hx)
			elseif f < 4 * hx + 2 * hz then
				x, z = hx - (f - 2 * hx - 2 * hz), hz
			else
				x, z = -hx, hz - (f - 4 * hx - 2 * hz)
			end
			-- (corners pulled in a little: a rectangle of hills reads as a rectangle)
			local pull = (math.abs(x) > hx - 30 and math.abs(z) > hz - 30) and 0.9 or 1
			local pos = Vector3.new(x * pull + rng:NextNumber(-8, 8), 0, z * pull + rng:NextNumber(-8, 8))
			local r = rng:NextNumber(row.R[1], row.R[2])
			-- never inside the camera's reach (MapLayouts.CameraLine: the first 30 studs outside the outline stay under
			-- the run camera's line): pushed outward until the hill's foot is past it, plus a margin
			local reach = MapLayouts.CameraLine.Reach + 6
			for _ = 1, 30 do
				if MapLayouts.Outside(layout, pos.X, pos.Z) - r * 1.12 >= reach then
					break
				end
				pos += Vector3.new(pos.X, 0, pos.Z).Unit * 4
			end
			local open = row.Gap and inGap(opts.Gap, pos)
			if not nearRiver(pos, r + 10) and not open then
				local crown = rng:NextNumber(row.H[1], row.H[2]) -- the hill's top, studs over the plain
				t:FillBall(pos + Vector3.new(0, crown - r, 0), r, row.Material)
				if row.Stagger then
					local out = Vector3.new(pos.X, 0, pos.Z).Unit
					local side = Vector3.new(-out.Z, 0, out.X) * (rng:NextNumber() < 0.5 and -1 or 1)
					local r2 = r * rng:NextNumber(0.5, 0.75)
					local crown2 = crown * rng:NextNumber(0.55, 1.35)
					t:FillBall(pos + side * r * 0.8 + out * r * 0.3 + Vector3.new(0, crown2 - r2, 0), r2, row.Material)
				end
				if row.Face and rng:NextNumber() < 0.55 then
					-- a rock shoulder showing on the field's side
					local inward = -Vector3.new(pos.X, 0, pos.Z).Unit
					t:FillBall(pos + inward * r * 0.55 + Vector3.new(0, crown * 0.45 - r * 0.45, 0), r * 0.55, row.Face)
				end
			end
		end
	end
	if opts.Gap and opts.GapFill then
		-- down the far row's inner face in the gap: a falling column of balls, from near its crown to the plain
		local a = math.rad(opts.Gap.Bearing)
		local dir = Vector3.new(math.cos(a), 0, -math.sin(a))
		local far = rows[#rows]
		local reachOut = math.max(half.X, half.Y) + 48 + far.Out
		for i = 0, 9 do
			local f = i / 9
			local pos = dir * (reachOut - 20 + f * 10) + Vector3.new(0, far.H[1] * (1 - f) * 0.85, 0)
			t:FillBall(pos, 7 - f * 2, opts.GapFill)
		end
	end
end

-- everything in the layout except the lane (call before the lane and before anything scattered)
local function shapeLayout(layout, look)
	local t = terrain()
	rise(layout, look.RiseTop or look.Mass, look.RiseFace or look.Mass)
	for _, m in layout.Masses do
		-- a solid mound of stacked discs: a wide foot, a blunt top
		local steps = math.max(4, math.floor(m.H / 2.5))
		for i = 0, steps - 1 do
			local f = i / steps
			t:FillCylinder(CFrame.new(m.At + Vector3.new(0, f * m.H + m.H / steps / 2, 0)), m.H / steps + 1,
				m.Radius * (1 - f) ^ 0.8 + 3, look.Mass)
		end
	end
	for _, p in layout.Plateaus do
		plateau(p, look.Top)
	end
	for _, c in layout.Channels do
		channel(c, look.Bed, look.Rim, look.BedY, look.Liquid, look.LiquidY)
	end
	-- a channel that runs INTO another (`Joins`, like the furnace's slag run into the lava river) is cut once more
	-- after all of them, so the other's stone rim does not dam it where they meet
	for _, c in layout.Channels do
		if c.Joins then
			channel(c, look.Bed, look.Rim, look.BedY, look.Liquid, look.LiquidY, true)
		end
	end
	for _, b in layout.Bridges or {} do
		abutment(b, look.Kerb)
	end
	-- footpaths: a strip of the kerb's packed earth, laid the way the lane is (dug from above the ground, filled a
	-- tenth of a stud proud of it). Measured in the terrain lab: a strip filled exactly level with the ground does
	-- not show at all (4 wide) or only its middle (8 wide); filled 0.1 proud, a strip written 4 wide shows about 7
	-- wide, and one written 2 wide does not show. Flat and smooth, so defenders can stand on it.
	for _, path in layout.Paths or {} do
		for i = 1, path.Stones and 0 or #path.Points - 1 do
			local a, b = path.Points[i], path.Points[i + 1]
			local mid = (a + b) / 2
			local strip = CFrame.lookAt(mid, Vector3.new(b.X, mid.Y, b.Z))
			local length = (b - a).Magnitude
			t:FillBlock(strip + Vector3.new(0, 3.5, 0), Vector3.new(path.Width, 13, length), M.Air)
			t:FillBlock(strip + Vector3.new(0, -3, 0), Vector3.new(path.Width, 6.2, length), look.Kerb)
		end
	end
end

-- Worn road shoulders (map beauty round 9, 2026-12-10): every blind judge, every map, picture 2: "the road meets the
-- floor at a hard seam, it looks laid on top". The floor's own surface voxels next to the lane are repainted in
-- `shoulder` along a band whose width wanders with noise (about 2 to 9 studs past the kerb), plus loose patches a
-- little further out. Only the material changes, never the occupancy: the ground stays where Ground.At says.
local function shoulders(floor, shoulder, seed)
	local t = terrain()
	local half = Config.MapSize / 2
	local region = Region3.new(Vector3.new(-half.X - 8, -8, -half.Y - 8), Vector3.new(half.X + 8, 40, half.Y + 8))
		:ExpandToGrid(4)
	local mats, occ = t:ReadVoxels(region, 4)
	local size = mats.Size
	local corner = region.CFrame.Position - region.Size / 2
	local road = Config.PathWidth / 2 + 2.5 -- the lane's kerb edge
	local changed = 0
	for ix = 1, size.X do
		for iz = 1, size.Z do
			local x = corner.X + (ix - 0.5) * 4
			local z = corner.Z + (iz - 0.5) * 4
			local d = Config.DistanceToPath(Vector3.new(x, 0, z))
			local edge = road + 5.5 + math.noise(x / 11, z / 11, seed) * 7
			local patch = d < road + 18 and math.noise(x / 7, z / 7, seed + 3.7) > 0.32
			if d > road - 1 and (d < edge or patch) then
				-- the top two filled voxels of the column (the surface one and the one it blends with)
				local done = 0
				for iy = size.Y, 1, -1 do
					if occ[ix][iy][iz] > 0 then
						if mats[ix][iy][iz] == floor then
							mats[ix][iy][iz] = shoulder
							changed += 1
						end
						done += 1
						if done == 2 then
							break
						end
					end
				end
			end
		end
	end
	t:WriteVoxels(region, 4, mats, occ)
	print("Terrain: road shoulders", changed)
end

-------------------------------------------------------------------------------
-- Magma Fortress
-------------------------------------------------------------------------------
function TerrainBuilder.Magma(map, camp, layoutTheme)
	local t = terrain()
	clearBattlefield()
	local rng = rngFor(11)
	local half = Config.MapSize / 2

	-- the ground: a wide basalt plain with no edge in sight (top at y = 0)
	t:FillBlock(CFrame.new(0, -6, 0), Vector3.new(900, 12, 900), M.Sand) -- smooth (see GroundLooks), painted as ash
	-- lighter ash patches so the floor isn't one flat colour
	for _ = 1, 40 do
		-- flat discs that only recolour the surface (balls made grey bumps)
		local pos = Vector3.new(rng:NextNumber(-half.X, half.X), -1, rng:NextNumber(-half.Y, half.Y))
		t:FillCylinder(CFrame.new(pos), 2, rng:NextNumber(5, 10), M.Salt)
	end

	-- the path: a cobbled border with packed ground inside, so it reads at a glance
	-- (grey cobbles inside a dark basalt kerb: the path never looks like lava on this red map)
	local layout = MapLayouts.For(layoutTheme or "Magma") or MapLayouts.Magma -- (maps 4 and 5: their own layout)
	-- (the crater's terraces: rough ash treads, red cliff faces)
	shapeLayout(layout, { Top = M.Salt, Skirt = M.Slate, Bed = M.CrackedLava, BedY = -1.6, Rim = M.Basalt, Mass = M.Rock, Kerb = M.Salt,
		RiseTop = M.Basalt, RiseFace = M.Basalt }) -- (round 6: the faces in ash too; red faces between ash treads read
		-- as "rippled red stripes" in the overview)
	-- (kerb: the ash floor itself, map beauty round 3: the pale basalt kerb read as the route and the dark road
	-- beside it as ground; the road is lifted (GroundLooks.ThemeLift). Tried and dropped: the pale paving as the road,
	-- take beauty4c, judged no better)
	lane(layout, M.Sand, M.Cobblestone)
	-- (round 9 tried worn shoulders here, take beauty13: they hardly show at 4-stud voxels, grade no better, dropped)
	-- shoulders(M.Sand, M.Salt, 1.3) -- soot and dark ash on the shoulders
	-- the crater rim: red cliffs with basalt crowns
	backdrop(layout, rngFor(113), {
		-- (round 6c tried low basalt shelves on the rise itself, take beauty8c: they hardly show, edges stayed 3, dropped)
		{ Out = 6, Every = 30, R = { 26, 36 }, H = { 34, 62 }, Material = M.Rock, Face = M.Basalt, Gap = true, Stagger = true },
		{ Out = 40, Every = 40, R = { 40, 56 }, H = { 56, 100 }, Material = M.Basalt, Face = M.Rock, Gap = true, Stagger = true },
		-- (map beauty round 3: the caldera's far wall, so the rim never ends against the sky)
		{ Out = 100, Every = 56, R = { 60, 80 }, H = { 110, 150 }, Material = M.Basalt, Face = M.Rock },
	}, { Gap = { Bearing = 157, Width = 34 }, GapFill = M.CrackedLava }) -- (157: where the run camera looks)

	-- (the lava is the river now, MapLayouts: the old scattered pools were thin fills that came out as rock bumps)
	local tries

	-- basalt boulders that give the floor shape (never on the path or the spawn)
	local rocks = 0
	tries = 0
	while rocks < 12 and tries < 600 do
		tries += 1
		local pos = Vector3.new(rng:NextNumber(-half.X + 6, half.X - 6), 0, rng:NextNumber(-half.Y + 6, half.Y - 6))
		if border(pos) and MapLayouts.Flat(layout, pos, 6) and farFromPath(pos, 10) and (pos - Config.SpawnPoint).Magnitude > 16 and farFromCamps(pos, camp, 16) then
			local r = rng:NextNumber(2.5, 5.5)
			t:FillBall(pos + Vector3.new(0, r * 0.25, 0), r, rng:NextNumber() < 0.7 and M.Basalt or M.Rock)
			rocks += 1
		end
	end

	-- cliff walls around the battlefield (the crater's own wall when the map has an outline: these lumps stood
	-- up to 20 studs high right at the field's edge, where they pushed the camera in) and volcanoes on the horizon
	if not layout.Border then
		cliffs(rng, M.Basalt, M.Rock)
	end
	mountain(Vector3.new(-230, 0, -260), 140, 150, M.Basalt, M.CrackedLava)
	mountain(Vector3.new(200, 0, -300), 170, 190, M.Basalt, M.CrackedLava)
	mountain(Vector3.new(320, 0, 120), 130, 120, M.Rock, nil)
	mountain(Vector3.new(-320, 0, 180), 120, 110, M.Basalt, nil)
	-- a lava river winding around the outside, between the cliffs and the volcanoes
	for i = 0, 70 do
		local a = i / 70 * math.pi * 2
		local pos = Vector3.new(math.cos(a) * (half.X + 70), 0, math.sin(a) * (half.Y + 70))
		t:FillBall(pos + Vector3.new(0, 1, 0), 9, M.Air)
		t:FillCylinder(CFrame.new(pos + Vector3.new(0, -3.5, 0)), 3, 8, M.CrackedLava)
	end

	-- terrain colours: warm basalt, cobbles that stand out from the ground
	t:SetMaterialColor(M.Basalt, Color3.fromRGB(104, 88, 82))
	t:SetMaterialColor(M.Slate, Color3.fromRGB(128, 112, 104))
	t:SetMaterialColor(M.Cobblestone, Color3.fromRGB(128, 112, 100))
	t:SetMaterialColor(M.Ground, Color3.fromRGB(178, 136, 98))
	t:SetMaterialColor(M.Rock, Color3.fromRGB(92, 80, 78))
	t:SetMaterialColor(M.CrackedLava, Color3.fromRGB(255, 120, 40))
	-- painted looks (the painting has its own colours, so no tint)
	applyLooks("Magma")
	map:SetAttribute("GroundTheme", "Magma")
end

-------------------------------------------------------------------------------
-- Cursed Forest
-------------------------------------------------------------------------------
function TerrainBuilder.Forest(map, camp, layoutTheme)
	local t = terrain()
	clearBattlefield()
	local rng = rngFor(7)
	local half = Config.MapSize / 2

	-- a meadow with no edge in sight (top at y = 0)
	t:FillBlock(CFrame.new(0, -6, 0), Vector3.new(900, 12, 900), M.Grass)
	-- (no random soil patches any more: from above they were dark blots on a clean lawn)

	-- the path: packed sandy dirt inside a cobbled kerb (leafy soil read as a red carpet in the violet light)
	-- a cobbled road with a packed-earth verge (the old orange dirt road read as a red carpet on the phone)
	local layout = MapLayouts.For(layoutTheme or "Forest") or MapLayouts.Forest -- (maps 4 and 5: their own layout)
	-- (the valley side: grass terraces with mossy rock faces)
	shapeLayout(layout, { Top = M.Grass, Skirt = M.Rock, Bed = M.Mud, BedY = -3, Rim = M.Cobblestone, Liquid = M.Water, LiquidY = -1.1, Mass = M.Rock,
		Kerb = M.Mud, RiseTop = M.Grass, RiseFace = M.Rock })
	lane(layout, M.Mud, M.Cobblestone)
	-- (round 9 tried worn shoulders here, take beauty13: they hardly show at 4-stud voxels, grade no better, dropped)
	-- shoulders(M.Grass, M.Mud, 2.1) -- worn earth into the grass
	-- wooded hills round the valley (MapBuilder masses trees on them)
	backdrop(layout, rngFor(71), {
		-- (round 5: the first hills in the canopy too; beauty6 judge: "broad, empty green slopes in front" of the wood)
		-- (round 6c tried copses on the rise itself, take beauty8c: edges +0.5 but light, colour and readability fell, dropped)
		{ Out = 8, Every = 34, R = { 30, 42 }, H = { 34, 58 }, Material = M.LeafyGrass, Face = M.Rock, Stagger = true },
		{ Out = 46, Every = 44, R = { 44, 60 }, H = { 52, 92 }, Material = M.LeafyGrass, Face = M.Rock, Stagger = true },
		-- (map beauty round 3: a far, higher ridge behind the hills, so the valley never ends against the sky; the blind
		-- judge, take beauty3: "the green terrain cuts off abruptly ... a model on a tabletop")
		-- (round 4: the far ridge in a canopy material, dark green, so from the overview the forest goes on over it
		-- instead of ending at bare green slopes)
		{ Out = 104, Every = 58, R = { 62, 82 }, H = { 96, 128 }, Material = M.LeafyGrass, Face = M.Rock },
	})

	local tries

	-- mossy boulders
	local rocks = 0
	tries = 0
	while rocks < 8 and tries < 600 do
		tries += 1
		local pos = Vector3.new(rng:NextNumber(-half.X + 6, half.X - 6), 0, rng:NextNumber(-half.Y + 6, half.Y - 6))
		if border(pos) and MapLayouts.Flat(layout, pos, 6) and farFromPath(pos, 10) and (pos - Config.SpawnPoint).Magnitude > 16 and farFromCamps(pos, camp, 16) then
			local r = rng:NextNumber(2, 4.5)
			t:FillBall(pos + Vector3.new(0, r * 0.2, 0), r, M.Rock)
			rocks += 1
		end
	end

	-- grassy, rocky hills around the battlefield and rolling hills on the horizon
	-- (the valley side itself when the map has an outline, MapLayouts.Border)
	if not layout.Border then
		cliffs(rng, M.Grass, M.Rock)
	end
	mountain(Vector3.new(-240, 0, -270), 160, 90, M.Grass, nil)
	mountain(Vector3.new(220, 0, -290), 180, 110, M.Grass, nil)
	mountain(Vector3.new(330, 0, 130), 140, 80, M.Rock, nil)
	mountain(Vector3.new(-330, 0, 170), 130, 70, M.Grass, nil)

	t:SetMaterialColor(M.Grass, Color3.fromRGB(86, 120, 64))
	t:SetMaterialColor(M.LeafyGrass, Color3.fromRGB(52, 82, 44)) -- the far wood's canopy (round 4)
	t:SetMaterialColor(M.Mud, Color3.fromRGB(120, 92, 66))
	t:SetMaterialColor(M.Cobblestone, Color3.fromRGB(128, 120, 110))
	t:SetMaterialColor(M.Rock, Color3.fromRGB(110, 112, 104))
	t.WaterColor = Color3.fromRGB(40, 80, 90)
	t.WaterTransparency = 0.5
	t.WaterWaveSize = 0.05
	t.WaterReflectance = 0.6
	applyLooks("Forest")
	map:SetAttribute("GroundTheme", "Forest")
end

-------------------------------------------------------------------------------
-- Crystal Caves: a deep cavern floor open to the night sky, ringed by tall cave walls,
-- with glowing pools (the crystal clusters themselves are Blender models, see MapBuilder)
-------------------------------------------------------------------------------
function TerrainBuilder.Crystal(map, camp, layoutTheme)
	local t = terrain()
	clearBattlefield()
	local rng = rngFor(23)
	local half = Config.MapSize / 2

	t:FillBlock(CFrame.new(0, -6, 0), Vector3.new(900, 12, 900), M.Asphalt) -- smooth, painted as cave floor
	-- the path: smooth cobbles inside a dark rock kerb
	local layout = MapLayouts.For(layoutTheme or "Crystal") or MapLayouts.Crystal -- (maps 4 and 5: their own layout)
	-- (the cave wall: rough cave-floor treads, cave-wall faces)
	shapeLayout(layout, { Top = M.Concrete, Skirt = M.Basalt, Bed = M.Slate, BedY = -3, Rim = M.Basalt, Liquid = M.Water,
		LiquidY = -1.1, Mass = M.Basalt, Kerb = M.Concrete, RiseTop = M.Slate, RiseFace = M.Basalt })
	-- (kerb: the cave floor itself, map beauty round 3: the pale violet kerb "reads as a competing route" to the
	-- blind judge; the warm, lifted road now stands alone against the cool floor)
	lane(layout, M.Asphalt, M.Cobblestone)
	-- (round 9 tried dark shoulders here, takes beauty14/15: readability 3.5 -> 4 but edges 4 -> 3, grade no better,
	-- dropped. Slate there is Ground.Rough and refused building: use a smooth material if this comes back)
	-- shoulders(M.Asphalt, M.Concrete, 3.9)
	-- the cavern's walls beyond the stepped cave wall (map beauty round 3: the blind judge, take beauty3: "the
	-- playable floor ends abruptly against a dark expanse"): two rows of high cave-wall crowns and a far, higher one
	backdrop(layout, rngFor(131), {
		{ Out = 6, Every = 30, R = { 28, 38 }, H = { 58, 94 }, Material = M.Basalt, Face = M.Slate, Stagger = true },
		{ Out = 44, Every = 40, R = { 42, 58 }, H = { 88, 136 }, Material = M.Basalt, Stagger = true },
		{ Out = 100, Every = 56, R = { 60, 80 }, H = { 130, 160 }, Material = M.Basalt },
	})

	local tries

	-- rock spires on the floor
	local rocks = 0
	tries = 0
	while rocks < 9 and tries < 600 do
		tries += 1
		local pos = Vector3.new(rng:NextNumber(-half.X + 6, half.X - 6), 0, rng:NextNumber(-half.Y + 6, half.Y - 6))
		if border(pos) and MapLayouts.Flat(layout, pos, 6) and farFromPath(pos, 10) and (pos - Config.SpawnPoint).Magnitude > 16 and farFromCamps(pos, camp, 16) then
			local r = rng:NextNumber(2, 4)
			t:FillBall(pos + Vector3.new(0, r * 0.3, 0), r, M.Basalt)
			if rng:NextNumber() < 0.5 then
				t:FillCylinder(CFrame.new(pos + Vector3.new(0, r * 1.4, 0)), r * 2.2, r * 0.45, M.Basalt)
			end
			rocks += 1
		end
	end

	-- tall cave walls all around, and far cliffs beyond them
	-- (with an outline the stepped cave wall of MapLayouts stands where these stood, and they loom behind it:
	-- further out and taller. At the field's edge they pushed the camera in.)
	local out, low, high = 22, 30, 55
	if layout.Border then
		out, low, high = 54, 60, 90
	end
	local function wall(x, z)
		local h = rng:NextNumber(low, high)
		t:FillCylinder(CFrame.new(x, h / 2, z), h, rng:NextNumber(10, 16), M.Basalt)
		t:FillBall(Vector3.new(x + rng:NextNumber(-5, 5), h, z + rng:NextNumber(-5, 5)), rng:NextNumber(7, 11), M.Basalt)
	end
	for x = -half.X - out + 12, half.X + out - 12, 14 do
		wall(x, -half.Y - out - rng:NextNumber(0, 8))
		wall(x, half.Y + out + rng:NextNumber(0, 8))
	end
	for z = -half.Y - out + 12, half.Y + out - 12, 14 do
		wall(-half.X - out - rng:NextNumber(0, 8), z)
		wall(half.X + out + rng:NextNumber(0, 8), z)
	end
	mountain(Vector3.new(-240, 0, -270), 150, 160, M.Basalt, nil)
	mountain(Vector3.new(230, 0, -280), 170, 190, M.Basalt, nil)
	mountain(Vector3.new(320, 0, 140), 130, 140, M.Basalt, nil)
	mountain(Vector3.new(-320, 0, 170), 120, 130, M.Basalt, nil)

	t:SetMaterialColor(M.Slate, Color3.fromRGB(70, 74, 100))
	t:SetMaterialColor(M.Basalt, Color3.fromRGB(56, 52, 80))
	t:SetMaterialColor(M.Cobblestone, Color3.fromRGB(120, 118, 140))
	-- (round 6 tried darker, calmer canals and a warmer floor tint, take beauty8: the Caves fell 4 -> 3.5, dropped)
	t.WaterColor = Color3.fromRGB(60, 200, 230)
	t.WaterTransparency = 0.35
	t.WaterWaveSize = 0.03
	t.WaterReflectance = 0.4
	applyLooks("Crystal")
	map:SetAttribute("GroundTheme", "Crystal")
end

-------------------------------------------------------------------------------
-- The Outpost: a sunny meadow plateau with a dirt plaza, a cobbled ring road and hills around
-------------------------------------------------------------------------------
function TerrainBuilder.Outpost(c)
	local t = terrain()
	local rng = rngFor(3)
	t:FillBlock(CFrame.new(c + Vector3.new(0, 60, 0)), Vector3.new(420, 140, 420), M.Air)
	t:FillBlock(CFrame.new(c + Vector3.new(0, -6, 0)), Vector3.new(420, 12, 420), M.Grass)
	-- the plaza: packed dirt with a cobbled ring road and four cobbled spokes
	-- (dig the top layer out first: a new material only replaces voxels that are empty)
	t:FillCylinder(CFrame.new(c + Vector3.new(0, -2, 0)), 4, 30, M.Air)
	t:FillCylinder(CFrame.new(c + Vector3.new(0, -2, 0)), 4, 30, M.Cobblestone)
	t:FillCylinder(CFrame.new(c + Vector3.new(0, -2, 0)), 4.2, 26, M.Air)
	t:FillCylinder(CFrame.new(c + Vector3.new(0, -2, 0)), 4, 26, M.Ground)
	for _, d in { Vector3.new(0, 0, 1), Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0) } do
		t:FillBlock(CFrame.lookAt(c + d * 40 + Vector3.new(0, -0.7, 0), c + d * 60 + Vector3.new(0, -0.7, 0)), Vector3.new(8, 2.6, 22),
			M.Cobblestone)
	end
	-- Light flagstones lead from spawn to the portal between painted cobbled shoulders.
	local lane = CFrame.new(c + Vector3.new(0, -2, 4))
	t:FillBlock(lane, Vector3.new(16, 4, 64), M.Air)
	t:FillBlock(lane, Vector3.new(16, 4, 64), M.Cobblestone)
	t:FillBlock(lane, Vector3.new(8, 4, 64), M.Air)
	t:FillBlock(lane, Vector3.new(8, 4, 64), M.Limestone)
	-- a few mossy rocks and soft hills all around, higher further out
	for _ = 1, 14 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(40, 56)
		local pos = c + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		t:FillBall(pos + Vector3.new(0, 0.5, 0), rng:NextNumber(1.8, 3.2), M.Rock)
	end
	for i = 0, 40 do
		local a = i / 40 * math.pi * 2
		local d = rng:NextNumber(86, 100)
		local h = rng:NextNumber(14, 30)
		t:FillBall(c + Vector3.new(math.cos(a) * d, h * 0.2, math.sin(a) * d), h, M.Grass)
		if rng:NextNumber() < 0.3 then
			t:FillBall(c + Vector3.new(math.cos(a) * (d + 6), h * 0.7, math.sin(a) * (d + 6)), h * 0.4, M.Rock)
		end
	end
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2 + 0.3
		mountain(c + Vector3.new(math.cos(a) * 170, 0, math.sin(a) * 170), 70, rng:NextNumber(40, 70), M.Grass, nil)
	end
end

-------------------------------------------------------------------------------
-- The Watch Keep (the new Outpost): a flat courtyard of packed earth inside the walls, a cobbled avenue from the
-- spawn to the gate and a round cobbled plaza; grass outside, hills and mountains behind as the skyline.
-- Smooth materials only where people walk and stand (see GroundLooks).
-------------------------------------------------------------------------------
function TerrainBuilder.Keep(c)
	local HubLayout = require(ReplicatedStorage.Shared.HubLayout)
	local t = terrain()
	local rng = rngFor(5)
	t:FillBlock(CFrame.new(c + Vector3.new(0, 60, 0)), Vector3.new(460, 140, 460), M.Air)
	t:FillBlock(CFrame.new(c + Vector3.new(0, -6, 0)), Vector3.new(460, 12, 460), M.Grass)
	-- a new material only replaces empty voxels: dig the top layer out first, then fill it
	local function surface(cframe, size, material)
		t:FillBlock(cframe, size, M.Air)
		t:FillBlock(cframe, size, material)
	end
	local size = HubLayout.Size
	-- the courtyard stays bright meadow grass (an earth floor read as one big orange-red stain on the phone)
	local avenue = HubLayout.Avenue
	local mid = c + (avenue.From + avenue.To) / 2
	surface(CFrame.lookAt(mid + Vector3.new(0, -2, 0), c + avenue.To + Vector3.new(0, -2, 0)),
		Vector3.new(avenue.Width, 4, (avenue.From - avenue.To).Magnitude), M.Cobblestone)
	t:FillCylinder(CFrame.new(c + HubLayout.Plaza.At + Vector3.new(0, -2, 0)), 4, HubLayout.Plaza.Radius, M.Air)
	t:FillCylinder(CFrame.new(c + HubLayout.Plaza.At + Vector3.new(0, -2, 0)), 4, HubLayout.Plaza.Radius, M.Cobblestone)
	-- the forecourt of the Beacon Tower (pads and showcase stand on stone) and a path to every station
	surface(CFrame.new(c + Vector3.new(0, -2, -24)), Vector3.new(76, 4, 30), M.Cobblestone)
	for _, s in HubLayout.Stations do
		local station = Vector3.new(s.At.X, 0, s.At.Z)
		local inward = -station.Unit
		local ringAt = station + inward * (s.RingOffset or HubLayout.RingOffset)
		local from = HubLayout.Plaza.At + (ringAt - HubLayout.Plaza.At).Unit * (HubLayout.Plaza.Radius - 2)
		local to = station
		surface(CFrame.lookAt(c + (from + to) / 2 + Vector3.new(0, -2, 0), c + to + Vector3.new(0, -2, 0)),
			Vector3.new(HubLayout.PathWidth, 4, (to - from).Magnitude), M.Cobblestone)
	end
	-- a flat round of paving under every station's stone ring: where a path met the plaza at an angle the ground had a
	-- lip, and the ring lay on that lip, up to 0.8 studs over the rest of the ground (2026-12-25, measured)
	for _, s in HubLayout.Stations do
		local station = Vector3.new(s.At.X, 0, s.At.Z)
		local ringAt = c + station - station.Unit * (s.RingOffset or HubLayout.RingOffset)
		t:FillCylinder(CFrame.new(ringAt + Vector3.new(0, 1, 0)), 10, HubLayout.RingRadius + 3, M.Air)
		t:FillCylinder(CFrame.new(ringAt + Vector3.new(0, -2, 0)), 4, HubLayout.RingRadius + 3, M.Cobblestone)
	end
	-- rolling hills outside the walls, higher further out, and a ring of mountains as the far skyline
	for _ = 1, 26 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(85, 150)
		local h = rng:NextNumber(10, 22) * (d / 110)
		t:FillBall(c + Vector3.new(math.cos(a) * d, h * 0.15, math.sin(a) * d), h, M.Grass)
		if rng:NextNumber() < 0.35 then
			t:FillBall(c + Vector3.new(math.cos(a) * (d + 8), h * 0.65, math.sin(a) * (d + 8)), h * 0.4, M.Rock)
		end
	end
	-- rock cliffs breaking the hills behind the woods, so no bald hill shows over the wall
	for i = 0, 13 do
		local a = i / 14 * math.pi * 2 + rng:NextNumber(-0.12, 0.12)
		local d = rng:NextNumber(100, 135)
		local h = rng:NextNumber(26, 44)
		t:FillBall(c + Vector3.new(math.cos(a) * d, h * 0.35, math.sin(a) * d), h * 0.55, M.Rock)
		t:FillBall(c + Vector3.new(math.cos(a) * (d + 10), h * 0.2, math.sin(a) * (d + 10)), h * 0.6, M.Grass)
	end
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2 + 0.4
		mountain(c + Vector3.new(math.cos(a) * 240, 0, math.sin(a) * 230), rng:NextNumber(70, 100), rng:NextNumber(60, 95), M.Grass, nil)
	end
	TerrainBuilder.OutpostLooks()
end

-- the Trading Plaza, look B "Harbour Bazaar" (shared/PlazaLayout): a plank boardwalk on a sandstone edge, a turquoise
-- lake to the north and west (the ship and the lighthouse pier stand in it), meadow and hills to the south and east
function TerrainBuilder.Plaza(c)
	local PlazaLayout = require(ReplicatedStorage.Shared.PlazaLayout)
	local t = terrain()
	local rng = rngFor(7)
	local waterY = PlazaLayout.WaterY
	-- open water all round (the deck itself is parts: PlazaBuilder), a deep dark bed so it reads deep turquoise
	t:FillBlock(CFrame.new(c + Vector3.new(0, 60, 0)), Vector3.new(900, 140, 900), M.Air)
	t:FillBlock(CFrame.new(c + Vector3.new(0, waterY - 32, 0)), Vector3.new(900, 4, 900), M.Mud)
	t:FillBlock(CFrame.new(c + Vector3.new(0, waterY - 15, 0)), Vector3.new(900, 30, 900), M.Water)
	-- green hills behind the harbour (north, past the ship, water between) and round to the east, as in the painting;
	-- the open sea with the small ships stays to the west and south
	local landZ = PlazaLayout.LandZ
	t:FillBlock(CFrame.new(c + Vector3.new(210, waterY - 6, landZ - 215)), Vector3.new(620, 14, 430), M.Sand)
	t:FillBlock(CFrame.new(c + Vector3.new(214, -3, landZ - 225)), Vector3.new(620, 6, 430), M.Grass)
	for i = 1, 16 do
		local x = -90 + (i - 1) * 32 + rng:NextNumber(-10, 10)
		local z = landZ - rng:NextNumber(50, 130)
		t:FillBall(c + Vector3.new(x, -10, z), rng:NextNumber(26, 46), M.Grass)
	end
	-- the green coast to the east, beyond the bridge: a sandy shore, grass, low hills (trees: PlazaBuilder)
	local coastX = PlazaLayout.CoastX
	t:FillBlock(CFrame.new(c + Vector3.new(coastX + 200, waterY - 4, 0)), Vector3.new(400, 10, 900), M.Sand)
	t:FillBlock(CFrame.new(c + Vector3.new(coastX + 210, -3, 0)), Vector3.new(400, 6, 900), M.Grass)
	t:FillBlock(CFrame.new(c + Vector3.new(coastX + 16, -1, PlazaLayout.Gate.At.Z)), Vector3.new(36, 2, 14), M.Cobblestone)
	for _ = 1, 14 do
		local z = rng:NextNumber(-320, 320)
		local x = coastX + rng:NextNumber(70, 220)
		t:FillBall(c + Vector3.new(x, -6, z), rng:NextNumber(18, 34), M.Grass)
	end
	-- far islands on the horizon (north and west), small and green
	for _, isle in { { -330, 60, 30 }, { -260, 300, 22 } } do
		t:FillBall(c + Vector3.new(isle[1], waterY - 10, isle[2]), isle[3], M.Grass)
		t:FillBall(c + Vector3.new(isle[1] + 6, waterY - 6, isle[2] + 4), isle[3] * 0.55, M.Rock)
	end
	t:SetMaterialColor(M.Sand, Color3.fromRGB(222, 200, 150))
	local real = workspace.Terrain
	real.WaterColor = Color3.fromRGB(26, 138, 150) -- the painting's deep turquoise, not flat cyan
	real.WaterTransparency = 0.3
	real.WaterWaveSize = 0.15
	real.WaterWaveSpeed = 8
	real.WaterReflectance = 0.5
	TerrainBuilder.OutpostLooks()
end

-- painted looks for the Outpost's materials (while the players are in the hub)
function TerrainBuilder.OutpostLooks()
	local t = terrain()
	t:SetMaterialColor(M.Grass, Color3.fromRGB(96, 140, 70))
	t:SetMaterialColor(M.Ground, Color3.fromRGB(170, 130, 92))
	t:SetMaterialColor(M.Cobblestone, Color3.fromRGB(130, 124, 114))
	t:SetMaterialColor(M.Rock, Color3.fromRGB(110, 112, 104))
	applyLooks("Outpost")
end

return TerrainBuilder
