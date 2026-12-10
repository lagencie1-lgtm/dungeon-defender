-- Builds the Trading Plaza (shared/PlazaLayout.luau) in place of the Keep, when the server runs in the Plaza place
-- and Config.PlazaVersion == "Bazaar" (MapBuilder.BuildOutpost). Until a painted model is uploaded its slot shows a
-- plain stand-in of the same size, so the stalls already work; the switch stays on "Keep" until the art is in.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlazaLayout = require(ReplicatedStorage.Shared.PlazaLayout)
local ArtService = require(script.Parent.ArtService)

local PlazaBuilder = {}

local STONE = Color3.fromRGB(150, 140, 125)

local function piece(ctx, parent, model, cframe, height, standIn)
	local stand
	if standIn then
		stand = ctx.part({ Name = model .. "_standin", Size = standIn, CFrame = cframe * CFrame.new(0, standIn.Y / 2, 0),
			Color = STONE, Material = Enum.Material.SmoothPlastic, CanCollide = true, Parent = parent })
	end
	task.spawn(function()
		if ArtService.WaitModel(model, 40) then
			local look = ctx.placeModel(parent, model, cframe, height)
			if look and stand then
				stand:Destroy()
			end
		end
	end)
end

-- builds the plaza into `hub` around centre `c`. Returns the stall anchors (BoothService puts its prompts on them).
function PlazaBuilder.Build(hub, c, ctx)
	task.wait(0.3)
	local spawnAt = c + PlazaLayout.Spawn
	local scaleAt = c + PlazaLayout.Scale.At
	local spawn = ctx.part({ ClassName = "SpawnLocation", Name = "OutpostSpawn", Size = Vector3.new(10, 1, 10),
		CFrame = CFrame.lookAt(spawnAt + Vector3.new(0, 0.3, 0), scaleAt + Vector3.new(0, 0.3, 0)),
		Transparency = 1, CanCollide = false, Enabled = true, Parent = hub })
	spawn.Duration = 0
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end

	-- the landmark: the brass trading scale in the middle
	local s = PlazaLayout.Scale
	piece(ctx, hub, s.Model, CFrame.lookAt(scaleAt, spawnAt), s.Height, s.StandIn)

	-- the gate back to the Outpost
	local g = PlazaLayout.Gate
	local gateAt = c + g.At
	piece(ctx, hub, g.Model, CFrame.lookAt(gateAt, scaleAt), g.Height, g.StandIn)
	local gateAnchor = ctx.part({ Name = "PlazaGate", Size = Vector3.new(8, 8, 4), CFrame = CFrame.new(gateAt + Vector3.new(0, 4, 3)),
		Transparency = 1, CanCollide = false, Parent = hub })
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

	-- the stalls, facing the scale
	local anchors = {}
	local b = PlazaLayout.Booth
	for i, offset in PlazaLayout.Booths do
		local at = c + offset
		local facing = CFrame.lookAt(at, Vector3.new(scaleAt.X, at.Y, scaleAt.Z))
		piece(ctx, hub, b.Model, facing, b.Height, b.StandIn)
		local anchor = ctx.part({ Name = "Booth" .. i, Size = Vector3.new(6, 6, 2), CFrame = facing * CFrame.new(0, 3, -4),
			Transparency = 1, CanCollide = false, Parent = hub })
		anchor:SetAttribute("Booth", i)
		CollectionService:AddTag(anchor, "PlazaBooth") -- (BoothService puts the stall's prompt and sign on it)
		anchors[i] = anchor
	end

	-- lantern posts with a soft warm light
	for _, offset in PlazaLayout.Lanterns do
		local at = c + offset
		piece(ctx, hub, PlazaLayout.Lantern.Model, CFrame.lookAt(at, scaleAt), PlazaLayout.Lantern.Height, nil)
		local glow = ctx.part({ Name = "LanternLight", Size = Vector3.new(0.5, 0.5, 0.5),
			CFrame = CFrame.new(at + Vector3.new(0, PlazaLayout.Lantern.Height - 1.5, 0)), Transparency = 1,
			CanCollide = false, CanQuery = false, Parent = hub })
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 190, 120)
		light.Range = 14
		light.Brightness = 0.9
		light.Shadows = false
		light.Parent = glow
	end
	return anchors
end

return PlazaBuilder
