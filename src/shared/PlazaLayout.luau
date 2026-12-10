-- The Trading Plaza (its own place, Config.PlazaPlaceId) as data: every place in studs from Config.OutpostCenter,
-- +Z towards the spawn (south), -Z towards the gate back to the Outpost (north). server/PlazaBuilder builds it,
-- server/BoothService runs the stalls. Concept (Lemp 2026-12-10, card): a golden-hour lantern bazaar, striped stalls
-- in a ring around a giant brass trading scale.
--
-- Why this shape: the busiest Roblox trading plazas (pet games) put claimable booths in a ring around one landmark,
-- so a player sees every stall from the middle and walks a few seconds to any of them. 12 stalls for 24 players:
-- half the players can sell at once, the other half browse.
local PlazaLayout = {}

PlazaLayout.Size = Vector2.new(124, 112) -- inside the walls (X, Z)
PlazaLayout.Spawn = Vector3.new(0, 0, 36) -- same spot as the Keep's (MapBuilder.Teleport uses it), faces north
PlazaLayout.Scale = { At = Vector3.new(0, 0, -2), Height = 24, Model = "plaza_scale", StandIn = Vector3.new(10, 24, 10) }
PlazaLayout.Gate = { At = Vector3.new(0, 0, -46), Height = 18, Model = "plaza_gate", StandIn = Vector3.new(16, 18, 4) }
PlazaLayout.SquareRadius = 44 -- the cobbled square

-- the stalls: an even ring, with the spawn lane (south) and the gate lane (north) left open
PlazaLayout.Booth = { Model = "plaza_booth", Height = 11, StandIn = Vector3.new(9, 9, 6), Radius = 33 }
PlazaLayout.Booths = {}
do
	local function arc(from, to, n)
		for i = 0, n - 1 do
			local deg = from + (to - from) * i / (n - 1)
			local a = math.rad(deg)
			-- angle 0 = east, 90 = south (+Z)
			table.insert(PlazaLayout.Booths, Vector3.new(math.cos(a) * PlazaLayout.Booth.Radius, 0,
				math.sin(a) * PlazaLayout.Booth.Radius))
		end
	end
	arc(-62, 62, 6) -- east side, north to south
	arc(118, 242, 6) -- west side, south to north
end
PlazaLayout.BoothPromptDistance = 10

-- by the spawn: the Collection Book on a lectern (left) and the trade board (right)
PlazaLayout.Lectern = { At = Vector3.new(-12, 0, 24), Height = 7, Model = "plaza_lectern", StandIn = Vector3.new(4, 5, 3),
	Action = "Book", Word = "Collection Book" }
PlazaLayout.Board = { At = Vector3.new(12, 0, 24), Height = 9, Model = "plaza_board", StandIn = Vector3.new(7, 7, 1),
	Action = "Trade", Word = "Trade" }

-- lantern posts between the stalls (each with a soft warm light; 6A: light sets the mood, not effects)
PlazaLayout.Lantern = { Model = "plaza_lantern", Height = 9 }
PlazaLayout.Lanterns = {}
do
	for i = 1, #PlazaLayout.Booths - 1 do
		local a, b = PlazaLayout.Booths[i], PlazaLayout.Booths[i + 1]
		if (a - b).Magnitude < 20 then
			local mid = (a + b) / 2
			table.insert(PlazaLayout.Lanterns, mid.Unit * (mid.Magnitude + 3))
		end
	end
end

-- the stall a player may hold, and how long they may walk away before it frees up
PlazaLayout.BoothShowMax = 3
PlazaLayout.BoothAwayRadius = 45
PlazaLayout.BoothAwaySeconds = 45

-- the Tripo/Codex models this plaza needs (all with the full model workflow: Codex 4 views, Tripo, judged)
PlazaLayout.Models = { "plaza_scale", "plaza_gate", "plaza_booth", "plaza_lectern", "plaza_board", "plaza_lantern" }

return PlazaLayout
