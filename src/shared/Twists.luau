-- Harder difficulties play differently (2026-12-18 blind check): builds a run's waves with its difficulty's twists
-- (Config.DifficultyTwists) and the stats each monster spawns with (Elite, Mythic affixes). Server (GameService,
-- EnemyService) and screens (the difficulty card) both use it, and so does the offline check
-- (scripts/check_twists.luau), so the waves a player is told about are the waves that come.
local Config = require(script.Parent.Config)

local Twists = {}

local function has(list, value)
	return list ~= nil and table.find(list, value) ~= nil
end

-- every pair of affixes in a fixed order: (1,2) (1,3) ... (4,5)
local function pairsOf(count)
	local out = {}
	for i = 1, count - 1 do
		for j = i + 1, count do
			table.insert(out, { i, j })
		end
	end
	return out
end

-- the Mythic affixes of a tier (a list of Config.MythicAffixes entries; empty below Mythic)
function Twists.Affixes(difficultyId, tier)
	local rules = Config.DifficultyTwists[difficultyId or ""]
	if not rules or not rules.Affixes then
		return {}
	end
	local list = Config.MythicAffixes
	local combos = pairsOf(#list)
	local pick = combos[(math.max(1, math.floor(tier or 1)) - 1) % #combos + 1]
	local out = {}
	for _, index in pick do
		table.insert(out, list[index])
	end
	return out
end

-- one short line for the difficulty card ("Swift + Brood"); nil when the difficulty has no affixes
function Twists.AffixLine(difficultyId, tier)
	local names = {}
	for _, affix in Twists.Affixes(difficultyId, tier) do
		table.insert(names, affix.Name)
	end
	return #names > 0 and table.concat(names, " + ") or nil
end

local function copyGroup(group)
	return table.clone(group)
end

-- can this group's monsters turn Elite?
local function eliteable(group)
	local stats = Config.Enemies[group.Enemy]
	return stats and not stats.Boss and not stats.Loot and not stats.Rescue and not stats.Ward
end

-- the waves of a run: the map's waves with the difficulty's twists worked in. A new table (the map's stay as they are).
-- Group fields added: EliteEvery (every n-th monster is Elite), Ambush (starts at the road's middle corner),
-- Guest (a visitor group, from Config.MapGuests).
function Twists.Waves(baseWaves, difficultyId, tier, mapId)
	local rules = Config.DifficultyTwists[difficultyId or ""]
	local out = {}
	local guestTurn = 0
	local guests = Config.MapGuests[mapId or ""] or {}
	local flyers
	for _, affix in Twists.Affixes(difficultyId, tier) do
		flyers = flyers or affix.Flyers
	end
	local middle = math.max(2, math.ceil(#(Config.Maps[mapId or ""] or Config.Maps.CursedForest).Path / 2))
	for waveNumber, base in ipairs(baseWaves) do
		local wave = { Title = base.Title, Level = base.Level }
		for _, group in ipairs(base) do
			table.insert(wave, copyGroup(group))
		end
		if rules then
			local boss = false
			for _, group in ipairs(wave) do
				local stats = Config.Enemies[group.Enemy]
				boss = boss or (stats and stats.Boss == true)
			end
			-- elites: in the wave's toughest group that may turn Elite
			if rules.Elite and waveNumber >= rules.Elite.From then
				local best, bestHealth = nil, -1
				for _, group in ipairs(wave) do
					local stats = Config.Enemies[group.Enemy]
					if eliteable(group) and stats.Health > bestHealth then
						best, bestHealth = group, stats.Health
					end
				end
				if best then
					-- at least one Elite in the group, however small it is
					best.EliteEvery = math.min(rules.Elite.Every, best.Count)
				end
			end
			-- an ambush: the wave's last plain group jumps out at the middle corner (never a boss wave: the boss walks
			-- the whole road, that's its fight)
			if has(rules.Ambush, waveNumber) and not boss then
				for i = #wave, 1, -1 do
					local group = wave[i]
					if eliteable(group) and not group.StartCorner then
						group.StartCorner = middle
						group.Ambush = true
						break
					end
				end
			end
			-- visitors from another land, at the end of the wave
			if has(rules.Guests, waveNumber) and #guests > 0 then
				guestTurn += 1
				local enemy = guests[(guestTurn - 1) % #guests + 1]
				table.insert(wave, { Enemy = enemy, Count = Config.GuestGroup.Count + waveNumber // 2,
					Gap = Config.GuestGroup.Gap, Delay = Config.GuestGroup.Delay, Guest = true })
			end
			-- Mythic Stormfront: Thunder Rocs in every wave from From
			if flyers and waveNumber >= flyers.From then
				table.insert(wave, { Enemy = "ThunderRoc", Count = flyers.Count + waveNumber // 4, Gap = 1, Delay = 1,
					Guest = true, Affix = true })
			end
		end
		table.insert(out, wave)
	end
	return out
end

-- the stats one monster spawns with: its own (Config.Enemies), or a copy with Elite and the Mythic affixes worked in.
-- mods = { Elite = true, Affixes = { ... } } or nil. Returns stats and the extra health multiplier.
function Twists.Stats(name, mods)
	local base = Config.Enemies[name]
	if not mods or not base or base.Ward or base.Dummy then
		return base, 1
	end
	local elite = mods.Elite and not base.Boss and not base.Loot and not base.Rescue
	local affixes = mods.Affixes or {}
	if not elite and #affixes == 0 then
		return base, 1
	end
	local stats = table.clone(base)
	stats.BaseName = base.DisplayName -- the look it was painted as (EnemyService keeps its colours)
	local health = 1
	if elite then
		local rules = Config.Elite
		stats.Elite = true
		stats.DisplayName = "Elite " .. base.DisplayName
		health *= rules.Health
		stats.Armor = (stats.Armor or 0) + rules.Armor
		stats.Size = base.Size * rules.Size
		stats.Gold = math.floor(base.Gold * rules.Gold + 0.5)
		stats.DropChance = base.DropChance and math.min(1, base.DropChance * rules.DropChance) or nil
		stats.GemChance = math.max(base.GemChance or 0, rules.GemChance)
		stats.Gems = math.max(base.Gems or 0, 1)
	end
	for _, affix in affixes do
		if affix.Speed then
			stats.Speed *= affix.Speed
		end
		if affix.Armor and not base.Boss then
			stats.Armor = (stats.Armor or 0) + affix.Armor
		end
		if affix.Regen then
			stats.Regen = affix.Regen
		end
		if affix.Split and not base.Boss and not base.SplitInto and base.Health >= affix.Split.MinHealth then
			stats.SplitInto = affix.Split.Into
			stats.SplitCount = affix.Split.Count
		end
	end
	return stats, health
end

return Twists
