-- Everything about gear (weapons, helmets, armor, boots, trinkets):
-- rarities, stats, names, upgrade costs. Shared so the screen can show
-- the same numbers the server uses.
local Items = {}

Items.Rarities = {
	{ Name = "Common", Color = Color3.fromRGB(190, 190, 190), Mult = 1, Stats = 1, Scrap = 1, Weight = 60 },
	{ Name = "Uncommon", Color = Color3.fromRGB(90, 220, 90), Mult = 1.25, Stats = 2, Scrap = 3, Weight = 25 },
	{ Name = "Rare", Color = Color3.fromRGB(70, 150, 255), Mult = 1.55, Stats = 2, Scrap = 8, Weight = 10, Beam = true },
	{ Name = "Epic", Color = Color3.fromRGB(180, 90, 255), Mult = 1.9, Stats = 3, Scrap = 18, Weight = 4, Beam = true },
	{ Name = "Legendary", Color = Color3.fromRGB(255, 160, 40), Mult = 2.4, Stats = 3, Scrap = 40, Weight = 0.9, Beam = true },
	{ Name = "Mythic", Color = Color3.fromRGB(255, 70, 120), Mult = 3, Stats = 4, Scrap = 90, Weight = 0.1, Beam = true },
}

-- what the stats do (all are percents)
Items.Stats = {
	Power = { Name = "Power", Text = "hero damage", Base = 4, PerLevel = 0.6 },
	Command = { Name = "Command", Text = "defender damage", Base = 4, PerLevel = 0.6 },
	Engineering = { Name = "Engineering", Text = "defender speed and range", Base = 2.5, PerLevel = 0.35 },
	Crit = { Name = "Crit", Text = "chance for double hero damage", Base = 2, PerLevel = 0.15, Max = 60 },
	GoldFind = { Name = "Gold Find", Text = "more gold after each run", Base = 5, PerLevel = 0.5 },
}
Items.StatOrder = { "Power", "Command", "Engineering", "Crit", "GoldFind" }

Items.Slots = { "Weapon", "Helmet", "Armor", "Boots", "Trinket" }
Items.SlotWeights = { Weapon = 40, Helmet = 15, Armor = 15, Boots = 15, Trinket = 15 }
-- each slot leans towards one stat (it always has that one)
Items.SlotMainStat = { Weapon = "Power", Helmet = "Command", Armor = "Engineering", Boots = "Crit", Trinket = "GoldFind" }

-- the Swordmaster's weapon types change how the sword hit (F) works
Items.WeaponTypes = {
	Longsword = { Name = "Longsword", Damage = 1, Cooldown = 0.5, Range = 10, Targets = 3, Text = "Balanced" },
	Greatsword = { Name = "Greatsword", Damage = 1.7, Cooldown = 0.85, Range = 13, Targets = 6, Text = "Slow, hits a crowd" },
	TwinBlades = { Name = "Twin Blades", Damage = 0.55, Cooldown = 0.25, Range = 9, Targets = 1, Text = "Very fast, one goblin" },
	-- the bosses' own weapons (Config.BossRewards): never rolled at random, only from their boss.
	-- the Goblin King's:
	-- ArmorBreak = seconds an armored enemy you hit takes full damage, from you AND from every defender
	KingsCleaver = { Name = "King's Cleaver", Short = "cracks armor", Model = "gear_boss_kingscleaver", Damage = 1.3, Cooldown = 0.65, Range = 12, Targets = 4, ArmorBreak = 3,
		Text = "Cracks armor: armored enemies you hit take full damage from you and your defenders for 3 s" },
	-- the Molten Golem's (Config.BossRewards): Quake = your hits shake the ground every Every seconds: enemies within
	-- Radius of the one you hit walk at Slow x speed for Time seconds (crowd control for the lane)
	CinderMaul = { Name = "Cinder Maul", Short = "slows crowds", Model = "gear_boss_cindermaul", Damage = 1.5, Cooldown = 0.8, Range = 12, Targets = 5,
		Quake = { Every = 2.5, Radius = 10, Slow = 0.65, Time = 2 },
		Text = "Quakes: every 2.5 s a hit slows the enemies around it to 65% speed for 2 s" },
	-- the Shadow Queen's (Config.BossRewards): Mark = enemies you hit take Bonus more damage from your defenders for
	-- Time seconds (the hero picks the target, the defenders finish it)
	NightglassBlades = { Name = "Nightglass Blades", Short = "marks for defenders", Model = "gear_boss_nightglass", Damage = 0.6, Cooldown = 0.25, Range = 9, Targets = 1,
		Mark = { Time = 3, Bonus = 0.25 },
		Text = "Shadow mark: enemies you hit take 25% more damage from your defenders for 3 s" },
	-- the Storm Roc's (Stormspire Cliffs, map 4, Config.BossRewards): Skybolt = every Every seconds a hit calls lightning
	-- down on up to Targets enemies within Radius of the one you hit, flyers first, for Share of the hit (the hero's
	-- answer to the Thunder Rocs that fly out of the walls' and the Flame Cannon's reach)
	-- Model: its own Tripo model (art/tripo/items.py), shown once Art.Models has an id; until then the plain sword
	Stormcaller = { Name = "Stormcaller Blade", Short = "strikes flyers", Model = "gear_boss_stormcaller", Damage = 1.05, Cooldown = 0.5, Range = 11, Targets = 3,
		Skybolt = { Every = 3, Radius = 18, Targets = 2, Share = 0.6 },
		Text = "Skybolt: every 3 s a hit calls lightning on 2 more enemies, flyers first" },
	-- the Bone King's (Sunken Crypt, map 5, Config.BossRewards): Gravelight = every hit lights up the veiled enemies
	-- within Radius for Time seconds, so every defender can aim at them (a Hex Lantern you carry)
	GravelightBlade = { Name = "Gravelight Greatblade", Short = "reveals veiled", Model = "gear_boss_gravelight", Damage = 1.6, Cooldown = 0.8, Range = 13, Targets = 5,
		Gravelight = { Radius = 12, Time = 3 },
		Text = "Grave light: your hits show veiled enemies near them to your defenders for 3 s" },
}
Items.WeaponTypeOrder = { "Longsword", "Greatsword", "TwinBlades" }
-- how each weapon is drawn in the Swordmaster's hand: Long, Great or Twin (both hands)
Items.WeaponLooks = { Longsword = "Long", Greatsword = "Great", TwinBlades = "Twin", KingsCleaver = "Great",
	CinderMaul = "Great", NightglassBlades = "Twin", Stormcaller = "Long", GravelightBlade = "Great" }
Items.ArmorNames = { Helmet = { "Helm", "Hood", "Crown" }, Armor = { "Chestplate", "Tunic", "Mail" },
	Boots = { "Boots", "Sandals", "Greaves" }, Trinket = { "Amulet", "Ring", "Charm" } }

Items.Prefixes = {
	{ "Rusty", "Chipped", "Old", "Bent", "Budget" },
	{ "Sturdy", "Sharp", "Polished", "Trusty" },
	{ "Gleaming", "Runed", "Moonlit", "Sneaky" },
	{ "Arcane", "Stormforged", "Shadow", "Frostbitten" },
	{ "Kingsbane", "Sunfire", "Dragonbone", "Starfall" },
	{ "Mythic", "Void-Touched", "World-Ending", "Absolutely Cracked" },
}
-- very rare joke names for Mythic items
Items.MemeNames = {
	Weapon = { "Goblin Bonker 9000", "The Last Braincell", "Certified Pointy Stick", "Big Sword Energy" },
	Helmet = { "Thinking Cap (Unused)", "Hat of Infinite Rizz" },
	Armor = { "Hoodie of Main Character Energy" },
	Boots = { "Zoomies" },
	Trinket = { "Lucky Rock", "Pebble of Pure Vibes" },
}

Items.MaxPlus = 10
-- awakening (shared/Loot): a named Legendary or boss weapon gets this much more of every stat per step
Items.AwakenSteps = 3
Items.AwakenStat = 0.08
Items.BackpackSize = 60

-- the backpack holds only loot: what is worn sits in its slot and takes no backpack space (Lemp 2026-12-01)
function Items.Loot(items, gear)
	local loot = {}
	for _, item in items do
		if gear[item.slot] ~= item.id then
			table.insert(loot, item)
		end
	end
	return loot
end

-- a stat's value on an item, with its +level and awakening included
function Items.StatValue(item, stat)
	local v = item.stats[stat]
	if not v then
		return 0
	end
	return v * (1 + 0.1 * (item.plus or 0)) * (1 + Items.AwakenStat * (item.awaken or 0))
end

-- the +level an item has once it is worn in place of `worn`: the +level belongs to the slot, so a new item keeps the
-- higher of the two (core loop blind test 2026-12-10: upgrades were lost on replace, so nobody wanted to switch)
function Items.CarriedPlus(item, worn)
	return math.max(item.plus or 0, worn and worn.plus or 0)
end

-- how strong an item is without its +level (the +level moves with the slot, so two items compare without it).
-- Not rounded, so a small upgrade still counts.
function Items.BaseMight(item)
	local might = 0
	for stat, v in item.stats do
		might += v * (1 + Items.AwakenStat * (item.awaken or 0)) * (Items.MightWeights[stat] or 1)
	end
	return might
end

function Items.UpgradeCost(item)
	local plus = item.plus or 0
	if plus >= Items.MaxPlus then
		return nil, nil
	end
	local gold = math.floor(25 * (plus + 1) ^ 1.7 * (1 + item.rarity * 0.3))
	local scrap = 0
	if plus >= 7 then
		scrap = (plus - 6) * 2 * item.rarity -- the last steps also need scrap
	end
	return gold, scrap
end

-- Gear sets (Loot screen): save what you wear in a slot, put it all back on in one tap (research report: a
-- player must be able to try another build quickly). Free for everyone.
Items.GearSets = 3
-- Auto-salvage (Loot screen): new drops up to this rarity that are worse than what you wear in their slot become
-- scrap straight away. 0 = off. The choices the button steps through:
Items.AutoSalvageSteps = { 0, 1, 2 } -- off, Common, Common and Uncommon

function Items.SalvageValue(item)
	return Items.Rarities[item.rarity].Scrap + (item.plus or 0) * 2
end

function Items.DisplayName(item)
	return (item.plus and item.plus > 0) and (item.name .. " +" .. item.plus) or item.name
end

-- "Awakened 2/3" for a named Legendary or boss weapon ("" for anything else)
function Items.AwakenText(item)
	if not (item.named or item.boss) then
		return ""
	end
	return "Awakened " .. (item.awaken or 0) .. "/" .. Items.AwakenSteps
end

-- add up everything a player has equipped. equipped = { Weapon = item, ... }
-- one number for a set of gear (Might): every stat counts, rarer stats weigh more, upgrades included
Items.MightWeights = { Power = 1, Command = 1, Engineering = 1.5, Crit = 3, GoldFind = 0.5 }
function Items.Might(equipped)
	local might = 0
	for _, item in equipped do
		for stat in item.stats do
			might += Items.StatValue(item, stat) * (Items.MightWeights[stat] or 1)
		end
	end
	return math.floor(might + 0.5)
end

function Items.Totals(equipped)
	local totals = { Power = 0, Command = 0, Engineering = 0, Crit = 0, GoldFind = 0 }
	for _, item in equipped do
		for stat in item.stats do
			if totals[stat] then
				totals[stat] += Items.StatValue(item, stat)
			end
		end
	end
	totals.Crit = math.min(totals.Crit, Items.Stats.Crit.Max)
	return totals
end

function Items.FormatStat(stat, value)
	return string.format("+%.1f%% %s", value, Items.Stats[stat].Name)
end

return Items
