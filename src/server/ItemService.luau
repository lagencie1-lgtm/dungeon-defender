-- Loot! Rolls gear, drops it for each player separately (everyone gets their
-- own drops, nobody steals yours), the Victory Chest, and the backpack:
-- equip, upgrade with gold, salvage into scrap.
-- The server decides every drop, so nobody can cheat loot in.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Loot = require(ReplicatedStorage.Shared.Loot)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Sound = require(script.Parent.Sound)
local State = require(script.Parent.State)
local QuestService = require(script.Parent.QuestService)
local Telemetry = require(script.Parent.Telemetry)

local ItemService = {}

local pending = {} -- [player] = { [dropId] = { item, position } }
local runUpgrade = {} -- [player] = true once an item that beats what is worn arrived this run (bad-luck shield)
local PICKUP_RANGE = 10 -- a bit bigger than the client's, for lag

-- drop chances per goblin type (the boss always gives the Victory Chest)
local DROP_CHANCE = { Goblin = 0.018, Runner = 0.018, Brute = 0.09, LootGoblin = 0.6, GoblinKing = 0 }
-- item level bonus and rarity luck per difficulty
-- Easy drops much worse loot; Insane the best
local DIFF_LEVEL = { Easy = -4, Normal = 3, Hard = 9, Insane = 16 }
local DIFF_LUCK = { Easy = 0.25, Normal = 1, Hard = 1.8, Insane = 3.2 }
local DIFF_DROPS = { Easy = 0.5, Normal = 1, Hard = 1.2, Insane = 1.5, Mythic = 1.5 }
DIFF_LEVEL.Mythic, DIFF_LUCK.Mythic = DIFF_LEVEL.Insane, DIFF_LUCK.Insane

-- item level bonus and luck, with the Mythic tier on top (Config.Mythic)
local function levelBonus(difficultyId)
	local bonus = DIFF_LEVEL[difficultyId] or 0
	if difficultyId == "Mythic" then
		bonus += Config.Mythic.ItemLevel * (State.Get("Tier") or 1)
	end
	return bonus
end
local function luckOf(difficultyId)
	local luck = DIFF_LUCK[difficultyId] or 1
	if difficultyId == "Mythic" then
		luck += Config.Mythic.Luck * (State.Get("Tier") or 1)
	end
	return luck
end

local rng = Random.new()

local function pickWeighted(weights)
	local total = 0
	for _, w in weights do
		total += w
	end
	local r = rng:NextNumber() * total
	for key, w in weights do
		r -= w
		if r <= 0 then
			return key
		end
	end
	return next(weights)
end

local function rollRarity(luck, minRarity)
	local weights = {}
	for i, r in Items.Rarities do
		if i >= (minRarity or 1) then
			-- luck makes the better rarities more likely
			weights[i] = i >= 3 and r.Weight * luck or r.Weight
		end
	end
	return pickWeighted(weights)
end

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

-- makes a brand-new item
function ItemService.Roll(itemLevel, luck, minRarity, slot)
	slot = slot or pickWeighted(Items.SlotWeights)
	local rarity = rollRarity(luck or 1, minRarity)
	local r = Items.Rarities[rarity]

	-- which stats: the slot's main stat, plus random others
	local stats = {}
	local mainStat = Items.SlotMainStat[slot]
	local chosen = { mainStat }
	local others = {}
	for _, s in Items.StatOrder do
		if s ~= mainStat then
			table.insert(others, s)
		end
	end
	while #chosen < r.Stats and #others > 0 do
		table.insert(chosen, table.remove(others, rng:NextInteger(1, #others)))
	end
	for _, s in chosen do
		local info = Items.Stats[s]
		local value = (info.Base + itemLevel * info.PerLevel) * r.Mult * rng:NextNumber(0.8, 1.2)
		stats[s] = math.floor(value * 10 + 0.5) / 10
	end

	local base, name
	if slot == "Weapon" then
		base = pick(Items.WeaponTypeOrder)
		name = pick(Items.Prefixes[rarity]) .. " " .. Items.WeaponTypes[base].Name
	else
		base = pick(Items.ArmorNames[slot])
		name = pick(Items.Prefixes[rarity]) .. " " .. base
	end
	if rarity == #Items.Rarities and rng:NextNumber() < 0.5 then
		name = pick(Items.MemeNames[slot])
	end

	return {
		id = HttpService:GenerateGUID(false):sub(1, 12),
		slot = slot,
		base = base,
		rarity = rarity,
		ilvl = itemLevel,
		stats = stats,
		plus = 0,
		name = name,
		new = true,
	}
end

-- a named Legendary (shared/Loot) at an item level: its fixed stats, rolled a bit higher than a plain Legendary
function ItemService.RollNamed(namedId, itemLevel)
	local n = Loot.Named[namedId]
	local r = Items.Rarities[5]
	local stats = {}
	for _, stat in n.Stats do
		local info = Items.Stats[stat]
		stats[stat] = math.floor((info.Base + itemLevel * info.PerLevel) * r.Mult * Loot.NamedStatMult
			* rng:NextNumber(0.95, 1.1) * 10 + 0.5) / 10
	end
	return {
		id = HttpService:GenerateGUID(false):sub(1, 12),
		slot = n.Slot,
		base = n.Base,
		rarity = 5,
		ilvl = itemLevel,
		stats = stats,
		plus = 0,
		awaken = 0,
		name = n.Name,
		named = namedId,
		new = true,
	}
end

-------------------------------------------------------------------------------
-- backpack helpers
-------------------------------------------------------------------------------
local function findItem(profile, id)
	for i, item in profile.Items do
		if item.id == id then
			return item, i
		end
	end
	return nil, nil
end

local function equippedItems(profile)
	local result = {}
	for slot, id in profile.Gear do
		local item = findItem(profile, id)
		if item then
			result[slot] = item
		end
	end
	return result
end

-- puts gear bonuses on the player so the hero and defenders can use them
function ItemService.ApplyBonuses(player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local equipped = equippedItems(profile)
	local totals = Items.Totals(equipped)
	for stat, value in totals do
		player:SetAttribute("Gear" .. stat, value)
	end
	-- Might: one number for how strong the gear is; it drives how grand the hero looks (Config.MightRanks)
	local might = Items.Might(equipped)
	player:SetAttribute("Might", might)
	player:SetAttribute("MightRank", Config.MightRankOf(might))
	local weapon = equipped.Weapon
	-- named Legendaries' effects (shared/Loot, HeroService): "Bramblehide:1,Magmaw:0" = worn ones and their awakening
	local perks = {}
	for _, slot in Items.Slots do
		local item = equipped[slot]
		if item and item.named and Loot.Named[item.named] then
			table.insert(perks, item.named .. ":" .. (item.awaken or 0))
		end
	end
	player:SetAttribute("Perks", table.concat(perks, ","))
	player:SetAttribute("WeaponAwaken", weapon and weapon.boss and (weapon.awaken or 0) or 0)
	player:SetAttribute("WeaponType", weapon and weapon.base or "Longsword")
	player:SetAttribute("WeaponRarity", weapon and weapon.rarity or 0)
	-- what shows on the hero: "Helm:3" = a Rare helm ("" = nothing worn)
	for _, slot in { "Helmet", "Armor" } do
		local item = equipped[slot]
		player:SetAttribute("Worn" .. slot, item and (item.base .. ":" .. item.rarity) or "")
	end
	ItemService.OnGearChanged(player)
end

-- set by HeroService: adds gear and stat points together
ItemService.OnGearChanged = function(_player) end

local function sendInventory(player)
	local profile = DataService.Get(player)
	if profile then
		Remotes.Inventory:FireClient(player, profile.Items, profile.Gear)
	end
end

-- sends the backpack again (after a trade, TradeService)
function ItemService.Refresh(player)
	sendInventory(player)
end

-- adds an item to the backpack. A full backpack salvages it into scrap.
local function addItem(player, item)
	local profile = DataService.Get(player)
	if not profile then
		return false
	end
	-- the wardrobe keeps this item's look, even when the item itself is salvaged right away
	if DataService.NoteFoundLook(player, item) then
		DataService.Publish(player)
	end
	-- a copy of a named Legendary or boss weapon you have merges into yours (awakening, shared/Loot)
	if (item.named or item.boss) and ItemService.MergeCopy(player, profile, item) then
		return true
	end
	-- an upgrade this run? (the +level moves with the slot, so the items compare without it)
	local wornNow = profile.Gear[item.slot] and findItem(profile, profile.Gear[item.slot])
	if not wornNow or Items.BaseMight(item) > Items.BaseMight(wornNow) * 1.0001 then
		runUpgrade[player] = true
	end
	if item.named then
		ItemService.NoteNamed(player, profile, item.named)
	end
	local capacity = player:GetAttribute("PassBigBackpack") and Items.BackpackSize * 2 or Items.BackpackSize
	player:SetAttribute("BackpackSize", capacity)
	if #Items.Loot(profile.Items, profile.Gear) >= capacity then
		profile.Scrap += Items.SalvageValue(item)
		DataService.Publish(player)
		Remotes.Notify:FireClient(player, "Backpack full! " .. item.name .. " was turned into scrap", Color3.fromRGB(255, 160, 80))
		return false
	end
	-- auto-salvage (the player's choice, Items.AutoSalvageSteps): a plain drop worse than what is worn in its slot
	local worn = profile.Gear[item.slot] and findItem(profile, profile.Gear[item.slot])
	if worn and item.rarity <= (profile.AutoSalvage or 0) and not item.boss and not item.named
		and Items.BaseMight(item) < Items.BaseMight(worn) then
		local scrap = Items.SalvageValue(item)
		profile.Scrap += scrap
		DataService.Publish(player)
		Remotes.Notify:FireClient(player, string.format("Auto-salvaged %s (+%d scrap)", item.name, scrap), Items.Rarities[item.rarity].Color)
		return false
	end
	table.insert(profile.Items, item)
	QuestService.Add(player, "Loot", 1)
	-- nothing in that slot yet? put it on straight away
	if not profile.Gear[item.slot] then
		profile.Gear[item.slot] = item.id
		ItemService.ApplyBonuses(player)
	end
	sendInventory(player)
	return true
end

-------------------------------------------------------------------------------
-- the loot hunt (shared/Loot): the Legends book, awakening, the bad-luck shield, the next goal
-------------------------------------------------------------------------------
-- the book on the player: { found = { [namedId] = true }, hunt = { [huntKey] = wins since the last drop } }
local function publishBook(player, profile)
	player:SetAttribute("LegendsBook", HttpService:JSONEncode({ found = profile.NamedFound or {}, hunt = profile.Hunt or {} }))
end
ItemService.PublishBook = function(player)
	local profile = DataService.Get(player)
	if profile then
		publishBook(player, profile)
	end
end

function ItemService.NoteNamed(player, profile, namedId)
	profile.NamedFound = profile.NamedFound or {}
	if not profile.NamedFound[namedId] then
		profile.NamedFound[namedId] = true
		publishBook(player, profile)
	end
end

-- the one you have of a named Legendary or boss weapon: the worn one first, else the most awakened
local function ownCopy(profile, item)
	local best = nil
	for _, own in profile.Items do
		if own.id ~= item.id and ((item.named and own.named == item.named) or (item.boss and not item.named and own.boss == item.boss)) then
			if profile.Gear[own.slot] == own.id then
				return own
			end
			if not best or (own.awaken or 0) > (best.awaken or 0) then
				best = own
			end
		end
	end
	return best
end

-- A copy merges into the one you have: one awakening step (up to Items.AwakenSteps), and if the copy rolled higher
-- (a harder difficulty, a Mythic tier) yours takes its numbers. A fully awakened one that the copy can't lift turns
-- the copy into scrap. Returns true when merged. The copy is marked for the reveal (item.merged).
function ItemService.MergeCopy(player, profile, item)
	local own = ownCopy(profile, item)
	if not own then
		return false
	end
	local stepped = (own.awaken or 0) < Items.AwakenSteps
	local lifted = Items.BaseMight({ stats = item.stats, awaken = own.awaken }) > Items.BaseMight({ stats = own.stats, awaken = own.awaken })
	if stepped then
		own.awaken = (own.awaken or 0) + 1
	end
	if lifted then
		own.stats = table.clone(item.stats)
		own.ilvl = item.ilvl
	end
	-- (6A: each payout shown once. The reveal that brought the copy says what it did: item.merged)
	if stepped or lifted then
		runUpgrade[player] = true
		item.merged = { awaken = own.awaken or 0, lifted = lifted and own.ilvl or nil }
		if profile.Gear[own.slot] == own.id then
			ItemService.ApplyBonuses(player)
		end
	else
		local scrap = Items.SalvageValue(item)
		profile.Scrap += scrap
		item.merged = { scrap = scrap }
		DataService.Publish(player)
	end
	if item.named then
		ItemService.NoteNamed(player, profile, item.named)
	end
	sendInventory(player)
	return true
end

-- a won run on a map counts for its named Legendary: Loot.NamedChance each win, sure by Loot.NamedSureBy
local function namedDrop(player, profile, mapId, difficultyId, itemLevel)
	local key = Loot.HuntKey(mapId, difficultyId)
	if not key then
		return
	end
	profile.Hunt = profile.Hunt or {}
	local count = (profile.Hunt[key] or 0) + 1
	if rng:NextNumber() < Loot.NamedChance or count >= Loot.NamedSureBy then
		profile.Hunt[key] = 0
		-- Mythic: any of the map's three, at the tier's item level (so they keep up with the climb)
		local namedId = Loot.NamedFor(mapId, difficultyId)
		if not namedId then
			namedId = Loot.NamedFor(mapId, pick(Loot.HuntDifficulties))
		end
		if namedId then
			local item = ItemService.RollNamed(namedId, itemLevel)
			local kept = addItem(player, item)
			Remotes.VictoryChest:FireClient(player, item, kept)
		end
	else
		profile.Hunt[key] = count
	end
	publishBook(player, profile)
end

-- the slot whose worn item is weakest for this item level (an empty slot first)
local function weakestSlot(profile, itemLevel)
	local best, bestScore = nil, math.huge
	for _, slot in Items.Slots do
		local worn = profile.Gear[slot] and findItem(profile, profile.Gear[slot])
		local info = Items.Stats[Items.SlotMainStat[slot]]
		local reference = (info.Base + itemLevel * info.PerLevel) * (Items.MightWeights[Items.SlotMainStat[slot]] or 1)
		local score = worn and Items.BaseMight(worn) / math.max(reference, 0.1) or -1
		if score < bestScore then
			best, bestScore = slot, score
		end
	end
	return best
end

-- the Boss Chest's item: Loot.SmartChest of the time in your weakest slot; after Loot.BadLuckRuns won runs without
-- an upgrade, a sure upgrade (the bad-luck shield)
function ItemService.ChestItem(player, itemLevel, luck)
	local profile = DataService.Get(player)
	if not profile then
		return ItemService.Roll(itemLevel, luck, 3)
	end
	local weakest = weakestSlot(profile, itemLevel)
	if (profile.DryRuns or 0) < Loot.BadLuckRuns then
		return ItemService.Roll(itemLevel, luck, 3, rng:NextNumber() < Loot.SmartChest and weakest or nil)
	end
	profile.DryRuns = 0
	local worn = profile.Gear[weakest] and findItem(profile, profile.Gear[weakest])
	local best, bestMight = nil, -1
	for _ = 1, 40 do
		local item = ItemService.Roll(itemLevel, luck, 3, weakest)
		local might = Items.BaseMight(item)
		if might > bestMight then
			best, bestMight = item, might
		end
	end
	local need = worn and Items.BaseMight(worn) * Loot.BadLuckMargin or 0
	if bestMight < need then
		-- still not enough (gear from a harder place): lift its numbers to a real upgrade
		local scale = need * (1.05 / Loot.BadLuckMargin) / math.max(bestMight, 0.1)
		for stat, v in best.stats do
			best.stats[stat] = math.floor(v * scale * 10 + 0.5) / 10
		end
	end
	Remotes.Notify:FireClient(player, Loot.BadLuckRuns .. " runs without an upgrade: this chest is one for your " .. string.lower(weakest),
		Color3.fromRGB(255, 220, 90))
	return best
end

-- The next goal after a run (6A: always a visible next goal): one line and how far along, or nil.
-- Order: this map's named Legendary hunt, the next difficulty here, awakening, the boss meter, any open hunt.
function ItemService.NextGoal(player, profile, mapId, difficultyId)
	local cleared = (profile.Cleared or {})[mapId] or {}
	local map = Config.Maps[mapId]
	local mapName = map and map.Name or mapId
	local found = profile.NamedFound or {}
	local hunt = profile.Hunt or {}
	local function huntGoal(namedId)
		local n = Loot.Named[namedId]
		local key = n.Map .. "/" .. n.Difficulty
		local wins = hunt[key] or 0
		local where = Config.Maps[n.Map] and Config.Maps[n.Map].Name or n.Map
		return { Text = string.format("Hunt the %s: %s %s, sure by win %d (%d of %d)", n.Name, where, n.Difficulty,
			Loot.NamedSureBy, wins, Loot.NamedSureBy), Progress = wins / Loot.NamedSureBy, Named = namedId }
	end
	-- 1. this map and difficulty's named Legendary
	local here = Loot.NamedFor(mapId, difficultyId)
	if here and not found[here] then
		return huntGoal(here)
	end
	-- 2. the next difficulty on this map (and its hunt)
	for _, d in Config.Difficulties do
		if d.Unlock == difficultyId and not d.Tiers then
			local namedId = Loot.NamedFor(mapId, d.Id)
			if cleared[difficultyId] then
				if namedId and not found[namedId] then
					return huntGoal(namedId)
				end
			else
				return { Text = string.format("Win %s on %s to open %s%s", difficultyId, mapName, d.Name,
					namedId and (" and the hunt for the " .. Loot.Named[namedId].Name) or ""), Progress = 0 }
			end
		end
	end
	-- 3. awaken what you have from here
	for _, item in profile.Items do
		if item.named == here and here and (item.awaken or 0) < Items.AwakenSteps then
			return { Text = string.format("Awaken the %s: %d/%d. Every copy from %s %s counts", item.name, item.awaken or 0,
				Items.AwakenSteps, mapName, difficultyId), Progress = (item.awaken or 0) / Items.AwakenSteps, Named = here }
		end
	end
	-- 4. this map's boss meter
	for bossName, bossMap in Loot.BossMaps do
		local reward = Config.BossRewards[bossName]
		if bossMap == mapId and reward and profile.BossFirst and profile.BossFirst[bossName] then
			local meter = profile.BossMeter and profile.BossMeter[bossName] or 0
			local weapon = Items.WeaponTypes[reward.Item]
			local awaken = 0
			for _, item in profile.Items do
				if item.boss == bossName and not item.named then
					awaken = math.max(awaken, item.awaken or 0)
				end
			end
			if awaken < Items.AwakenSteps then
				return { Text = string.format("Boss meter %d/%d: the next %s awakens yours (%d/%d)", meter, reward.Meter,
					weapon.Name, awaken, Items.AwakenSteps), Progress = meter / reward.Meter }
			end
		end
	end
	-- 5. any hunt that is open somewhere
	for _, namedId in Loot.NamedOrder do
		local n = Loot.Named[namedId]
		local open = Config.FindById(Config.Difficulties, n.Difficulty)
		local mapCleared = (profile.Cleared or {})[n.Map] or {}
		if not found[namedId] and (not open.Unlock or mapCleared[open.Unlock]) then
			return huntGoal(namedId)
		end
	end
	-- 6. the endless climb
	return { Text = "Climb the Mythic tiers: every tier drops the named Legendaries at a higher level", Progress = 0 }
end

-- end of a run, for each player: the named Legendary hunt, the bad-luck count, the next goal
function ItemService.RunEnded(player, won, mapId, difficultyId, campaign, itemLevel)
	local profile = DataService.Get(player)
	if not profile or not player.Parent then
		return
	end
	if won and campaign then
		namedDrop(player, profile, mapId, difficultyId, itemLevel)
	end
	-- the bad-luck shield counts won runs only (a lost run has no Boss Chest to make up for it)
	if won and difficultyId ~= "Easy" then
		profile.DryRuns = runUpgrade[player] and 0 or (profile.DryRuns or 0) + 1
	end
	runUpgrade[player] = nil
	local ok, goal = pcall(ItemService.NextGoal, player, profile, mapId, difficultyId)
	if not ok then
		warn("Next goal: " .. tostring(goal))
		goal = nil
	end
	player:SetAttribute("NextGoal", goal and HttpService:JSONEncode(goal) or "")
	task.spawn(DataService.Save, player)
end

-------------------------------------------------------------------------------
-- drops in the world (each player sees only their own)
-------------------------------------------------------------------------------
local function dropFor(player, item, position)
	if player:GetAttribute("PassAutoCollect") and (player:GetAttribute("PetTeamSize") or 0) == 0 then
		-- Auto Collect pass without a pet: straight into the backpack. With pets, they fetch it (twice as fast, from
		-- the whole map: Config.PetCarryPass)
		addItem(player, item)
		Remotes.LootPicked:FireClient(player, item.id, item)
		return
	end
	pending[player] = pending[player] or {}
	local dropId = item.id
	pending[player][dropId] = { item = item, position = position }
	Remotes.LootDrop:FireClient(player, dropId, position, item.rarity, Items.DisplayName(item), item.slot)
end

-- called by the game when a goblin dies
function ItemService.OnEnemyKilled(enemy, difficultyId, wave)
	local chance = enemy.stats.DropChance or DROP_CHANCE[enemy.name] or 0
	if chance <= 0 then
		return
	end
	local map = Config.Maps[State.Get("Map") or ""]
	local level = math.max(1, wave * 2 + levelBonus(difficultyId) + (map and map.ItemLevel or 0))
	chance *= DIFF_DROPS[difficultyId] or 1
	if State.Get("Map") == Config.RiftMap() then
		chance *= Config.ComeBack.RiftDrops -- this week's Rift map
	end
	local luck = luckOf(difficultyId) * (Config.WeeklyEvent().Luck or 1)
	for _, player in Players:GetPlayers() do
		if rng:NextNumber() < chance then
			local offset = Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3))
			dropFor(player, ItemService.Roll(level, luck), enemy.position + offset)
		end
	end
end

-- the item level of this run's Boss Chest
function ItemService.ChestLevel(difficultyId)
	local map = Config.Maps[State.Get("Map") or ""]
	return 22 + levelBonus(difficultyId) + (map and map.ItemLevel or 0)
end

-- the Goblin King's chest: a guaranteed Rare or better item for everyone
function ItemService.VictoryChest(difficultyId)
	local map = Config.Maps[State.Get("Map") or ""]
	local level = 22 + levelBonus(difficultyId) + (map and map.ItemLevel or 0)
	local luck = luckOf(difficultyId) * 2
	for _, player in Players:GetPlayers() do
		-- (Easy has no bad-luck shield: its loot is meant to be weak)
		local item = difficultyId == "Easy" and ItemService.Roll(level, luck, 3) or ItemService.ChestItem(player, level, luck)
		local kept = addItem(player, item)
		Remotes.VictoryChest:FireClient(player, item, kept)
		task.spawn(DataService.Save, player)
	end
end

-------------------------------------------------------------------------------
-- a boss's own reward (Config.BossRewards): first win for sure, then a meter that fills with every kill
-------------------------------------------------------------------------------
-- the boss's unique weapon at an item level: its fixed stats, the numbers like any item of its rarity
function ItemService.RollBossItem(bossName, itemLevel)
	local reward = Config.BossRewards[bossName]
	local weapon = Items.WeaponTypes[reward.Item]
	local r = Items.Rarities[reward.Rarity]
	local stats = {}
	for _, stat in reward.Stats do
		local info = Items.Stats[stat]
		stats[stat] = math.floor((info.Base + itemLevel * info.PerLevel) * r.Mult * rng:NextNumber(0.95, 1.1) * 10 + 0.5) / 10
	end
	return {
		id = HttpService:GenerateGUID(false):sub(1, 12),
		slot = "Weapon",
		base = reward.Item,
		rarity = reward.Rarity,
		ilvl = itemLevel,
		stats = stats,
		plus = 0,
		awaken = 0,
		name = weapon.Name,
		boss = bossName,
		new = true,
	}
end

local function publishMeter(player, profile)
	for bossName, reward in Config.BossRewards do
		local meter = profile.BossMeter and profile.BossMeter[bossName] or 0
		player:SetAttribute("BossMeter_" .. bossName, meter)
		player:SetAttribute("BossMeterMax_" .. bossName, reward.Meter)
		player:SetAttribute("BossFirst_" .. bossName, profile.BossFirst and profile.BossFirst[bossName] == true or false)
	end
end
ItemService.PublishBossMeters = function(player)
	local profile = DataService.Get(player)
	if profile then
		publishMeter(player, profile)
	end
end

-- every player gets this when a boss falls: the first win's reward, a step on the meter, maybe a surprise
function ItemService.BossReward(player, bossName, difficultyId)
	local reward = Config.BossRewards[bossName]
	local profile = DataService.Get(player)
	if not reward or not profile then
		return
	end
	profile.BossMeter = profile.BossMeter or {}
	profile.BossFirst = profile.BossFirst or {}
	local map = Config.Maps[State.Get("Map") or ""]
	local level = 22 + levelBonus(difficultyId) + (map and map.ItemLevel or 0)
	local give, why = false, nil
	if not profile.BossFirst[bossName] then
		profile.BossFirst[bossName] = true
		give, why = true, "first"
	else
		local meter = (profile.BossMeter[bossName] or 0) + (reward.Fill[difficultyId] or 1)
		if meter >= reward.Meter then
			meter -= reward.Meter
			give, why = true, "meter"
		elseif rng:NextNumber() < reward.DropChance then
			give, why = true, "luck"
		end
		profile.BossMeter[bossName] = meter
	end
	publishMeter(player, profile)
	if give then
		local item = ItemService.RollBossItem(bossName, level)
		local kept = addItem(player, item)
		-- shown once, with the chest's reveal (a little after the Victory Chest so the two don't overlap)
		task.delay(3.5, function()
			if player.Parent then
				Remotes.VictoryChest:FireClient(player, item, kept)
				-- (a copy that merged into yours: the reveal says so)
				if not item.merged then
					Remotes.Notify:FireClient(player, why == "first" and ("First win: the " .. item.name .. " is yours! Try it on the training knight")
						or why == "meter" and ("Boss meter full: a new " .. item.name .. " at your level")
						or ("Lucky! Another " .. item.name), Items.Rarities[item.rarity].Color)
				end
			end
		end)
		task.spawn(DataService.Save, player)
	end
end

-- the first win of the day: one more chest item, as good as this difficulty's Victory Chest
function ItemService.BonusChest(player, difficultyId)
	if not player.Parent then
		return
	end
	local map = Config.Maps[State.Get("Map") or ""]
	ItemService.GiveReward(player, 3, 22 + levelBonus(difficultyId) + (map and map.ItemLevel or 0))
end

-- a reward item straight into the backpack, shown like the Victory Chest
-- title (optional): the chest's name on the reveal ("RAID CHEST"); the reveal says "BOSS CHEST" without one
function ItemService.GiveReward(player, minRarity, itemLevel, title)
	local item = ItemService.Roll(itemLevel or 20, 2, minRarity)
	local kept = addItem(player, item)
	Remotes.VictoryChest:FireClient(player, item, kept, title)
	task.spawn(DataService.Save, player)
end

-- picks up everything still lying around (end of a wave or game, leaving)
function ItemService.CollectAll(player)
	local list = pending[player]
	if not list then
		return
	end
	local count = 0
	for dropId, drop in list do
		addItem(player, drop.item)
		Remotes.LootPicked:FireClient(player, dropId)
		count += 1
	end
	pending[player] = {}
	if count > 0 then
		Remotes.Notify:FireClient(player, count .. " dropped item" .. (count == 1 and " was" or "s were") .. " put in your backpack",
			Color3.fromRGB(200, 220, 255))
	end
end

-- end of a run: drops nobody picked up are gone
function ItemService.LeaveBehindAll()
	for _, player in Players:GetPlayers() do
		local list = pending[player]
		local count = 0
		for dropId in list or {} do
			Remotes.LootPicked:FireClient(player, dropId)
			count += 1
		end
		pending[player] = {}
		if count > 0 then
			Remotes.Notify:FireClient(player, count .. " item" .. (count == 1 and " was" or "s were") .. " left on the battlefield",
				Color3.fromRGB(255, 160, 120))
		end
	end
end

-- for pets fetching loot (PetMoves): this player's drops near a spot, up to a rarity, and taking one
function ItemService.DropsNear(player, position, radius, maxRarity)
	local found = {}
	for dropId, drop in pending[player] or {} do
		if drop.item.rarity <= maxRarity and (Vector3.new(drop.position.X - position.X, 0, drop.position.Z - position.Z)).Magnitude <= radius then
			table.insert(found, { dropId = dropId, position = drop.position, rarity = drop.item.rarity })
		end
	end
	return found
end

-- carrier: the pet model that fetched it (the drop rides on it to the hero on the screen, PetMoves)
function ItemService.TakeDrop(player, dropId, carrier)
	local list = pending[player]
	local drop = list and list[dropId]
	if not drop then
		return false
	end
	list[dropId] = nil
	addItem(player, drop.item)
	Remotes.LootPicked:FireClient(player, dropId, drop.item, carrier)
	Sound.Play("Coin", drop.position)
	return true
end

function ItemService.CollectAllPlayers()
	for _, player in Players:GetPlayers() do
		ItemService.CollectAll(player)
	end
end

local function onPickup(player, dropId)
	local list = pending[player]
	local drop = list and list[dropId]
	if not drop then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local flat = Vector3.new(root.Position.X, 0, root.Position.Z)
	if (flat - Vector3.new(drop.position.X, 0, drop.position.Z)).Magnitude > PICKUP_RANGE then
		return
	end
	list[dropId] = nil
	addItem(player, drop.item)
	Remotes.LootPicked:FireClient(player, dropId, drop.item)
	Sound.Play("Coin", drop.position)
end

-------------------------------------------------------------------------------
-- backpack actions from the inventory screen
-------------------------------------------------------------------------------
local function equip(player, id)
	local profile = DataService.Get(player)
	local item = profile and findItem(profile, id)
	if not item then
		return false, "Item not found"
	end
	-- the +level belongs to the slot: the new item takes the old one's higher +level, the old one gets the new one's
	local worn = profile.Gear[item.slot] and findItem(profile, profile.Gear[item.slot])
	local moved = nil
	if worn and worn ~= item and (worn.plus or 0) > (item.plus or 0) then
		worn.plus, item.plus = item.plus or 0, worn.plus
		moved = item.plus
	end
	profile.Gear[item.slot] = item.id
	item.new = nil
	ItemService.ApplyBonuses(player)
	sendInventory(player)
	Telemetry.First(player, "FirstGearEquip")
	return true, moved
end

local function upgrade(player, id)
	local profile = DataService.Get(player)
	local item = profile and findItem(profile, id)
	if not item then
		return false, "Item not found"
	end
	local gold, scrap = Items.UpgradeCost(item)
	if not gold then
		return false, "Already +" .. Items.MaxPlus
	end
	if profile.Gold < gold then
		return false, "Not enough gold (need " .. gold .. ")"
	end
	if profile.Scrap < scrap then
		return false, "Not enough scrap (need " .. scrap .. ")"
	end
	-- upgrades never fail and never break anything
	profile.Gold -= gold
	profile.Scrap -= scrap
	item.plus = (item.plus or 0) + 1
	item.new = nil
	QuestService.Add(player, "Upgrade", 1)
	DataService.Publish(player)
	ItemService.ApplyBonuses(player)
	sendInventory(player)
	return true, item.plus
end

local function salvage(player, id)
	local profile = DataService.Get(player)
	local item, index = nil, nil
	if profile then
		item, index = findItem(profile, id)
	end
	if not item then
		return false, "Item not found"
	end
	if profile.Gear[item.slot] == item.id then
		return false, "Take it off first (equip something else)"
	end
	table.remove(profile.Items, index)
	local scrap = Items.SalvageValue(item)
	profile.Scrap += scrap
	DataService.Publish(player)
	sendInventory(player)
	return true, scrap
end

-- the reroll forge (shared/Loot): new numbers for an item, the same item level and rarity. Plain items may also
-- change their extra stats; named Legendaries and boss weapons keep theirs.
local function rerollStats(item)
	local r = Items.Rarities[item.rarity]
	local stats = {}
	local fixed = item.named or item.boss
	local names = {}
	if fixed then
		for stat in item.stats do
			table.insert(names, stat)
		end
	else
		local main = Items.SlotMainStat[item.slot]
		names = { main }
		local others = {}
		for _, stat in Items.StatOrder do
			if stat ~= main then
				table.insert(others, stat)
			end
		end
		local count = 0
		for _ in item.stats do
			count += 1
		end
		while #names < count and #others > 0 do
			table.insert(names, table.remove(others, rng:NextInteger(1, #others)))
		end
	end
	for _, stat in names do
		local info = Items.Stats[stat]
		local spread = fixed and rng:NextNumber(0.95, 1.1) or rng:NextNumber(0.8, 1.2)
		local mult = item.named and Loot.NamedStatMult or 1
		stats[stat] = math.floor((info.Base + item.ilvl * info.PerLevel) * r.Mult * mult * spread * 10 + 0.5) / 10
	end
	return stats
end

-- pay and see Loot.RerollOptions new rolls (they stay until you pick one, even if you leave)
local function rerollGear(player, id)
	local profile = DataService.Get(player)
	local item = profile and findItem(profile, id)
	if not item then
		return false, "Item not found"
	end
	if profile.Forge and profile.Forge.id == id then
		return true, profile.Forge.options -- (already paid for: pick one of these first)
	end
	if profile.Forge and findItem(profile, profile.Forge.id) then
		return false, "Pick a roll for your other item first"
	end
	if item.rarity < Loot.RerollMinRarity then
		return false, "Only Rare and better items can be rerolled"
	end
	local gold, scrap = Loot.RerollCost(item)
	if profile.Gold < gold then
		return false, "Not enough gold (need " .. gold .. ")"
	end
	if profile.Scrap < scrap then
		return false, "Not enough scrap (need " .. scrap .. ")"
	end
	profile.Gold -= gold
	profile.Scrap -= scrap
	item.rerolls = (item.rerolls or 0) + 1
	local options = {}
	for i = 1, Loot.RerollOptions do
		options[i] = rerollStats(item)
	end
	profile.Forge = { id = id, options = options }
	player:SetAttribute("ForgePending", id)
	DataService.Publish(player)
	sendInventory(player)
	return true, options
end

-- index 1..Loot.RerollOptions takes that roll, 0 keeps the numbers the item had
local function pickReroll(player, id, index)
	local profile = DataService.Get(player)
	local forge = profile and profile.Forge
	if not forge or forge.id ~= id or type(index) ~= "number" or index % 1 ~= 0 or index < 0 or index > #forge.options then
		return false, "Nothing to pick"
	end
	local item = findItem(profile, id)
	profile.Forge = nil
	player:SetAttribute("ForgePending", "")
	if not item then
		return false, "Item not found"
	end
	if index > 0 then
		item.stats = forge.options[index]
	end
	if profile.Gear[item.slot] == item.id then
		ItemService.ApplyBonuses(player)
	end
	sendInventory(player)
	return true, index
end
ItemService.Reroll, ItemService.PickReroll = rerollGear, pickReroll

-- gear sets: "save" what is worn now into set i, "use" puts set i back on (items still in the backpack)
local function gearSet(player, action, index)
	local profile = DataService.Get(player)
	if not profile or type(index) ~= "number" or index < 1 or index > Items.GearSets or index % 1 ~= 0 then
		return false, "No such set"
	end
	profile.GearSets = profile.GearSets or {}
	if action == "save" then
		profile.GearSets[index] = table.clone(profile.Gear)
		player:SetAttribute("GearSet" .. index, true)
		return true, "Saved as set " .. index
	elseif action == "use" then
		local set = profile.GearSets[index]
		if not set then
			return false, "Set " .. index .. " is empty: save one first"
		end
		local missing = 0
		for _, slot in Items.Slots do
			local id = set[slot]
			if id == nil then
				profile.Gear[slot] = nil -- the set had nothing in this slot
			elseif findItem(profile, id) then
				profile.Gear[slot] = id
			else
				missing += 1 -- salvaged since: the slot keeps what it has
			end
		end
		ItemService.ApplyBonuses(player)
		sendInventory(player)
		return true, "Set " .. index .. " on" .. (missing > 0 and (" (" .. missing .. " piece" .. (missing == 1 and "" or "s") .. " gone)") or "")
	end
	return false, "Unknown"
end

ItemService.GearSet = gearSet
ItemService.Equip = equip -- (the autotest: the +level moving with the slot)
ItemService.AddForTest = function(player, item) -- (the autotest: an item arriving like any drop)
	return addItem(player, item)
end

-- auto-salvage: the next step of Items.AutoSalvageSteps
local function autoSalvage(player)
	local profile = DataService.Get(player)
	if not profile then
		return false
	end
	local steps = Items.AutoSalvageSteps
	local at = table.find(steps, profile.AutoSalvage or 0) or 1
	profile.AutoSalvage = steps[at % #steps + 1]
	player:SetAttribute("AutoSalvage", profile.AutoSalvage)
	return true, profile.AutoSalvage
end

local function seen(player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	for _, item in profile.Items do
		item.new = nil
	end
end

function ItemService.Start()
	table.insert(DataService.OnLoaded, function(player, profile)
		publishMeter(player, profile)
		publishBook(player, profile)
		player:SetAttribute("ForgePending", profile.Forge and profile.Forge.id or "")
		player:SetAttribute("AutoSalvage", profile.AutoSalvage or 0)
		for i = 1, Items.GearSets do
			player:SetAttribute("GearSet" .. i, profile.GearSets ~= nil and profile.GearSets[i] ~= nil)
		end
	end)
	Remotes.PickupLoot.OnServerEvent:Connect(onPickup)
	Remotes.EquipGear.OnServerInvoke = equip
	Remotes.GearSet.OnServerInvoke = gearSet
	Remotes.AutoSalvage.OnServerInvoke = autoSalvage
	Remotes.UpgradeGear.OnServerInvoke = upgrade
	Remotes.SalvageGear.OnServerInvoke = salvage
	Remotes.RerollGear.OnServerInvoke = rerollGear
	Remotes.PickReroll.OnServerInvoke = pickReroll
	Remotes.SeenGear.OnServerEvent:Connect(seen)
	Remotes.GetInventory.OnServerInvoke = function(player)
		local profile = DataService.Get(player)
		if not profile then
			return nil, nil
		end
		return profile.Items, profile.Gear
	end

	table.insert(DataService.OnLoaded, function(player)
		ItemService.ApplyBonuses(player)
		sendInventory(player)
	end)
	-- leaving mid-run: whatever was dropped for you still goes in the backpack
	table.insert(DataService.BeforeSave, function(player)
		if player:GetAttribute("Leaving") then
			ItemService.CollectAll(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		task.defer(function()
			pending[player] = nil
			runUpgrade[player] = nil
		end)
	end)
end

return ItemService
