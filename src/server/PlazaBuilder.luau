-- Builds the Trading Plaza, look B "Harbour Bazaar" (shared/PlazaLayout.luau), in place of the Keep, when the server
-- runs in the Plaza place and Config.PlazaVersion == "Bazaar" (MapBuilder.BuildOutpost). Until a painted model is
-- uploaded its slot shows a plain stand-in of the same size, so the stalls already work; the switch stays on "Keep"
-- until the art is in.
-- 6A "nothing lies": what looks walkable is walkable (the ship's deck and the gangplank have real collision), the
-- water edge has an invisible rail (never a visible barrier), and the big models never collide on their own.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlazaLayout = require(ReplicatedStorage.Shared.PlazaLayout)
local ArtService = require(script.Parent.ArtService)

local PlazaBuilder = {}

local STONE = Color3.fromRGB(150, 140, 125)
local WOOD = Color3.fromRGB(120, 82, 52)
local PLANK = Color3.fromRGB(190, 128, 76)
local DARK_WOOD = Color3.fromRGB(86, 58, 38)
local STONE_LIGHT = Color3.fromRGB(222, 190, 140)
local ROPE = Color3.fromRGB(206, 172, 112)

local function piece(ctx, parent, model, cframe, height, standIn, solid)
	local stand
	if standIn then
		stand = ctx.part({ Name = model .. "_standin", Size = standIn, CFrame = cframe * CFrame.new(0, standIn.Y / 2, 0),
			Color = STONE, Material = Enum.Material.SmoothPlastic, CanCollide = solid ~= false, Parent = parent })
	end
	task.spawn(function()
		if ArtService.WaitModel(model, 40) then
			local look = ctx.placeModel(parent, model, cframe, height)
			if look then
				if solid == false then
					for _, p in look:GetDescendants() do
						if p:IsA("BasePart") then
							p.CanCollide = false
						end
					end
				end
				if stand then
					stand:Destroy()
				end
			end
		end
	end)
end

-- a plain parts stall in the bazaar's colours (wood, teal and cream striped awning), shown until the painted stall
-- model is uploaded (never a grey box: the weakest visible part sets the grade). `facing` looks out of the stall.
local TEAL = Color3.fromRGB(70, 196, 182)
-- each stall its own awning colour with cream, as in the painting (teal, red, green, blue, purple, rose)
-- (the stall model wears the same colours: its paint repainted per colour, Art.Textures paint_plaza_stall_<colour>,
-- art/plaza/stall_colours.py; teal is the paint's own)
local AWNINGS = { TEAL, Color3.fromRGB(222, 76, 66), Color3.fromRGB(96, 178, 84), Color3.fromRGB(70, 128, 214),
	Color3.fromRGB(150, 96, 206), Color3.fromRGB(226, 98, 150) }
local AWNING_PAINTS = { false, "red", "green", "blue", "purple", "rose" }
local CREAM = Color3.fromRGB(255, 242, 212)
local STALL_WOOD = Color3.fromRGB(198, 136, 80)
local GOODS = { -- what lies on a stall's counter, by stall (pets' eggs, potions, little crates)
	{ Color3.fromRGB(255, 214, 120), Color3.fromRGB(160, 220, 255), Color3.fromRGB(255, 160, 200) },
	{ Color3.fromRGB(200, 120, 255), Color3.fromRGB(120, 230, 160), Color3.fromRGB(255, 120, 110) },
}
-- goods on a stall's counter: the game's own pets and gear, small (blobs only until a model is in). `at` says where
-- the counter is in the stall's own space: the goods' X, the counter top Y, depth Z and their Size (1 = stand-in size)
local function stallGoods(ctx, m, facing, index, at)
	local kind = (index or 1) % 3
	local k = at.Size
	local function p(name, size, cf, color, material)
		return ctx.part({ Name = name, Size = size * k, CFrame = facing * cf, Color = color, Material = material,
			CanCollide = false, Parent = m })
	end
	local REAL = {
		[0] = { "pet_slimey", "pet_emberfox", "pet_mosskitten", "pet_babydragon", "pet_glowbug", "pet_stonepup" },
		[1] = { "gear_sword_long", "gear_staff", "gear_bow", "gear_sword_twin", "gear_sword_great", "gear_wrench" },
		[2] = { "gear_helm", "gear_hat_wizard", "gear_crown", "gear_goggles", "gear_hood", "gear_pack" },
	}
	local HEIGHT = { [0] = 1.8, [1] = 2.6, [2] = 1.4 }
	for j, x in at.X do
		local col = GOODS[(index or 1) % 2 + 1][j]
		local made
		if kind == 0 then -- eggs
			made = { p("Egg", Vector3.new(1.4, 1.4, 1.4), CFrame.new(x, at.Y + 0.7 * k, at.Z), col, Enum.Material.SmoothPlastic) }
			made[1].Shape = Enum.PartType.Ball
		elseif kind == 1 then -- potions
			made = { p("Potion", Vector3.new(1.4, 0.9, 0.9), CFrame.new(x, at.Y + 0.7 * k, at.Z) * CFrame.Angles(0, 0, math.pi / 2), col,
				Enum.Material.Glass) }
		else -- little crates
			made = { p("Box", Vector3.new(1.5, 1.2, 1.2), CFrame.new(x, at.Y + 0.6 * k, at.Z) * CFrame.Angles(0, 0.3 * j, 0), STALL_WOOD,
				Enum.Material.WoodPlanks),
				p("Lid", Vector3.new(1.6, 0.2, 1.3), CFrame.new(x, at.Y + 1.3 * k, at.Z) * CFrame.Angles(0, 0.3 * j, 0), col,
				Enum.Material.SmoothPlastic) }
		end
		for _, part in made do
			part:SetAttribute("Good", j)
		end
	end
	for j, x in at.X do
		local list = REAL[kind]
		local name = list[((index or 1) + j) % #list + 1]
		task.spawn(function()
			if ArtService.WaitModel(name, 40) and m.Parent then
				local look = ctx.placeModel(m, name, facing * CFrame.new(x, at.Y, at.Z) * CFrame.Angles(0, math.pi + (j - 2) * 0.35, 0), HEIGHT[kind] * k)
				if look then
					for _, part in look:GetDescendants() do
						if part:IsA("BasePart") then
							part.CanCollide = false
							part.CanQuery = false
						end
					end
					for _, blob in m:GetChildren() do
						if blob:IsA("BasePart") and blob:GetAttribute("Good") == j then
							blob:Destroy()
						end
					end
				end
			end
		end)
	end
end

local function codeStall(ctx, parent, facing, index)
	local m = Instance.new("Model")
	m.Name = "StallStandIn"
	local function p(name, size, cf, color, material, collide)
		return ctx.part({ Name = name, Size = size, CFrame = facing * cf, Color = color, Material = material,
			CanCollide = collide ~= false, Parent = m })
	end
	p("Counter", Vector3.new(8, 3, 2), CFrame.new(0, 1.5, -2), STALL_WOOD, Enum.Material.WoodPlanks)
	p("CounterTop", Vector3.new(8.6, 0.4, 2.6), CFrame.new(0, 3.2, -2), Color3.fromRGB(150, 104, 64), Enum.Material.Wood)
	p("Back", Vector3.new(8, 7.5, 0.6), CFrame.new(0, 3.75, 2.7), STALL_WOOD, Enum.Material.WoodPlanks)
	for _, x in { -4, 4 } do
		p("Post", Vector3.new(0.8, 8.4, 0.8), CFrame.new(x, 4.2, -2.8), STALL_WOOD, Enum.Material.Wood)
		p("Post", Vector3.new(0.8, 9.8, 0.8), CFrame.new(x, 4.9, 2.8), STALL_WOOD, Enum.Material.Wood)
	end
	local cloth = AWNINGS[(index or 1) % #AWNINGS + 1]
	for i = 0, 3 do
		local x = -3.3 + i * 2.2
		local col = i % 2 == 0 and cloth or CREAM
		p("Awning", Vector3.new(2.3, 0.4, 7.6), CFrame.new(x, 9.3, -0.2) * CFrame.Angles(-0.2, 0, 0), col,
			Enum.Material.SmoothPlastic, false)
		p("Flap", Vector3.new(2.3, 1.2, 0.25), CFrame.new(x, 8.0, -3.9), col, Enum.Material.SmoothPlastic, false)
	end
	-- dressing (round 3, painting B): a cloth in the stall's colour hung over the counter's front with a cream hem, a
	-- runner on the counter top, a painted sign board on the back wall, a shelf with three jars, rope along both sides
	p("Cloth", Vector3.new(7.6, 2.1, 0.12), CFrame.new(0, 2.25, -3.38), cloth, Enum.Material.Fabric, false)
	p("Hem", Vector3.new(7.6, 0.3, 0.14), CFrame.new(0, 1.12, -3.38), CREAM, Enum.Material.Fabric, false)
	p("Runner", Vector3.new(7.2, 0.06, 1.6), CFrame.new(0, 3.42, -2), CREAM, Enum.Material.Fabric, false)
	p("SignBoard", Vector3.new(4.6, 1.4, 0.25), CFrame.new(0, 7.1, 2.25), DARK_WOOD, Enum.Material.Wood, false)
	p("SignPaint", Vector3.new(4.0, 0.9, 0.08), CFrame.new(0, 7.1, 2.08), cloth, Enum.Material.SmoothPlastic, false)
	p("Shelf", Vector3.new(7, 0.3, 0.9), CFrame.new(0, 5.0, 1.95), Color3.fromRGB(150, 104, 64), Enum.Material.Wood, false)
	local JARS = { Color3.fromRGB(120, 200, 255), Color3.fromRGB(255, 190, 90), Color3.fromRGB(170, 230, 120) }
	for j, x in { -2.6, -1.6, 2.4 } do
		local jar = p("Jar", Vector3.new(0.9, 0.7, 0.7), CFrame.new(x, 5.6, 1.95) * CFrame.Angles(0, 0, math.pi / 2),
			JARS[(j + (index or 1)) % 3 + 1], Enum.Material.Glass, false)
		jar.Shape = Enum.PartType.Cylinder
		p("Cork", Vector3.new(0.2, 0.36, 0.36), CFrame.new(x, 6.07, 1.95), STALL_WOOD, Enum.Material.Wood, false)
	end
	for _, x in { -4, 4 } do
		for _, seg in { { -2.8, 6.4, 0, 5.8 }, { 0, 5.8, 2.8, 6.4 } } do
			local a, b = Vector3.new(x, seg[2], seg[1]), Vector3.new(x, seg[4], seg[3])
			p("Rope", Vector3.new(0.18, 0.18, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), ROPE, Enum.Material.Fabric, false)
		end
	end
	m.Parent = parent
	stallGoods(ctx, m, facing, index, { X = { -2.6, 0, 2.6 }, Y = 3.4, Z = -2, Size = 1 })
	return m
end

-- the painted stall model in a stand-in's place: its awning in the stall's own colour, the goods on its counter
local function modelStall(ctx, parent, facing, index)
	local b = PlazaLayout.Booth
	local look = ctx.placeModel(parent, b.Model, facing, b.Height)
	if not look then
		return nil
	end
	local colour = AWNING_PAINTS[(index or 1) % #AWNING_PAINTS + 1]
	if colour then
		task.spawn(function()
			local image = ArtService.Image("paint_plaza_stall_" .. colour, 30)
			if image and look.Parent then
				for _, part in look:GetDescendants() do
					if part:IsA("MeshPart") and part.TextureID ~= "" then
						part.TextureID = image
					end
				end
			end
		end)
	end
	local g = b.Goods
	local k = b.Height / g.At
	local xs = {}
	for i, x in g.X do
		xs[i] = x * k
	end
	stallGoods(ctx, look, facing, index, { X = xs, Y = g.Y * k, Z = g.Z * k, Size = g.Size })
	return look
end

-- a soft warm lantern light (no shadows: many small lights; range kept short)
local function lanternLight(ctx, parent, at)
	local glow = ctx.part({ Name = "LanternLight", Size = Vector3.new(0.5, 0.5, 0.5), CFrame = CFrame.new(at),
		Transparency = 1, CanCollide = false, CanQuery = false, Parent = parent })
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 200, 140)
	light.Range = 14
	light.Brightness = 0.7
	light.Shadows = false
	light.Parent = glow
end

local function invisible(ctx, parent, name, cframe, size)
	return ctx.part({ Name = name, Size = size, CFrame = cframe, Transparency = 1, CanQuery = false, Parent = parent })
end

-- builds the plaza into `hub` around centre `c`. Returns the stall anchors (BoothService puts its prompts on them).
function PlazaBuilder.Build(hub, c, ctx)
	task.wait(0.3)
	local spawnAt = c + PlazaLayout.Spawn
	local s = PlazaLayout.Ship
	local shipAt = c + s.At
	local spawn = ctx.part({ ClassName = "SpawnLocation", Name = "OutpostSpawn", Size = Vector3.new(10, 1, 10),
		CFrame = CFrame.lookAt(spawnAt + Vector3.new(0, 0.3, 0), Vector3.new(shipAt.X, spawnAt.Y + 0.3, shipAt.Z)),
		Transparency = 1, CanCollide = false, Enabled = true, Parent = hub })
	spawn.Duration = 0
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end

	-- the harbour deck: one warm plank floor, edge to edge (parts: real plank grain, planks running north-south)
	local hx, hz = PlazaLayout.Size.X / 2, PlazaLayout.Size.Y / 2
	ctx.part({ Name = "Boardwalk", Size = Vector3.new(PlazaLayout.Size.X, 2, PlazaLayout.Size.Y), CFrame = CFrame.new(c + Vector3.new(0, -1, 0)),
		Color = Color3.fromRGB(104, 68, 42), Material = Enum.Material.WoodPlanks, Parent = hub }) -- (shows as the seams)
	-- the planks read at phone distance: boards 2.4 wide in two warm tones, a dark seam between, end joints staggered
	local boardRng = Random.new(5)
	local nBoards = math.floor(PlazaLayout.Size.X / 2.4)
	for i = 0, nBoards - 1 do
		local x = -PlazaLayout.Size.X / 2 + 1.2 + i * 2.4
		local tone = PLANK:Lerp(i % 2 == 0 and Color3.fromRGB(214, 150, 92) or Color3.fromRGB(168, 108, 62), boardRng:NextNumber(0.35, 0.65))
		ctx.part({ Name = "Board", Size = Vector3.new(2.25, 0.1, PlazaLayout.Size.Y), CFrame = CFrame.new(c + Vector3.new(x, 0.03, 0)),
			Color = tone, Material = Enum.Material.WoodPlanks, CanCollide = false, CanQuery = false, CastShadow = false, Parent = hub })
		local joint = boardRng:NextNumber(-PlazaLayout.Size.Y / 2 + 6, PlazaLayout.Size.Y / 2 - 6)
		ctx.part({ Name = "Joint", Size = Vector3.new(2.25, 0.12, 0.15), CFrame = CFrame.new(c + Vector3.new(x, 0.04, joint)),
			Color = DARK_WOOD, Material = Enum.Material.Wood, CanCollide = false, CanQuery = false, CastShadow = false, Parent = hub })
	end
	-- the sandstone quay edge round it (outside the invisible rails), bollards on it, wooden piles under it
	local e = PlazaLayout.QuayEdge
	local g0 = PlazaLayout.Gangplank
	for _, side in {
		{ Vector3.new(0, 0, -hz - e / 2), Vector3.new(PlazaLayout.Size.X + 2 * e, 0, e), Vector3.new(1, 0, 0) },
		{ Vector3.new(0, 0, hz + e / 2), Vector3.new(PlazaLayout.Size.X + 2 * e, 0, e), Vector3.new(1, 0, 0) },
		{ Vector3.new(-hx - e / 2, 0, 0), Vector3.new(e, 0, PlazaLayout.Size.Y), Vector3.new(0, 0, 1) },
		{ Vector3.new(hx + e / 2, 0, 0), Vector3.new(e, 0, PlazaLayout.Size.Y), Vector3.new(0, 0, 1) },
	} do
		local centre, size, along = side[1], side[2], side[3]
		ctx.part({ Name = "QuayEdge", Size = Vector3.new(size.X, 3.4, size.Z), CFrame = CFrame.new(c + centre + Vector3.new(0, -1.1, 0)),
			Color = STONE_LIGHT, Material = Enum.Material.Sandstone, Parent = hub })
		local len = along.X ~= 0 and size.X or size.Z
		for d = -len / 2 + 4, len / 2 - 4, 6 do
			local at = c + centre + along * d
			ctx.part({ Name = "Pile", Shape = Enum.PartType.Cylinder, Size = Vector3.new(7, 1.4, 1.4),
				CFrame = CFrame.new(at + Vector3.new(0, -5.6, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = WOOD,
				Material = Enum.Material.Wood, CanCollide = false, CanQuery = false, Parent = hub })
		end
		for d = -len / 2 + 6, len / 2 - 6, PlazaLayout.BollardEvery do
			local at = c + centre + along * d
			local nearPlank = math.abs(at.X - (c.X + g0.From.X)) < 6 and at.Z < c.Z
			local nearGate = math.abs(at.Z - (c.Z + PlazaLayout.Gate.At.Z)) < 12 and at.X > c.X
			if not nearPlank and not nearGate then
				ctx.part({ Name = "Bollard", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 1.3, 1.3),
					CFrame = CFrame.new(at + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = DARK_WOOD,
					Material = Enum.Material.Wood, CanCollide = false, Parent = hub })
				ctx.part({ Name = "BollardRope", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 1.5, 1.5),
					CFrame = CFrame.new(at + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = ROPE,
					Material = Enum.Material.Fabric, CanCollide = false, CanQuery = false, Parent = hub })
			end
		end
	end

	-- invisible rails round the boardwalk, open where the gangplank leaves the north edge
	local g = PlazaLayout.Gangplank
	local gapW = g.Width + 1
	local westLen = (g.From.X - gapW / 2) + hx
	local eastLen = hx - (g.From.X + gapW / 2)
	for _, w in {
		{ Vector3.new(-hx - 1, 10, 0), Vector3.new(2, 20, PlazaLayout.Size.Y) },
		{ Vector3.new(hx + 1, 10, 0), Vector3.new(2, 20, PlazaLayout.Size.Y) },
		{ Vector3.new(0, 10, hz + 1), Vector3.new(PlazaLayout.Size.X, 20, 2) },
		{ Vector3.new(-hx + westLen / 2, 10, -hz - 1), Vector3.new(westLen, 20, 2) },
		{ Vector3.new(hx - eastLen / 2, 10, -hz - 1), Vector3.new(eastLen, 20, 2) },
	} do
		invisible(ctx, hub, "Rail", CFrame.new(c + w[1]), w[2])
	end

	-- the landmark: the merchant ship, its gangplank side (the model's front) towards the boardwalk
	local shipCf = CFrame.lookAt(shipAt, shipAt + Vector3.new(0, 0, 1))
	piece(ctx, hub, s.Model, shipCf, s.Height, s.StandIn, false)
	-- its walkable deck and the rails round it (the model is the picture, these boxes are the collision)
	local deckTop = c.Y + s.DeckY
	local deckW, deckD = s.Length - 10, s.Beam - 4
	local deckCentre = Vector3.new(shipAt.X, deckTop - 0.5, shipAt.Z + (s.DeckZ or 0))
	invisible(ctx, hub, "ShipDeck", CFrame.new(deckCentre), Vector3.new(deckW, 1, deckD))
	for _, w in {
		{ Vector3.new(0, 4.5, -deckD / 2 - 0.5), Vector3.new(deckW, 8, 1) }, -- far side
		{ Vector3.new(deckW / 2 + 0.5, 4.5, 0), Vector3.new(1, 8, deckD) }, -- bow
		{ Vector3.new(-deckW / 2 - 0.5, 4.5, 0), Vector3.new(1, 8, deckD) }, -- stern
	} do
		invisible(ctx, hub, "ShipRail", CFrame.new(deckCentre + w[1]), w[2])
	end
	-- the near rail, open at the gangplank
	local nearZ = deckCentre.Z + deckD / 2 + 0.5
	local plankX = c.X + g.From.X
	local left = (plankX - gapW / 2) - (deckCentre.X - deckW / 2)
	local right = (deckCentre.X + deckW / 2) - (plankX + gapW / 2)
	invisible(ctx, hub, "ShipRail", CFrame.new(Vector3.new(deckCentre.X - deckW / 2 + left / 2, deckTop + 4, nearZ)),
		Vector3.new(left, 8, 1))
	invisible(ctx, hub, "ShipRail", CFrame.new(Vector3.new(deckCentre.X + deckW / 2 - right / 2, deckTop + 4, nearZ)),
		Vector3.new(right, 8, 1))
	-- the gangplank is the model's own; the code adds its invisible walk ramp and side rails. Until the model is in,
	-- a plain plank stand-in shows the way up.
	local from, to = c + g.From, Vector3.new(plankX, deckTop, nearZ - 0.5)
	local mid, run = (from + to) / 2, (to - from)
	local plankCf = CFrame.lookAt(mid, to) * CFrame.new(0, -0.3, 0)
	local ramp = ctx.part({ Name = "Gangplank", Size = Vector3.new(g.Width, 0.6, run.Magnitude + 1), CFrame = plankCf,
		Color = WOOD, Material = Enum.Material.WoodPlanks, Parent = hub })
	task.spawn(function()
		if ArtService.WaitModel(s.Model, 40) then
			ramp.Transparency = 1
		end
	end)
	for _, side in { -1, 1 } do
		-- upright side rails, starting 1 stud up the plank so the foot stays open from every side
		local flat = Vector3.new(run.X, 0, run.Z)
		local railMid = from + flat.Unit * (flat.Magnitude + 1) / 2 + Vector3.new(0, (to.Y - from.Y) / 2 + 3, 0)
		invisible(ctx, hub, "GangplankRail", CFrame.lookAt(railMid, railMid + flat) * CFrame.new(side * (g.Width / 2 + 0.5), 0, 0),
			Vector3.new(1, to.Y - from.Y + 6, flat.Magnitude - 1))
	end

	-- the west pier and the smaller ship moored at it
	local p2 = PlazaLayout.Pier2
	local p2Mid = c + p2.From + Vector3.new(-e - p2.Length / 2, 0, 0)
	ctx.part({ Name = "Pier", Size = Vector3.new(p2.Length, 1, p2.Width), CFrame = CFrame.new(p2Mid + Vector3.new(0, -0.5, 0)),
		Color = PLANK, Material = Enum.Material.WoodPlanks, Parent = hub })
	for d = -p2.Length / 2 + 1.5, p2.Length / 2 - 1.5, 5 do
		for _, side in { -1, 1 } do
			ctx.part({ Name = "Pile", Shape = Enum.PartType.Cylinder, Size = Vector3.new(9, 1.2, 1.2),
				CFrame = CFrame.new(p2Mid + Vector3.new(d, -3.4, side * (p2.Width / 2 - 0.4))) * CFrame.Angles(0, 0, math.pi / 2),
				Color = WOOD, Material = Enum.Material.Wood, CanCollide = false, Parent = hub })
		end
	end
	local function boat(model, at, face, height)
		task.spawn(function()
			if ArtService.WaitModel(model, 40) then
				local look = ctx.placeModel(hub, model, CFrame.lookAt(at, at + face), height)
				if look then
					for _, part in look:GetDescendants() do
						if part:IsA("BasePart") then
							part.CanCollide = false
						end
					end
					CollectionService:AddTag(look, "PlazaBob") -- (client/PlazaBob: a slow, small bob and roll)
				end
			end
		end)
	end
	boat(PlazaLayout.Boat.Model, c + PlazaLayout.Boat.At, PlazaLayout.Boat.Face, PlazaLayout.Boat.Height)
	for _, ship in PlazaLayout.FarShips do
		boat(PlazaLayout.Ship.Model, c + ship.At, ship.Face, ship.Height)
	end

	-- the lighthouse on its stone pier, door towards the spawn
	local l = PlazaLayout.Lighthouse
	local lightAt = c + l.At
	local pier = PlazaLayout.Pier
	ctx.part({ Name = "LighthousePier", Size = pier.Size + Vector3.new(0, 4, 0),
		CFrame = CFrame.new(c + pier.At + Vector3.new(0, -(pier.Size.Y + 4) / 2, 0)), Color = STONE_LIGHT,
		Material = Enum.Material.Sandstone, Parent = hub })
	piece(ctx, hub, l.Model, CFrame.lookAt(lightAt, Vector3.new(spawnAt.X, lightAt.Y, spawnAt.Z)), l.Height, l.StandIn)
	lanternLight(ctx, hub, lightAt + Vector3.new(0, l.Height - 5, 0))

	-- the gate back to the Outpost, its arch facing into the plaza
	local gate = PlazaLayout.Gate
	local gateAt = c + gate.At
	piece(ctx, hub, gate.Model, CFrame.lookAt(gateAt, gateAt - Vector3.new(1, 0, 0)), gate.Height, gate.StandIn, false)
	local gateAnchor = invisible(ctx, hub, "PlazaGate", CFrame.new(gateAt + Vector3.new(-3, 4, 0)), Vector3.new(4, 8, 8))
	gateAnchor.CanCollide = false
	ctx.prompt(gateAnchor, "Back to the Outpost", "Gate", "PlazaHome", 0)
	-- the stone bridge from the gate to the coast (looked at: the gate's prompt is the way home)
	local br = PlazaLayout.Bridge
	local brMid = Vector3.new(c.X + hx + e + br.Length / 2, c.Y, gateAt.Z)
	ctx.part({ Name = "Bridge", Size = Vector3.new(br.Length, 2, br.Width), CFrame = CFrame.new(brMid + Vector3.new(0, -1, 0)),
		Color = Color3.fromRGB(150, 140, 126), Material = Enum.Material.Cobblestone, Parent = hub })
	for _, side in { -1, 1 } do
		ctx.part({ Name = "BridgeWall", Size = Vector3.new(br.Length, 2.2, 1.4),
			CFrame = CFrame.new(brMid + Vector3.new(0, 1.1, side * (br.Width / 2 - 0.7))), Color = STONE_LIGHT,
			Material = Enum.Material.Sandstone, Parent = hub })
	end
	for i = 1, 2 do
		local x = brMid.X - br.Length / 2 + i * br.Length / 3
		ctx.part({ Name = "BridgePier", Size = Vector3.new(4, 10, br.Width - 2), CFrame = CFrame.new(Vector3.new(x, c.Y - 7, gateAt.Z)),
			Color = STONE_LIGHT, Material = Enum.Material.Sandstone, Parent = hub })
	end
	-- trees on the coast (the Outpost's oaks)
	local treeRng = Random.new(11)
	for i = 1, 40 do
		-- 16 on the east coast, 24 on the hills behind the ship
		local at = i <= 16 and c + Vector3.new(PlazaLayout.CoastX + treeRng:NextNumber(14, 90), 0, treeRng:NextNumber(-150, 150))
			or c + Vector3.new(treeRng:NextNumber(-90, 160), 0, PlazaLayout.LandZ - treeRng:NextNumber(18, 120))
		if math.abs(at.Z - gateAt.Z) > 12 then
			local name = ({ "tree_oak", "tree_oak_b", "tree_oak_c" })[i % 3 + 1]
			task.spawn(function()
				if ArtService.WaitModel(name, 40) then
					local hit = workspace:Raycast(at + Vector3.new(0, 60, 0), Vector3.new(0, -120, 0))
					local y = hit and hit.Position.Y or at.Y
					ctx.placeModel(hub, name, CFrame.new(at.X, y - 0.5, at.Z) * CFrame.Angles(0, treeRng:NextNumber(0, 6.28), 0),
						treeRng:NextNumber(18, 28))
				end
			end)
		end
	end

	-- the Collection Book lectern and the trade board by the spawn
	for _, spot in { PlazaLayout.Lectern, PlazaLayout.Board } do
		local at = c + spot.At
		local facing = CFrame.lookAt(at, at + Vector3.new(0, 0, 1))
		piece(ctx, hub, spot.Model, facing, spot.Height, spot.StandIn)
		local anchor = ctx.part({ Name = spot.Action .. "Spot", Size = Vector3.new(4, 4, 4),
			CFrame = facing * CFrame.new(0, 2, -2), Transparency = 1, CanCollide = false, Parent = hub })
		ctx.prompt(anchor, "Open", spot.Word, spot.Action, 0)
	end

	-- two-sided trade counters
	local k = PlazaLayout.Counter
	for i, counter in PlazaLayout.Counters do
		local at = c + counter.At
		local facing = CFrame.lookAt(at, at + counter.Face.Unit)
		piece(ctx, hub, k.Model, facing, k.Height, k.StandIn)
		local anchor = ctx.part({ Name = "Counter" .. i, Size = Vector3.new(6, 4, 4), CFrame = facing * CFrame.new(0, 3, 0),
			Transparency = 1, CanCollide = false, Parent = hub })
		ctx.prompt(anchor, "Open", k.Word, k.Action, 0)
	end

	-- the stalls, facing the open middle
	local anchors = {}
	local b = PlazaLayout.Booth
	for i, booth in PlazaLayout.Booths do
		local at = c + booth.At
		local facing = CFrame.lookAt(at, at + booth.Face)
		local stand = codeStall(ctx, hub, facing, i)
		task.spawn(function()
			if ArtService.WaitModel(b.Model, 40) and modelStall(ctx, hub, facing, i) then
				stand:Destroy()
			end
		end)
		local anchor = ctx.part({ Name = "Booth" .. i, Size = Vector3.new(6, 6, 2), CFrame = facing * CFrame.new(0, 3, -4),
			Transparency = 1, CanCollide = false, Parent = hub })
		anchor:SetAttribute("Booth", i)
		CollectionService:AddTag(anchor, "PlazaBooth") -- (BoothService puts the stall's prompt and sign on it)
		anchors[i] = anchor
	end

	-- a few stall keepers behind their counters, idling (they step away when a player claims the stall)
	local traders = Instance.new("Folder")
	traders.Name = "Traders" -- (a folder: the tour's prop-overlap check looks at the hub's own models only)
	traders.Parent = hub
	local SHIRTS = { Color3.fromRGB(70, 128, 214), Color3.fromRGB(222, 76, 66), Color3.fromRGB(96, 178, 84) }
	local SKINS = { Color3.fromRGB(234, 184, 146), Color3.fromRGB(160, 110, 80), Color3.fromRGB(250, 210, 170) }
	for n, i in PlazaLayout.Traders or {} do
		local anchor, booth = anchors[i], PlazaLayout.Booths[i]
		if anchor and booth then
			task.spawn(function()
				local desc = Instance.new("HumanoidDescription")
				desc.HeadColor, desc.LeftArmColor, desc.RightArmColor = SKINS[n], SKINS[n], SKINS[n]
				desc.TorsoColor = SHIRTS[n]
				desc.LeftLegColor, desc.RightLegColor = DARK_WOOD, DARK_WOOD
				local ok, npc = pcall(function()
					return game:GetService("Players"):CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
				end)
				if not ok or not npc then
					return
				end
				npc.Name = "Trader" .. n
				local hum = npc:FindFirstChildOfClass("Humanoid")
				local root = npc:FindFirstChild("HumanoidRootPart")
				hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				for _, part in npc:GetDescendants() do
					if part:IsA("BasePart") then
						part.CanQuery = false
					end
				end
				root.Anchored = true
				local at = c + booth.At
				local facing = CFrame.lookAt(at, at + booth.Face)
				npc:PivotTo(facing * CFrame.new(0, hum.HipHeight + root.Size.Y / 2, 0.7))
				npc.Parent = traders
				local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
				local anim = Instance.new("Animation")
				anim.AnimationId = "rbxassetid://507766388" -- Roblox's own R15 idle
				local ok2, track = pcall(animator.LoadAnimation, animator, anim)
				if ok2 and track then
					track.Looped = true
					track:Play(0.3, 1, 0.9 + 0.1 * n)
				end
				local home = npc:GetPivot()
				anchor:GetAttributeChangedSignal("Owned"):Connect(function()
					npc:PivotTo(anchor:GetAttribute("Owned") and home - Vector3.new(0, 300, 0) or home)
				end)
			end)
		end
	end

	-- bunting between neighbouring stalls of a row (a rope with small coloured flags, over head height)
	local FLAGS = { Color3.fromRGB(230, 80, 70), Color3.fromRGB(250, 200, 70), Color3.fromRGB(70, 190, 180),
		Color3.fromRGB(160, 100, 220) }
	for i, a in PlazaLayout.Booths do
		local nb = PlazaLayout.Booths[i + 1]
		if nb and nb.Face == a.Face and (nb.At - a.At).Magnitude < 14 then
			local p1 = c + a.At + a.Face * 3.2 + Vector3.new(0, 9.4, 0)
			local p2 = c + nb.At + nb.Face * 3.2 + Vector3.new(0, 9.4, 0)
			local len = (p2 - p1).Magnitude
			local cf = CFrame.lookAt((p1 + p2) / 2, p2)
			ctx.part({ Name = "Bunting", Size = Vector3.new(0.15, 0.15, len), CFrame = cf * CFrame.new(0, -0.4, 0), Color = ROPE,
				Material = Enum.Material.Fabric, CanCollide = false, CanQuery = false, Parent = hub })
			for f = 1, 4 do
				local z = -len / 2 + f * len / 5
				local sag = -0.4 - 0.5 * (1 - (2 * z / len) ^ 2)
				ctx.part({ ClassName = "WedgePart", Name = "Flag", Size = Vector3.new(0.1, 1.1, 0.9),
					CFrame = cf * CFrame.new(0, sag - 0.55, z) * CFrame.Angles(math.pi, 0, 0), Color = FLAGS[(i + f) % 4 + 1],
					Material = Enum.Material.Fabric, CanCollide = false, CanQuery = false, Parent = hub })
			end
		end
	end

	-- market life: barrel clusters (three barrels and a rope coil)
	for i, offset in PlazaLayout.Barrels do
		local at = c + offset
		for j, o in { Vector3.new(0, 0, 0), Vector3.new(2.1, 0, 0.6), Vector3.new(0.8, 0, 2) } do
			local h = j == 3 and 2.2 or 2.8
			ctx.part({ Name = "Barrel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 1.9, 1.9),
				CFrame = CFrame.new(at + o + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
				Color = Color3.fromRGB(150, 96, 54), Material = Enum.Material.Wood, Parent = hub })
			for _, y in { 0.45, h - 0.45 } do
				ctx.part({ Name = "Hoop", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.22, 2.0, 2.0),
					CFrame = CFrame.new(at + o + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.pi / 2),
					Color = DARK_WOOD, Material = Enum.Material.Metal, CanCollide = false, CanQuery = false, Parent = hub })
			end
		end
		ctx.part({ Name = "RopeCoil", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 1.8, 1.8),
			CFrame = CFrame.new(at + Vector3.new(-1.6, 0.25, 1.4)) * CFrame.Angles(0, 0, math.pi / 2), Color = ROPE,
			Material = Enum.Material.Fabric, CanCollide = false, Parent = hub })
	end
	for _, offset in PlazaLayout.SquareLanterns do
		local at = c + offset
		piece(ctx, hub, PlazaLayout.Lantern.Model, CFrame.lookAt(at, at + Vector3.new(0, 0, -1)), PlazaLayout.Lantern.Height, nil)
		lanternLight(ctx, hub, at + Vector3.new(0, PlazaLayout.Lantern.Height - 1.5, 0))
	end

	-- rope posts with lanterns along the water, facing inwards
	for _, offset in PlazaLayout.Lanterns do
		local at = c + offset
		piece(ctx, hub, PlazaLayout.Lantern.Model, CFrame.lookAt(at, Vector3.new(c.X, at.Y, c.Z)), PlazaLayout.Lantern.Height, nil)
		lanternLight(ctx, hub, at + Vector3.new(0, PlazaLayout.Lantern.Height - 1.5, 0))
	end

	-- cargo piles
	for i, offset in PlazaLayout.CratePiles do
		local at = c + offset
		local turn = CFrame.Angles(0, math.rad(i * 67 % 360), 0)
		piece(ctx, hub, PlazaLayout.Crates.Model, CFrame.new(at) * turn, PlazaLayout.Crates.Height, Vector3.new(5, 4, 5))
	end
	return anchors
end

return PlazaBuilder
