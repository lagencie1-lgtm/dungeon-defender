-- The Mastery Atlas and the ranked season ladder (shared by the server and the screens).
--
-- MASTERY ATLAS: one board with a row per map (Config.MapOrder) and a column per difficulty. Each square holds three
-- stars, earned once and kept for good:
--   Easy to Insane   1 win the map on it   2 win it with the portal never hit   3 win one of its challenges on it
--   Mythic           1 win Mythic tier 1   2 win tier 3                         3 win tier 6
-- Every 5 stars opens a reward (Atlas.Milestones). 5 maps x 5 columns x 3 stars = 75 stars; a new map adds a row.
-- The board always names the next star to go for (Atlas.Next), the "visible next goal" of the 6A guides.
--
-- RANKED SEASON: every run gives season points (Atlas.RunPoints). Points are counted per monthly season
-- (Store.SeasonNow) on a leaderboard that starts empty each month. Where you end the month sets your reward
-- (Atlas.Brackets), handed over at your first visit of the next season. Points only come from playing: nothing
-- bought gives points.
local Config = require(script.Parent.Config)

local Atlas = {}

Atlas.Columns = { "Easy", "Normal", "Hard", "Insane", "Mythic" }
Atlas.StarsPerSquare = 3
Atlas.MythicTiers = { 1, 3, 6 } -- the Mythic tier each Mythic star needs

-- star bits in a square's number: 1 = first star, 2 = second, 4 = third
local BIT = { 1, 2, 4 }
Atlas.Bit = BIT

function Atlas.Key(mapId, column)
	return mapId .. "/" .. column
end

function Atlas.Has(stars, mapId, column, star)
	local mask = stars and stars[Atlas.Key(mapId, column)] or 0
	return mask // BIT[star] % 2 == 1
end

-- how many stars in one square (0-3)
function Atlas.SquareCount(stars, mapId, column)
	local n = 0
	for star = 1, Atlas.StarsPerSquare do
		if Atlas.Has(stars, mapId, column, star) then
			n += 1
		end
	end
	return n
end

function Atlas.MaxStars()
	return #Config.MapOrder * #Atlas.Columns * Atlas.StarsPerSquare
end

function Atlas.Count(stars)
	local n = 0
	for _, mapId in Config.MapOrder do
		for _, column in Atlas.Columns do
			n += Atlas.SquareCount(stars, mapId, column)
		end
	end
	return n
end

-- the goal of one star, in plain words
function Atlas.StarText(mapId, column, star)
	local map = Config.Maps[mapId]
	local name = map and map.Name or mapId
	if column == "Mythic" then
		return "Win " .. name .. " on Mythic " .. Atlas.MythicTiers[star] .. " or higher"
	end
	if star == 1 then
		return "Win " .. name .. " on " .. column
	elseif star == 2 then
		return "Win " .. name .. " on " .. column .. " with no portal hit"
	end
	return "Win a challenge on " .. name .. " on " .. column
end

-- which stars a finished run earns: returns a list of { Column, Star }
-- run = { Won, Mode, Challenge (bool), Difficulty (id), Tier (Mythic tier or nil), PortalFull (bool) }
function Atlas.StarsForRun(run)
	local earned = {}
	if not run.Won then
		return earned
	end
	local column = run.Difficulty
	if not table.find(Atlas.Columns, column) then
		return earned
	end
	if column == "Mythic" then
		if run.Mode ~= "Campaign" then
			return earned
		end
		for star, tier in Atlas.MythicTiers do
			if (run.Tier or 0) >= tier then
				table.insert(earned, { Column = column, Star = star })
			end
		end
		return earned
	end
	if run.Mode ~= "Campaign" and not run.Challenge then
		return earned -- (Endless and Boss Rush are not a win of the map's own waves)
	end
	table.insert(earned, { Column = column, Star = 1 })
	if run.PortalFull then
		table.insert(earned, { Column = column, Star = 2 })
	end
	if run.Challenge then
		table.insert(earned, { Column = column, Star = 3 })
	end
	return earned
end

-- gives a star; true when it is new
function Atlas.Give(stars, mapId, column, star)
	if Atlas.Has(stars, mapId, column, star) then
		return false
	end
	local key = Atlas.Key(mapId, column)
	stars[key] = (stars[key] or 0) + BIT[star]
	return true
end

-- a square is open once its difficulty is open on that map (Hard after a Normal win there, and so on)
function Atlas.Open(cleared, mapId, column)
	local diff = Config.FindById(Config.Difficulties, column)
	if not diff or not diff.Unlock then
		return true
	end
	local map = cleared and cleared[mapId]
	return type(map) == "table" and map[diff.Unlock] == true
end

-- the next star to go for: the easiest open one (all first stars before second stars, easy columns first)
function Atlas.Next(stars, cleared)
	for star = 1, Atlas.StarsPerSquare do
		for _, column in Atlas.Columns do
			for _, mapId in Config.MapOrder do
				if Atlas.Open(cleared, mapId, column) and not Atlas.Has(stars, mapId, column, star) then
					return { Map = mapId, Column = column, Star = star, Text = Atlas.StarText(mapId, column, star) }
				end
			end
		end
	end
	return nil
end

-- the rewards on the way: At = stars needed. Kinds as in the season track: Gems, Gold, Skin, Title.
-- About 450 gems over the whole board (a Normal win gives about 70): a reason to try every map and difficulty,
-- not a gem fountain.
Atlas.Milestones = {
	{ At = 5, Kind = "Gold", Amount = 500 },
	{ At = 10, Kind = "Gems", Amount = 20 },
	{ At = 15, Kind = "Title", Id = "AtlasPathfinder" },
	{ At = 20, Kind = "Gold", Amount = 1500 },
	{ At = 25, Kind = "Gems", Amount = 40 },
	{ At = 30, Kind = "Skin", Id = "CapeAtlas" },
	{ At = 35, Kind = "Gold", Amount = 3000 },
	{ At = 40, Kind = "Gems", Amount = 60 },
	{ At = 45, Kind = "Title", Id = "AtlasWayfarer" },
	{ At = 50, Kind = "Gems", Amount = 80 },
	{ At = 55, Kind = "Gold", Amount = 5000 },
	{ At = 60, Kind = "Gems", Amount = 100 },
	{ At = 65, Kind = "Skin", Id = "RangerAtlas" },
	{ At = 70, Kind = "Gems", Amount = 150 },
	{ At = 75, Kind = "Title", Id = "AtlasMaster" },
}

-- the first milestone not claimed yet (reached or not), and its index
function Atlas.NextMilestone(claimed)
	for i, m in Atlas.Milestones do
		if not (claimed and claimed[tostring(m.At)]) then
			return m, i
		end
	end
	return nil
end

-- how many reached milestones wait to be claimed
function Atlas.ReadyCount(stars, claimed)
	local have, n = Atlas.Count(stars), 0
	for _, m in Atlas.Milestones do
		if have >= m.At and not (claimed and claimed[tostring(m.At)]) then
			n += 1
		end
	end
	return n
end

-------------------------------------------------------------------------------
-- Ranked season points
-------------------------------------------------------------------------------
-- points for a win, by difficulty, times the map's reward factor (Config.Maps[..].Gems: 1 on the first map, 2 on
-- Sunken Crypt). Mythic: +PerTier for every tier. A Normal Cursed Forest win = 10 points.
Atlas.WinPoints = { Easy = 2, Normal = 10, Hard = 18, Insane = 30, Mythic = 30 }
Atlas.PerMythicTier = 6
Atlas.ChallengeBonus = 1.25 -- a challenge win counts a quarter more
-- a lost run: half the win's points spread over the waves cleared (wave 5 of 10 = a quarter of a win)
-- Endless: a tenth of a win's points per wave cleared
function Atlas.RunPoints(run, mapGems)
	local base = Atlas.WinPoints[run.Difficulty] or Atlas.WinPoints.Normal
	if run.Difficulty == "Mythic" then
		base += Atlas.PerMythicTier * math.max(1, run.Tier or 1)
	end
	base *= mapGems or 1
	local points
	if run.Mode == "Endless" then
		points = base * (run.Cleared or 0) / 10
	elseif run.Won then
		points = base * (run.Challenge and Atlas.ChallengeBonus or 1)
	else
		points = base * 0.5 * math.clamp((run.Cleared or 0) / 10, 0, 1)
	end
	return math.floor(points + 0.5)
end

-- where you stand at the end of the month. At = points needed. Champion = in the top 100 of the month, whatever the
-- points. Title = kept for good (the best one you ever reached shows in Shop > Titles).
-- Silver is about 30 Normal wins in a month (6 hours), Diamond about 170 Insane wins on the later maps.
Atlas.Brackets = {
	{ Id = "Bronze", Name = "Bronze", At = 50, Gems = 10, Color = Color3.fromRGB(205, 127, 70) },
	{ Id = "Silver", Name = "Silver", At = 300, Gems = 25, Title = "RankSilver", Color = Color3.fromRGB(205, 215, 225) },
	{ Id = "Gold", Name = "Gold", At = 1000, Gems = 50, Title = "RankGold", Color = Color3.fromRGB(255, 205, 70) },
	{ Id = "Platinum", Name = "Platinum", At = 2500, Gems = 90, Title = "RankPlatinum", Color = Color3.fromRGB(140, 235, 220) },
	{ Id = "Diamond", Name = "Diamond", At = 5000, Gems = 140, Title = "RankDiamond", Color = Color3.fromRGB(120, 200, 255) },
}
Atlas.Champion = { Id = "Champion", Name = "Champion", Top = 100, Gems = 200, Title = "RankChampion",
	Color = Color3.fromRGB(255, 110, 150) }

-- the bracket for a points total (nil below Bronze), and the next one up
function Atlas.BracketOf(points)
	local current, nextUp = nil, nil
	for _, b in Atlas.Brackets do
		if (points or 0) >= b.At then
			current = b
		elseif not nextUp then
			nextUp = b
		end
	end
	return current, nextUp
end

return Atlas
