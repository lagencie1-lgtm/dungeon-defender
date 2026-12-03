-- Tower mastery (Config.TowerMastery), the parts the server and the screens share: which tiers the game can show,
-- and the next goal for a kill count.
-- A tier is shown on a tower type when its painted mark is uploaded (Art.Models[tier.Model]), or a whole look for
-- every level of that tower ("tower_ranger_l2_veteran"). Until then its kills are counted but never promised.
local Config = require(script.Parent.Config)
local Art = require(script.Parent.Art)

local Mastery = {}

local function uploaded(name)
	return ((Art.Models or {})[name] or "") ~= ""
end

-- the whole look of a level for a tier, by the level looks' names (TowerService.LevelLooks: tower_<kind>_l<n>)
function Mastery.LookName(towerType, level, tier)
	local info = Config.TowerMastery.Tiers[tier]
	local prefix = Config.TowerIcons[towerType]
	return info and prefix and (prefix .. "_l" .. level .. "_" .. info.Suffix) or nil
end

function Mastery.Shown(towerType, tier)
	local info = Config.TowerMastery.Tiers[tier]
	local tower = Config.Towers[towerType]
	-- (a defender across the path, the Oak Barricade, has no banner spot yet: its kills are counted, its tiers hidden)
	if not info or not tower or tower.OnPath then
		return false
	end
	if uploaded(info.Model) then
		return true
	end
	for level = 1, #tower.Levels do
		if not uploaded(Mastery.LookName(towerType, level, tier)) then
			return false
		end
	end
	return true
end

-- the highest tier shown for this many kills (0 = none), and the next tier shown above it (nil at the top)
function Mastery.Tier(towerType, kills)
	local tier, nextTier = 0, nil
	for i, info in Config.TowerMastery.Tiers do
		if Mastery.Shown(towerType, i) then
			if kills >= info.Kills then
				tier = i
			elseif not nextTier then
				nextTier = i
			end
		end
	end
	return tier, nextTier
end

return Mastery
