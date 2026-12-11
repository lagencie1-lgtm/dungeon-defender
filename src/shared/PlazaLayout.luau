-- The Trading Plaza (its own place, Config.PlazaPlaceId) as data: every place in studs from Config.OutpostCenter,
-- +Z towards the spawn (south), -Z towards the lake (north), +X east (the gate home). server/PlazaBuilder builds it,
-- server/BoothService runs the stalls, TerrainBuilder.Plaza lays the boardwalk and the lake.
-- Look B "Harbour Bazaar" (Lemp 2026-12-11: "yes take B"; painting art/plaza/harbour/concept.png): a wide plank
-- boardwalk on a turquoise lake, a merchant ship moored at the north edge that players walk onto, a lighthouse on a
-- stone pier, striped stalls along the edges, a stone gate home on the east side.
--
-- Why this shape: the busiest Roblox trading plazas put the claimable booths round the edge of one open floor, so a
-- player sees every stall from the middle and walks a few seconds to any of them. 12 stalls for 24 players: half the
-- players can sell at once, the other half browse. The middle stays open (no stall within 26 studs of the centre line).
local PlazaLayout = {}

PlazaLayout.Size = Vector2.new(124, 96) -- the boardwalk (X, Z); invisible walls stand round it, open at the gangplank
PlazaLayout.Spawn = Vector3.new(0, 0, 36) -- same spot as the Keep's (MapBuilder.Teleport uses it), faces north
PlazaLayout.WaterY = -3 -- the lake's surface, 3 studs under the boardwalk (stone pier faces show between)

-- the landmark: the merchant ship moored along the north edge, its gangplank side (the model's front) towards the
-- boardwalk. Numbers measured on the model (art/plaza/plaza_ship, Height 40): 46 long, deck 9.3 above the keel,
-- the deck's near edge 5.2 in front of the model's centre and its far edge 12 behind, its own gangplank on the
-- centre line reaching 15 in front. Keel 1 under the water so the model's gangplank meets the boardwalk edge.
PlazaLayout.Ship = {
	At = Vector3.new(-6, -4, -57.8), -- the model's bottom centre (keel 1 below the water at -3)
	Height = 40, -- keel to masthead
	Length = 44, -- along X
	Beam = 18, -- along Z (the deck's depth + 4)
	DeckY = 5.3, -- deck top above the boardwalk (keel -4 + 9.3)
	DeckZ = -3.4, -- the deck's centre behind the model's centre (towards the lake)
	Model = "plaza_ship",
	StandIn = Vector3.new(44, 9, 16),
}
-- the gangplank: the model's own plank meets the boardwalk's north edge here; the code adds only its invisible
-- walk ramp and side rails (rise 5.3 over 7.2)
PlazaLayout.Gangplank = { From = Vector3.new(-6, 0, -47), Width = 5 }

PlazaLayout.Lighthouse = { At = Vector3.new(50, 0, -58), Height = 30, Model = "plaza_lighthouse",
	StandIn = Vector3.new(10, 30, 10) }
PlazaLayout.Pier = { At = Vector3.new(50, 0, -56), Size = Vector3.new(20, 6, 18) } -- stone pier under the lighthouse

PlazaLayout.Gate = { At = Vector3.new(62, 0, -20), Height = 24, Model = "plaza_gate", StandIn = Vector3.new(4, 24, 18) }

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
	row({ Vector3.new(-54, 0, -34), Vector3.new(-54, 0, -22), Vector3.new(-54, 0, -10), Vector3.new(-54, 0, 2),
		Vector3.new(-54, 0, 14), Vector3.new(-54, 0, 26) }, Vector3.new(1, 0, 0))
	-- east row south of the gate, facing west
	row({ Vector3.new(54, 0, 2), Vector3.new(54, 0, 14), Vector3.new(54, 0, 26), Vector3.new(54, 0, 38) },
		Vector3.new(-1, 0, 0))
	-- two by the spawn, facing north (the spawn lane between them stays open)
	row({ Vector3.new(-32, 0, 42), Vector3.new(32, 0, 42) }, Vector3.new(0, 0, -1))
end
PlazaLayout.BoothPromptDistance = 10

-- two-sided trade counters on the open floor: two players stand face to face; a prompt opens the Trade screen
PlazaLayout.Counter = { Model = "plaza_counter", Height = 4.5, StandIn = Vector3.new(8, 3.5, 3), Action = "Trade",
	Word = "Trade counter" }
PlazaLayout.Counters = {
	{ At = Vector3.new(-30, 0, -30), Face = Vector3.new(0, 0, 1) },
	{ At = Vector3.new(-28, 0, -4), Face = Vector3.new(1, 0, 0.3) },
	{ At = Vector3.new(26, 0, -36), Face = Vector3.new(0, 0, 1) },
	{ At = Vector3.new(30, 0, 10), Face = Vector3.new(-1, 0, 0.2) },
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
	for _, x in { -56, -40, -24, 22, 36 } do -- north edge (18+ clear of the gangplank at x -6: not in the deck view)
		table.insert(PlazaLayout.Lanterns, Vector3.new(x, 0, -46))
	end
	for _, z in { -40, -16, 8, 32 } do -- west edge, between the stalls
		table.insert(PlazaLayout.Lanterns, Vector3.new(-60, 0, z + 2))
	end
end

-- cargo piles (crates, barrels, a rope coil) at the corners and along the water edge
PlazaLayout.Crates = { Model = "plaza_crates", Height = 5 }
PlazaLayout.CratePiles = { Vector3.new(-58, 0, -44), Vector3.new(-32, 0, -44), Vector3.new(14, 0, -44), Vector3.new(29, 0, -44),
	Vector3.new(58, 0, 46), Vector3.new(-58, 0, 44) }

-- plank walks on the boardwalk (parts with real plank grain over the terrain: the painting's wooden harbour floor):
-- {From, To, Width}. The middle one runs from the spawn to the gangplank, so the way to the ship reads at a glance.
PlazaLayout.PlankWalks = {
	{ From = Vector3.new(0, 0, 40), To = Vector3.new(-6, 0, -48), Width = 12 },
	{ From = Vector3.new(-62, 0, -42), To = Vector3.new(62, 0, -42), Width = 10 }, -- along the water
	{ From = Vector3.new(0, 0, -20), To = Vector3.new(62, 0, -20), Width = 10 }, -- to the gate
}

-- the stall a player may hold, and how long they may walk away before it frees up
PlazaLayout.BoothShowMax = 3
PlazaLayout.BoothAwayRadius = 45
PlazaLayout.BoothAwaySeconds = 45

-- the Tripo/Codex models this plaza needs (all with the full model workflow: Codex 4 views, Tripo, judged; art/plaza)
PlazaLayout.Models = { "plaza_ship", "plaza_lighthouse", "plaza_gate", "plaza_stall", "plaza_counter", "plaza_lectern",
	"plaza_board", "plaza_lantern", "plaza_crates" }

return PlazaLayout
