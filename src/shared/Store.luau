-- Skins (looks only, never stats) and the Robux shop.
--
-- ROBUX: create each game pass / developer product in Creator Hub
-- (your game > Monetization), then paste its ID number below instead of 0.
-- Anything with Id = 0 shows as "Coming soon" and can't be bought.
local Config = require(script.Parent.Config)
local GearLooks = require(script.Parent.GearLooks)
local Store = {}

-------------------------------------------------------------------------------
-- Game passes: bought once, kept forever
-------------------------------------------------------------------------------
Store.GamePasses = {
	VIP = { Id = 2094525044, Name = "VIP", Price = 399,
		Text = "VIP name tag, +50% daily reward gems, VIP cape" },
	BigBackpack = { Id = 2092377025, Name = "Bigger Backpack", Price = 199,
		Text = "Backpack holds 120 items instead of 60" },
	AutoCollect = { Id = 2094050984, Name = "Auto Collect", Price = 149,
		Text = "Your pets fetch loot twice as fast, from the whole map" },
	Speed3x = { Id = 2092245079, Name = "3x Speed", Price = 249,
		Text = "Adds a 3x step to the speed button" },
}
Store.GamePassOrder = { "VIP", "BigBackpack", "AutoCollect", "Speed3x" }

-------------------------------------------------------------------------------
-- Developer products: can be bought again and again
-------------------------------------------------------------------------------
Store.Products = {
	Gems100 = { Id = 3733004851, Name = "100 Gems", Price = 49, Gems = 100 },
	Gems550 = { Id = 3733004852, Name = "550 Gems", Price = 199, Gems = 550, Text = "10% bonus" },
	Gems1200 = { Id = 3733004856, Name = "1,200 Gems", Price = 399, Gems = 1200, Text = "20% bonus" },
	Gems2600 = { Id = 3733004858, Name = "2,600 Gems", Price = 799, Gems = 2600, Text = "30% bonus" },
	BoostXp = { Id = 3733004860, Name = "2x XP (30 min)", Price = 79, Boost = "Xp", Minutes = 30 },
	BoostGold = { Id = 3733004862, Name = "2x Gold (30 min)", Price = 79, Boost = "Gold", Minutes = 30 },
	-- time, not power: pets learn twice as fast, the max level stays the same for everyone
	-- (Id = 0 until the product is made in Creator Hub: it shows as "Coming soon")
	BoostPetXp = { Id = 0, Name = "Pet Trainer (30 min)", Price = 79, Boost = "PetXp", Minutes = 30,
		Text = "Your pets learn twice as fast" },
	SeasonPass = { Id = 3733004863, Name = "Season Pass", Price = 199, SeasonPass = true, -- (Lemp 2026-12-16: 199 a month, was 399 once)
		Text = "This month's paid rewards (skins, gems). Every reward up to your level right away" },
	StarterPack = { Id = 3733004864, Name = "Starter Pack", Price = 99, Gems = 300, Skin = "CapeHero", Once = true,
		Text = "300 gems + the Hero cape. Only once!" },
}
Store.ProductOrder = { "SeasonPass", "StarterPack", "Gems100", "Gems550", "Gems1200", "Gems2600", "BoostXp", "BoostGold", "BoostPetXp" }

-------------------------------------------------------------------------------
-- Skins: change looks only. Placeholders for now (colour changes = "Rare").
-- Target = a defender type, "Cape" or "Pet".
-------------------------------------------------------------------------------
Store.Skins = {
	-- defenders
	RangerRoyal = { Target = "Ranger", Name = "Royal Ranger", Tier = "Rare", Price = 80,
		Primary = Color3.fromRGB(70, 60, 140), Accent = Color3.fromRGB(255, 210, 80) },
	RangerShadow = { Target = "Ranger", Name = "Shadow Ranger", Tier = "Rare", Price = 80,
		Primary = Color3.fromRGB(35, 30, 45), Accent = Color3.fromRGB(170, 80, 255) },
	FlameCandy = { Target = "FlameCannon", Name = "Candy Cannon", Tier = "Rare", Price = 100,
		Primary = Color3.fromRGB(255, 150, 200), Accent = Color3.fromRGB(120, 230, 255) },
	FlameGold = { Target = "FlameCannon", Name = "Golden Cannon", Tier = "Rare", Price = 120,
		Primary = Color3.fromRGB(220, 170, 50), Accent = Color3.fromRGB(255, 240, 160) },
	FrostToxic = { Target = "FrostCrystal", Name = "Toxic Crystal", Tier = "Rare", Price = 100,
		Primary = Color3.fromRGB(60, 80, 50), Accent = Color3.fromRGB(120, 255, 80) },
	StormSunset = { Target = "StormObelisk", Name = "Sunset Obelisk", Tier = "Rare", Price = 120,
		Primary = Color3.fromRGB(120, 60, 60), Accent = Color3.fromRGB(255, 160, 60) },
	BallistaBone = { Target = "Ballista", Name = "Bone Ballista", Tier = "Rare", Price = 120,
		Primary = Color3.fromRGB(230, 225, 210), Accent = Color3.fromRGB(200, 40, 40) },
	-- hero capes
	CapeRed = { Target = "Cape", Name = "Red Cape", Tier = "Rare", Price = 60, Primary = Color3.fromRGB(190, 30, 40) },
	CapeNight = { Target = "Cape", Name = "Night Cape", Tier = "Rare", Price = 90, Primary = Color3.fromRGB(30, 30, 70),
		Accent = Color3.fromRGB(200, 200, 255) },
	CapeHero = { Target = "Cape", Name = "Hero Cape", Tier = "Rare", Price = 0, NotForSale = true,
		Source = "In the Starter Pack (Shop > Robux)",
		Primary = Color3.fromRGB(40, 110, 220), Accent = Color3.fromRGB(255, 220, 80) },
	CapeVIP = { Target = "Cape", Name = "VIP Cape", Tier = "Rare", Price = 0, NotForSale = true,
		Source = "Comes with the VIP pass (Shop > Robux)",
		Primary = Color3.fromRGB(255, 200, 40), Accent = Color3.fromRGB(255, 255, 255) },
	-- day 30 of the login calendar (Config.DailyCalendar): only earned by coming back 30 days in a row
	CapeLoyal = { Target = "Cape", Name = "Loyal Guardian Cape", Tier = "Rare", Price = 0, NotForSale = true,
		Source = "Day 30 of the Rewards calendar",
		Primary = Color3.fromRGB(120, 40, 150), Accent = Color3.fromRGB(255, 210, 90) },
	-- season 1 rewards
	CapeGoblin = { Target = "Cape", Name = "Goblin Hunter Cape", Tier = "Rare", Price = 0, NotForSale = true,
		Source = "Season 1: Goblin Uprising Pass (Dec 2026), level 10",
		Primary = Color3.fromRGB(90, 160, 60), Accent = Color3.fromRGB(255, 60, 60) },
	RangerGoblin = { Target = "Ranger", Name = "Goblin Ranger", Tier = "Rare", Price = 0, NotForSale = true,
		Source = "Season 1: Goblin Uprising Pass (Dec 2026), level 20",
		Primary = Color3.fromRGB(90, 160, 60), Accent = Color3.fromRGB(255, 220, 80) },
	BallistaSeason = { Target = "Ballista", Name = "Uprising Ballista", Tier = "Rare", Price = 0, NotForSale = true,
		Source = "Season 1: Goblin Uprising Pass (Dec 2026), level 30",
		Primary = Color3.fromRGB(60, 50, 80), Accent = Color3.fromRGB(120, 255, 120) },
	-- Mastery Atlas rewards (shared/Atlas Milestones): only earned by collecting stars across every map and difficulty
	CapeAtlas = { Target = "Cape", Name = "Cartographer's Cape", Tier = "Epic", Price = 0, NotForSale = true,
		Source = "Mastery Atlas: 30 stars (Season screen > Atlas)",
		Primary = Color3.fromRGB(46, 70, 112), Accent = Color3.fromRGB(226, 196, 120) },
	RangerAtlas = { Target = "Ranger", Name = "Wayfinder Ranger", Tier = "Epic", Price = 0, NotForSale = true,
		Source = "Mastery Atlas: 65 stars (Season screen > Atlas)",
		Primary = Color3.fromRGB(46, 70, 112), Accent = Color3.fromRGB(226, 196, 120) },
	-- Might styles: the colours (and bead shape) of the glow, sparks, ring and halo a hero EARNS with its gear
	-- (Config.MightRanks). A style only shows the parts the hero's rank has earned: you buy the look, never the rank.
	AuraForest = { Target = "Aura", Name = "Forest Glow", Tier = "Rare", Price = 0, Free = true,
		Primary = Color3.fromRGB(120, 220, 110), Accent = Color3.fromRGB(230, 255, 170),
		Description = "Leaf green. Shows what your Might rank has earned" },
	AuraEmber = { Target = "Aura", Name = "Ember Glow", Tier = "Epic", Price = 150,
		Primary = Color3.fromRGB(255, 120, 40), Accent = Color3.fromRGB(255, 225, 120),
		Description = "Ember orange. Shows what your Might rank has earned" },
	AuraFrost = { Target = "Aura", Name = "Frost Glow", Tier = "Epic", Price = 150,
		Primary = Color3.fromRGB(130, 215, 255), Accent = Color3.fromRGB(240, 250, 255),
		Description = "Ice blue. Shows what your Might rank has earned" },
	AuraVoid = { Target = "Aura", Name = "Void Glow", Tier = "Epic", Price = 220, Bead = "Block",
		Primary = Color3.fromRGB(150, 80, 255), Accent = Color3.fromRGB(255, 110, 220),
		Description = "Void purple, square shards. Shows what your Might rank has earned" },
	AuraGold = { Target = "Aura", Name = "Royal Glow", Tier = "Legendary", Price = 300, Bead = "Block",
		Primary = Color3.fromRGB(255, 205, 70), Accent = Color3.fromRGB(255, 250, 225),
		Description = "Royal gold, square shards. Shows what your Might rank has earned" },
	-- free ones, so everyone has something to show
	CapeGreen = { Target = "Cape", Name = "Forest Cape", Tier = "Rare", Price = 0, Free = true, Primary = Color3.fromRGB(50, 120, 60) },
	RangerForest = { Target = "Ranger", Name = "Forest Ranger", Tier = "Rare", Price = 0, Free = true,
		Primary = Color3.fromRGB(60, 100, 50), Accent = Color3.fromRGB(150, 220, 100) },
}
Store.SkinOrder = { "CapeGreen", "RangerForest", "CapeRed", "CapeNight", "RangerRoyal", "RangerShadow", "FlameCandy",
	"FlameGold", "FrostToxic", "StormSunset", "BallistaBone", "CapeHero", "CapeVIP",
	"AuraForest", "AuraEmber", "AuraFrost", "AuraVoid", "AuraGold" }
-- the raid's weekly track (shared/Raid Milestones): earned only, never sold. Colour capes on the cape model until
-- their painted raid capes are made (raid art list, docs/raid.md).
Store.Skins.CapeRaid = { Target = "Cape", Name = "Raider's Cape", Tier = "Rare", Price = 0, NotForSale = true,
	Source = "Win the Raid of the Week in 4 different weeks", Picture = "cape_raid",
	Primary = Color3.fromRGB(150, 40, 40), Accent = Color3.fromRGB(255, 205, 90) }
Store.Skins.CapeRaidLegend = { Target = "Cape", Name = "Raid Legend Cape", Tier = "Rare", Price = 0, NotForSale = true,
	Source = "Win the Raid of the Week in 12 different weeks", Picture = "cape_raid_legend",
	Primary = Color3.fromRGB(30, 30, 40), Accent = Color3.fromRGB(255, 205, 90) }
table.insert(Store.SkinOrder, "CapeRaid")
table.insert(Store.SkinOrder, "CapeRaidLegend")

-- Themed tower skins (2026-12-08, Lemp: "tower skins for each tower, at least 2 themed skins"): a whole painted
-- model per level, "<level look>_<theme>" (art/tripo/skins, Art.Models), with the same parts, muzzles and size as the
-- level look, so it aims, shoots and upgrades the same. Sold directly for Gems (earned in play: a free path), never in
-- a random crate. Until a themed model has loaded the plain look shows.
-- Themed tower skins (Lemp 2026-12-08, decision card): 99 Robux each, or free with 90 theme tokens. No gem price:
-- gems come fast in play (about 70 a Normal win, plus the daily login), and Lemp's rule is "either cashing or playing
-- for longer times". Tokens come only from map wins (campaign or challenge), more on harder difficulties, never from
-- daily logins. A win is about 12 minutes with the walk back, so about 5 wins an hour: Normal 10 tokens an hour,
-- 90 tokens = about 9 hours of play per skin (Hard about 6 hours, Insane about 4.5 hours).
Store.ThemeTokens = {
	Price = 90,
	PerWin = { Easy = 1, Normal = 2, Hard = 3, Insane = 4, Mythic = 4 },
}
Store.ThemeSkinRobux = 99
-- the developer products of the themed skins (made 2026-12-09 through Open Cloud, 99 Robux each, Lemp's pick)
Store.ThemeSkinProducts = {
	RangerFrostfall = 3742150640,
	FlameCannonFrostfall = 3742150646,
	FrostCrystalFrostfall = 3742150649,
	StormObeliskFrostfall = 3742150652,
	BallistaFrostfall = 3742150654,
	BarricadeFrostfall = 3742150657,
	RangerScrapworks = 3742150661,
	FlameCannonScrapworks = 3742150663,
	FrostCrystalScrapworks = 3742150665,
	StormObeliskScrapworks = 3742150669,
	BallistaScrapworks = 3742150671,
	BarricadeScrapworks = 3742150674,
}
Store.SkinThemes = {
	frostfall = { Name = "Frostfall", Description = "Snow caps, fairy lights and gifts",
		Primary = Color3.fromRGB(196, 44, 52), Accent = Color3.fromRGB(240, 248, 255) },
	scrapworks = { Name = "Scrapworks", Description = "Built from goblin junk: pots, cogs and patches",
		Primary = Color3.fromRGB(184, 98, 46), Accent = Color3.fromRGB(122, 140, 62) },
}
for _, theme in { "frostfall", "scrapworks" } do
	local t = Store.SkinThemes[theme]
	for _, target in Config.TowerOrder do
		if Config.Towers[target].StandIn then
			continue -- (no themed skin for a defender whose own look is not made yet)
		end
		local id = target .. t.Name
		Store.Skins[id] = { Target = target, Theme = theme, Name = t.Name .. " " .. Config.Towers[target].DisplayName,
			Tier = "Epic", Price = 0, Robux = Store.ThemeSkinRobux, Product = "Skin" .. id, TokenPrice = Store.ThemeTokens.Price,
			Primary = t.Primary, Accent = t.Accent, Description = t.Description }
		table.insert(Store.SkinOrder, id)
		-- one developer product per skin (Store.ThemeSkinProducts; Id 0 would show "Robux: soon")
		Store.Products["Skin" .. id] = { Id = Store.ThemeSkinProducts[id] or 0, Name = Store.Skins[id].Name,
			Price = Store.ThemeSkinRobux, Skin = id }
	end
end

local defenderSet = {
	Ranger = "Brambleguard", FlameCannon = "Cinderforge", FrostCrystal = "Rimewarden",
	StormObelisk = "Riftkeeper", Ballista = "Cinderforge",
}
-- the 8 gear sets are sold (Lemp 2026-12-15, prices in GearLooks.SetPrices): each piece for Robux or gems in the
-- Wardrobe, the full set for Robux only (Shop > Skins > Outfits). The set's matching defender and pet looks come
-- with the full set, or once a player owns all five pieces of it (DataService.CompleteSets).
-- Developer product ids (made through Open Cloud with scripts/devproducts.py; 0 = not made yet, shows "Robux: soon"):
-- "Look<slot><set>" for a single piece, "Set<set>" for the full set.
-- (2026-12-16, Lemp: "yes do all") the 40 set pieces and 8 full sets, made through Open Cloud
-- (scripts/devproducts.py gear-sets)
Store.GearLookProducts = {
	SetBrambleguard = 3746761095,
	LookSwordsBrambleguard = 3746773515,
	LookArmorSkinsBrambleguard = 3746773573,
	LookHelmSkinsBrambleguard = 3746773579,
	LookBootSkinsBrambleguard = 3746773587,
	LookAmuletSkinsBrambleguard = 3746773591,
	SetCinderforge = 3746773596,
	LookSwordsCinderforge = 3746773601,
	LookArmorSkinsCinderforge = 3746773606,
	LookHelmSkinsCinderforge = 3746773611,
	LookBootSkinsCinderforge = 3746773616,
	LookAmuletSkinsCinderforge = 3746773623,
	SetRimewarden = 3746773628,
	LookSwordsRimewarden = 3746773638,
	LookArmorSkinsRimewarden = 3746773642,
	LookHelmSkinsRimewarden = 3746773646,
	LookBootSkinsRimewarden = 3746773650,
	LookAmuletSkinsRimewarden = 3746773656,
	SetRiftkeeper = 3746773663,
	LookSwordsRiftkeeper = 3746773671,
	LookArmorSkinsRiftkeeper = 3746773677,
	LookHelmSkinsRiftkeeper = 3746773684,
	LookBootSkinsRiftkeeper = 3746773688,
	LookAmuletSkinsRiftkeeper = 3746773691,
	SetHearthwatch = 3746773701,
	LookSwordsHearthwatch = 3746773712,
	LookArmorSkinsHearthwatch = 3746773720,
	LookHelmSkinsHearthwatch = 3746773724,
	LookBootSkinsHearthwatch = 3746773729,
	LookAmuletSkinsHearthwatch = 3746773734,
	SetLanternwood = 3746773739,
	LookSwordsLanternwood = 3746773743,
	LookArmorSkinsLanternwood = 3746773746,
	LookHelmSkinsLanternwood = 3746773755,
	LookBootSkinsLanternwood = 3746773761,
	LookAmuletSkinsLanternwood = 3746773765,
	SetMoonstone = 3746773771,
	LookSwordsMoonstone = 3746773773,
	LookArmorSkinsMoonstone = 3746773776,
	LookHelmSkinsMoonstone = 3746773780,
	LookBootSkinsMoonstone = 3746773786,
	LookAmuletSkinsMoonstone = 3746773794,
	SetSuncrest = 3746773798,
	LookSwordsSuncrest = 3746773803,
	LookArmorSkinsSuncrest = 3746773810,
	LookHelmSkinsSuncrest = 3746773812,
	LookBootSkinsSuncrest = 3746773819,
	LookAmuletSkinsSuncrest = 3746773827,
}
local PIECE_NAMES = { Swords = "weapons", ArmorSkins = "armor", HelmSkins = "helm", BootSkins = "boots", AmuletSkins = "amulet" }
Store.SetSkins = {} -- [set id] = { the Store.Skins ids that come with the full set }
local function addMatchingLook(set, target, name)
	local id = set.Id .. target
	Store.Skins[id] = { Target = target, Name = set.Name .. " " .. name, Price = 0, NotForSale = true,
		Source = "Comes with the " .. set.Name .. " set (Shop > Skins > Outfits, or all five pieces in the Wardrobe)",
		Primary = set.PaintTint, Accent = set.Color, TintStrength = 0.65, Description = set.Finish }
	table.insert(Store.SkinOrder, id)
	table.insert(Store.SetSkins[set.Id], id)
end
local petSets = { Brambleguard = true, Cinderforge = true, Rimewarden = true, Riftkeeper = true }
for _, set in GearLooks.Sets do
	Store.SetSkins[set.Id] = {}
	for _, target in Config.TowerOrder do
		if defenderSet[target] == set.Id then
			addMatchingLook(set, target, Config.Towers[target].DisplayName)
		end
	end
	if petSets[set.Id] then
		addMatchingLook(set, "Pet", "Pet")
	end
	local id = set.Id .. "Outfit"
	Store.Skins[id] = { Target = "Outfit", Outfit = set.Id, Name = set.Name, Price = 0, Robux = GearLooks.SetRobux,
		Product = "Set" .. set.Id, GearSet = set.Id, Tier = "Legendary",
		Source = "Shop > Skins > Outfits, " .. GearLooks.SetRobux .. " Robux (or all five pieces in the Wardrobe)",
		Primary = set.PaintTint, Accent = set.Color, Description = set.Finish }
	table.insert(Store.SkinOrder, id)
	table.insert(Store.SetSkins[set.Id], id)
	Store.Products["Set" .. set.Id] = { Id = Store.GearLookProducts["Set" .. set.Id] or 0,
		Name = set.Name .. " full set", Price = GearLooks.SetRobux, GearSet = set.Id }
	for _, slot in GearLooks.Slots do
		local item = GearLooks.Find(slot.Id, set.Id)
		Store.Products[item.Product] = { Id = Store.GearLookProducts[item.Product] or 0,
			Name = item.Name .. " " .. PIECE_NAMES[slot.Id], Price = item.Robux, Look = { Kind = slot.Id, Id = set.Id } }
	end
end
Store.Skins.OriginalOutfit = { Target = "Outfit", Outfit = "Original", Name = "Original gear", Price = 0, Free = true,
	Primary = Color3.fromRGB(201, 194, 179), Description = "Restore the default look of all five slots" }
table.insert(Store.SkinOrder, "OriginalOutfit")
-------------------------------------------------------------------------------
-- Seasons (battle pass): one per calendar month (UTC). Season 1 = December 2026, Season 2 = January 2027...
-- Free track for everyone, paid track with the Season Pass (bought again each month, for that month only). Season
-- xp gathers with or without the pass: buying it hands over every paid reward up to the level already reached. A new month starts a new track:
-- every reward you reached but did not claim is handed over at your first visit of the new season (SeasonService),
-- so nothing is lost. The screens show the end date as a plain date, never a ticking countdown (6A: no pressure).
-- Pass XP: waves cleared, wins and claimed quests.
-------------------------------------------------------------------------------
Store.Season = {
	Id = 1,
	Name = "Season 1: Goblin Uprising",
	Levels = 30,
	XpPerLevel = 120,
	XpPerWave = 10,
	XpPerWin = 60,
	XpPerQuest = 50,
	FirstYear = 2026, FirstMonth = 12, -- the month of Season 1
}
-- the look of each season after the first, in turn (colour sets on the existing capes, Ranger and defenders: no new
-- art needed). Season 2 takes the first, season 3 the second... and round again with a new name number.
Store.SeasonThemes = {
	{ Name = "Frost Siege", Primary = Color3.fromRGB(120, 190, 240), Accent = Color3.fromRGB(240, 250, 255) },
	{ Name = "Ember Tide", Primary = Color3.fromRGB(150, 50, 30), Accent = Color3.fromRGB(255, 170, 60) },
	{ Name = "Crystal Bloom", Primary = Color3.fromRGB(60, 160, 150), Accent = Color3.fromRGB(255, 150, 210) },
	{ Name = "Storm Crown", Primary = Color3.fromRGB(40, 50, 100), Accent = Color3.fromRGB(255, 210, 90) },
	{ Name = "Crypt Lanterns", Primary = Color3.fromRGB(40, 90, 80), Accent = Color3.fromRGB(190, 255, 220) },
	{ Name = "Wild Hunt", Primary = Color3.fromRGB(90, 60, 40), Accent = Color3.fromRGB(170, 230, 90) },
}

-- the season of a moment (os.time(), UTC): { Id, Name, Theme, StartsAt, EndsAt, EndText }
local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
-- seconds since 1970 (UTC) at 00:00 on the 1st of a month (days-from-civil; os.time would read the local time zone)
local function monthStart(year, month)
	local y = month <= 2 and year - 1 or year
	local era = y // 400
	local yoe = y - era * 400
	local mp = (month + 9) % 12
	local doy = (153 * mp + 2) // 5
	local doe = yoe * 365 + yoe // 4 - yoe // 100 + doy
	return (era * 146097 + doe - 719468) * 86400
end
function Store.SeasonInfo(id)
	id = math.max(1, id)
	local months = Store.Season.FirstMonth - 1 + (id - 1)
	local year, month = Store.Season.FirstYear + months // 12, months % 12 + 1
	local nextYear, nextMonth = year + month // 12, month % 12 + 1
	local theme = id == 1 and { Name = "Goblin Uprising" } or Store.SeasonThemes[(id - 2) % #Store.SeasonThemes + 1]
	return {
		Id = id,
		Name = "Season " .. id .. ": " .. theme.Name,
		Theme = theme,
		StartsAt = monthStart(year, month),
		EndsAt = monthStart(nextYear, nextMonth),
		EndText = "Ends " .. MONTHS[nextMonth] .. " 1",
		MonthText = MONTHS[month] .. " " .. year,
	}
end
function Store.SeasonIdAt(t)
	local d = os.date("!*t", t)
	return math.max(1, (d.year - Store.Season.FirstYear) * 12 + d.month - Store.Season.FirstMonth + 1)
end
function Store.SeasonNow()
	return Store.SeasonInfo(Store.SeasonIdAt(os.time()))
end

-- the season-only looks and title of season `id` (2 and up): a cape, a Ranger look and a defender look in the
-- season's colours, and a title for reaching the end of the free track
local SEASON_TOWERS = { "Ballista", "FlameCannon", "FrostCrystal", "StormObelisk", "Ranger" }
function Store.SeasonLooks(id)
	return { Cape = "Season" .. id .. "Cape", Ranger = "Season" .. id .. "Ranger", Tower = "Season" .. id .. "Tower",
		Title = "Season" .. id }
end
local function addSeasonLooks(id)
	local info = Store.SeasonInfo(id)
	local looks, t = Store.SeasonLooks(id), info.Theme
	local towerTarget = SEASON_TOWERS[(id - 2) % #SEASON_TOWERS + 1]
	local source = info.Name .. " Pass (" .. info.MonthText .. "), level "
	Store.Skins[looks.Cape] = { Target = "Cape", Name = t.Name .. " Cape", Tier = "Rare", Price = 0, NotForSale = true,
		Source = source .. 10, Primary = t.Primary, Accent = t.Accent }
	Store.Skins[looks.Ranger] = { Target = "Ranger", Name = t.Name .. " Ranger", Tier = "Rare", Price = 0, NotForSale = true,
		Source = source .. 20, Primary = t.Primary, Accent = t.Accent }
	Store.Skins[looks.Tower] = { Target = towerTarget, Name = t.Name .. " " .. Config.Towers[towerTarget].DisplayName,
		Tier = "Epic", Price = 0, NotForSale = true, Source = source .. 30, Primary = t.Primary, Accent = t.Accent }
	if not Config.FindById(Config.Titles, looks.Title) then
		table.insert(Config.Titles, { Id = looks.Title, Name = t.Name .. " Veteran", Price = 0, SeasonOnly = true })
	end
end
-- every season up to this one (the looks of past seasons stay in their owners' wardrobes)
do
	local now = Store.SeasonNow()
	Store.Season.Id = now.Id
	Store.Season.Name = now.Name
	for id = 2, now.Id do
		addSeasonLooks(id)
	end
end

-- reward on each level of season `id` (default: this one): free, paid. Kinds: Gems, Gold, Skin, Title
function Store.SeasonReward(level, id)
	id = id or Store.Season.Id
	local free, paid
	local looks = id > 1 and Store.SeasonLooks(id)
	if level % 10 == 0 then
		free = { Kind = "Gems", Amount = 40 }
		if looks then
			paid = ({ [10] = { Kind = "Skin", Id = looks.Cape }, [20] = { Kind = "Skin", Id = looks.Ranger },
				[30] = { Kind = "Skin", Id = looks.Tower } })[level]
			if level == 30 then
				free = { Kind = "Title", Id = looks.Title } -- the end of the free track: the season's own title
			end
		else
			paid = ({ [10] = { Kind = "Skin", Id = "CapeGoblin" }, [20] = { Kind = "Skin", Id = "RangerGoblin" },
				[30] = { Kind = "Skin", Id = "BallistaSeason" } })[level]
		end
	elseif level % 5 == 0 then
		free = { Kind = "Gold", Amount = 500 }
		paid = level == 15 and id == 1 and { Kind = "Title", Id = "Uprising" } or { Kind = "Gems", Amount = 60 }
	elseif level % 2 == 0 then
		free = { Kind = "Gold", Amount = 200 }
		paid = { Kind = "Gems", Amount = 25 }
	else
		free = { Kind = "Gems", Amount = 10 }
		paid = { Kind = "Gold", Amount = 400 }
	end
	return free, paid
end

Store.FeaturedCount = 4 -- skins on offer each day
Store.FeaturedDiscount = 0.2 -- 20% off

-- today's featured skins (the same for everyone, changes at UTC midnight)
function Store.Featured()
	local day = os.time() // 86400
	local rng = Random.new(day * 4567)
	local pool = {}
	for _, id in Store.SkinOrder do
		local skin = Store.Skins[id]
		if skin.Price > 0 and not skin.NotForSale and not skin.Robux then
			table.insert(pool, id)
		end
	end
	local picked = {}
	for _ = 1, math.min(Store.FeaturedCount, #pool) do
		table.insert(picked, table.remove(pool, rng:NextInteger(1, #pool)))
	end
	return picked
end

function Store.PriceOf(skinId)
	local skin = Store.Skins[skinId]
	if not skin then
		return nil
	end
	if table.find(Store.Featured(), skinId) then
		return math.floor(skin.Price * (1 - Store.FeaturedDiscount))
	end
	return skin.Price
end

-- The looks of a themed tower skin, one per tower level, for the shop's full view (Lemp 2026-12-16: "make all levels
-- available"). Each is the model "<tower>_<Id>_<theme>"; the Oak Barricade's level 3 is one of two branches.
function Store.SkinStages(skin)
	if not skin or not skin.Theme or not Config.Towers[skin.Target] then
		return nil
	end
	if skin.Target == "Barricade" then
		return { { Id = "l1", Text = "Level 1" }, { Id = "l2", Text = "Level 2" },
			{ Id = "thorn", Text = "Thornwall" }, { Id = "root", Text = "Rootwall" } }
	end
	return { { Id = "l1", Text = "Level 1" }, { Id = "l2", Text = "Level 2" }, { Id = "l3", Text = "Level 3" } }
end

return Store
