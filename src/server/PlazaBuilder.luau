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

	-- the floor the players stand on (the terrain boardwalk is the picture; this keeps it flat and exact)
	invisible(ctx, hub, "Boardwalk", CFrame.new(c + Vector3.new(0, -1, 0)), Vector3.new(PlazaLayout.Size.X, 2, PlazaLayout.Size.Y))

	-- invisible rails round the boardwalk, open where the gangplank leaves the north edge
	local hx, hz = PlazaLayout.Size.X / 2, PlazaLayout.Size.Y / 2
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

	-- the landmark: the merchant ship, bow east, gangplank side towards the boardwalk
	local shipCf = CFrame.lookAt(shipAt, shipAt + Vector3.new(1, 0, 0))
	piece(ctx, hub, s.Model, shipCf, s.Height, s.StandIn, false)
	-- its walkable deck and the rails round it (the model is the picture, these boxes are the collision)
	local deckTop = c.Y + s.DeckY
	local deckW, deckD = s.Length - 10, s.Beam - 4
	local deckCentre = Vector3.new(shipAt.X, deckTop - 0.5, shipAt.Z)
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
	-- the gangplank: a real plank ramp with rope rails (code-built: thin, exact, walkable)
	local from, to = c + g.From, Vector3.new(plankX, deckTop, nearZ - 0.5)
	local mid, run = (from + to) / 2, (to - from)
	local plankCf = CFrame.lookAt(mid, to) * CFrame.new(0, -0.3, 0)
	ctx.part({ Name = "Gangplank", Size = Vector3.new(g.Width, 0.6, run.Magnitude), CFrame = plankCf, Color = WOOD,
		Material = Enum.Material.WoodPlanks, Parent = hub })
	for _, side in { -1, 1 } do
		ctx.part({ Name = "GangplankRope", Size = Vector3.new(0.35, 0.35, run.Magnitude),
			CFrame = plankCf * CFrame.new(side * (g.Width / 2 - 0.2), 3, 0), Color = Color3.fromRGB(196, 160, 104),
			Material = Enum.Material.Fabric, CanCollide = false, Parent = hub })
		invisible(ctx, hub, "GangplankRail", plankCf * CFrame.new(side * (g.Width / 2 + 0.5), 3, 0),
			Vector3.new(1, 6, run.Magnitude))
		for _, t in { -0.5, 0.5 } do
			ctx.part({ Name = "GangplankPost", Size = Vector3.new(0.6, 3.4, 0.6),
				CFrame = plankCf * CFrame.new(side * (g.Width / 2 - 0.2), 1.7, t * (run.Magnitude - 0.6)), Color = WOOD,
				Material = Enum.Material.Wood, Parent = hub })
		end
	end

	-- the lighthouse on its stone pier, door towards the spawn
	local l = PlazaLayout.Lighthouse
	local lightAt = c + l.At
	piece(ctx, hub, l.Model, CFrame.lookAt(lightAt, Vector3.new(spawnAt.X, lightAt.Y, spawnAt.Z)), l.Height, l.StandIn)
	lanternLight(ctx, hub, lightAt + Vector3.new(0, l.Height - 5, 0))

	-- the gate back to the Outpost, its arch facing into the plaza
	local gate = PlazaLayout.Gate
	local gateAt = c + gate.At
	piece(ctx, hub, gate.Model, CFrame.lookAt(gateAt, gateAt - Vector3.new(1, 0, 0)), gate.Height, gate.StandIn, false)
	local gateAnchor = invisible(ctx, hub, "PlazaGate", CFrame.new(gateAt + Vector3.new(-3, 4, 0)), Vector3.new(4, 8, 8))
	gateAnchor.CanCollide = false
	ctx.prompt(gateAnchor, "Back to the Outpost", "Gate", "PlazaHome", 0)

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
		piece(ctx, hub, b.Model, facing, b.Height, b.StandIn)
		local anchor = ctx.part({ Name = "Booth" .. i, Size = Vector3.new(6, 6, 2), CFrame = facing * CFrame.new(0, 3, -4),
			Transparency = 1, CanCollide = false, Parent = hub })
		anchor:SetAttribute("Booth", i)
		CollectionService:AddTag(anchor, "PlazaBooth") -- (BoothService puts the stall's prompt and sign on it)
		anchors[i] = anchor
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
