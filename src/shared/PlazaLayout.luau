-- The Trading Plaza (its own place, Config.PlazaPlaceId) as data: every place in studs from Config.OutpostCenter,
-- +Z towards the spawn (south), -Z towards the lake (north), +X east (the gate home). server/PlazaBuilder builds it,
-- server/BoothService runs the stalls, TerrainBuilder.Plaza lays the boardwalk and the lake.
-- Look B "Harbour Bazaar" (Lemp 2026-12-11: "yes take B"; painting art/plaza/harbour/concept.png): one wooden harbour
-- deck on open water (water on the north, west and south out to the horizon, a green coast with trees to the east
-- across a short stone bridge through the gate), a merchant ship moored at the north quay that players walk onto, a
-- smaller ship at a west pier, small sailing ships out on the water, a lighthouse on the north-east quay corner,
-- striped stalls with goods and bunting along both sides, a stone quay edge with bollards.
-- (Lemp 2026-12-11 on the first build: "make it an actual harbor with water surrounding, perhaps some smaller ships
-- on the horizon"; sand with plank strips and grass hills read as "a forest map without trees".)
--
-- Why this shape: the busiest Roblox trading plazas put the claimable booths round the edge of one open floor, so a
-- player sees every stall from the middle and walks a few seconds to any of them. 12 stalls for 24 players: half the
-- players can sell at once, the other half browse. The middle stays open (no stall within 26 studs of the centre line).
local PlazaLayout = {}

PlazaLayout.Size = Vector2.new(104, 96) -- the boardwalk (X, Z); invisible walls stand round it, open at the gangplank
PlazaLayout.Spawn = Vector3.new(0, 0, 36) -- same spot as the Keep's (MapBuilder.Teleport uses it), faces north
PlazaLayout.WaterY = -3 -- the lake's surface, 3 studs under the boardwalk (stone pier faces show between)

-- the landmark: the merchant ship moored along the north edge, its gangplank side (the model's front) towards the
-- boardwalk. Numbers measured on the model (art/plaza/plaza_ship, Height 40; x1.3 below): 46 long, deck 9.3 above
-- the keel, the deck's near edge 5.2 in front of the model's centre and its far edge 12 behind, its own gangplank on
-- the centre line reaching 15 in front. Keel 1 under the water so the model's gangplank meets the boardwalk edge.
PlazaLayout.Ship = {
	-- (Height 52 = the measured model x1.3: the ship is the painting's landmark and must read big from the spawn)
	At = Vector3.new(-6, -4, -62.3), -- the model's bottom centre (keel 1 below the water at -3)
	Height = 52, -- keel to masthead
	Length = 50, -- along X
	Beam = 24, -- along Z (the deck's depth + 4)
	DeckY = 8.1, -- deck top above the boardwalk (keel -4 + 12.1)
	DeckZ = -4.4, -- the deck's centre behind the model's centre (towards the lake)
	Model = "plaza_ship",
	StandIn = Vector3.new(50, 12, 20),
}
-- the gangplank: the model's own plank meets the boardwalk's north edge here; the code adds only its invisible
-- walk ramp and side rails (rise 8.1 over about 9.7, as steep as the model's own plank)
PlazaLayout.Gangplank = { From = Vector3.new(-6, 0, -47), Width = 5 }

PlazaLayout.Lighthouse = { At = Vector3.new(42, 0, -58), Height = 30, Model = "plaza_lighthouse",
	StandIn = Vector3.new(10, 30, 10) }
PlazaLayout.Pier = { At = Vector3.new(42, 0, -56), Size = Vector3.new(20, 6, 18) } -- stone pier under the lighthouse

PlazaLayout.Gate = { At = Vector3.new(52, 0, -20), Height = 24, Model = "plaza_gate", StandIn = Vector3.new(4, 24, 18) }

-- the stalls (claimable, BoothService), each facing the open middle
PlazaLayout.Booth = { Model = "plaza_stall", Height = 11, StandIn = Vector3.new(9, 9, 6) }
PlazaLayout.Booths = {}
do
	local function row(list, face)
		for _, at in list do
			table.insert(PlazaLayout.Booths, { At = at, Face = face })
		end
	end
	-- west row along the water, facing east
	row({ Vector3.new(-44, 0, -34), Vector3.new(-44, 0, -22), Vector3.new(-44, 0, -10), Vector3.new(-44, 0, 2),
		Vector3.new(-44, 0, 14), Vector3.new(-44, 0, 26) }, Vector3.new(1, 0, 0))
	-- east row south of the gate, facing west
	row({ Vector3.new(44, 0, 2), Vector3.new(44, 0, 14), Vector3.new(44, 0, 26), Vector3.new(44, 0, 38) },
		Vector3.new(-1, 0, 0))
	-- two by the spawn, facing north (the spawn lane between them stays open)
	row({ Vector3.new(-26, 0, 42), Vector3.new(26, 0, 42) }, Vector3.new(0, 0, -1))
end
PlazaLayout.BoothPromptDistance = 10

-- two-sided trade counters: the market square in the middle (two players stand face to face; a prompt opens the
-- Trade screen). Walkways 8+ wide: the spawn-to-ship lane (x -6..0) runs between them.
PlazaLayout.Counter = { Model = "plaza_counter", Height = 4.5, StandIn = Vector3.new(8, 3.5, 3), Action = "Trade",
	Word = "Trade counter" }
PlazaLayout.Counters = {
	{ At = Vector3.new(-22, 0, -20), Face = Vector3.new(0, 0, 1) },
	{ At = Vector3.new(18, 0, -20), Face = Vector3.new(0, 0, 1) },
	{ At = Vector3.new(-22, 0, 4), Face = Vector3.new(0, 0, 1) },
	{ At = Vector3.new(18, 0, 4), Face = Vector3.new(0, 0, 1) },
}

-- by the spawn: the Collection Book on a lectern (left) and the trade board (right)
PlazaLayout.Lectern = { At = Vector3.new(-12, 0, 24), Height = 6, Model = "plaza_lectern", StandIn = Vector3.new(4, 5, 3),
	Action = "Book", Word = "Collection Book" }
PlazaLayout.Board = { At = Vector3.new(12, 0, 24), Height = 9, Model = "plaza_board", StandIn = Vector3.new(7, 7, 1),
	Action = "Trade", Word = "Trade" }

-- rope posts with lanterns along the water edges (soft warm light; 6A: light sets the mood, not effects)
PlazaLayout.Lantern = { Model = "plaza_lantern", Height = 9 }
PlazaLayout.Lanterns = {}
do
	for _, x in { -46, -30, -16, 14, 24 } do -- north edge (8+ clear of the gangplank at x -6, clear of the lighthouse)
		table.insert(PlazaLayout.Lanterns, Vector3.new(x, 0, -46))
	end
	table.insert(PlazaLayout.Lanterns, Vector3.new(-50, 0, 36)) -- the west row's south end (the north end has -46)
end

-- cargo piles (crates, barrels, a rope coil) at the corners and along the water edge
PlazaLayout.Crates = { Model = "plaza_crates", Height = 5 }
PlazaLayout.CratePiles = { Vector3.new(-38, 0, -43), Vector3.new(6, 0, -43),
	Vector3.new(35, 0, 45), Vector3.new(-35, 0, 45) }

-- market life in the square: barrel clusters and two more lantern posts (walkways stay 8+ studs wide)
PlazaLayout.Barrels = { Vector3.new(-31, 0, -8), Vector3.new(27, 0, -8), Vector3.new(12, 0, -32), Vector3.new(8, 0, 12) }
PlazaLayout.SquareLanterns = { Vector3.new(-28, 0, 16), Vector3.new(24, 0, 16) }

-- the quay: a sandstone edge round the deck with dark wooden bollards, wooden piles into the water under it
PlazaLayout.QuayEdge = 2.4 -- width of the stone edge outside the deck
PlazaLayout.BollardEvery = 12

-- the second, smaller ship at a wooden pier off the west quay (looked at, not walked on)
PlazaLayout.Pier2 = { From = Vector3.new(-52, 0, -4), Length = 18, Width = 7 } -- runs west from the deck edge
PlazaLayout.Boat = { Model = "plaza_ship", Height = 20, At = Vector3.new(-69, -2.5, -16.5), Face = Vector3.new(0, 0, 1) }
-- small sailing ships far out on the water (the same ship model, small), gently bobbing (client/PlazaBob)
PlazaLayout.FarShips = { -- (west and south: the hills are north and east)
	{ At = Vector3.new(-130, -3.6, -100), Height = 16, Face = Vector3.new(1, 0, 0.3) },
	{ At = Vector3.new(-215, -3.6, -25), Height = 14, Face = Vector3.new(0.2, 0, 1) },
	{ At = Vector3.new(-175, -3.6, 75), Height = 12, Face = Vector3.new(1, 0, -0.4) },
	{ At = Vector3.new(-120, -3.6, 175), Height = 12, Face = Vector3.new(1, 0, 0.6) },
	{ At = Vector3.new(40, -3.6, 200), Height = 15, Face = Vector3.new(-1, 0, -0.2) },
}
-- the land: a stone bridge from the gate east to the coast; the coast starts at x 98 (trees, hills)
PlazaLayout.Bridge = { Length = 44, Width = 14 }
PlazaLayout.CoastX = 98
PlazaLayout.LandZ = -130 -- the hills' shore behind the ship (water between it and the deck)

-- the stall a player may hold, and how long they may walk away before it frees up
PlazaLayout.BoothShowMax = 3
PlazaLayout.BoothAwayRadius = 45
PlazaLayout.BoothAwaySeconds = 45

-- the Tripo/Codex models this plaza needs (all with the full model workflow: Codex 4 views, Tripo, judged; art/plaza)
PlazaLayout.Models = { "plaza_ship", "plaza_lighthouse", "plaza_gate", "plaza_stall", "plaza_counter", "plaza_lectern",
	"plaza_board", "plaza_lantern", "plaza_crates" }

return PlazaLayout
