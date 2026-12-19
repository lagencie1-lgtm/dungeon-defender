-- Saves each player's progress between games: gems, wins, best wave,
-- what they bought in the shop and their daily reward streak.
-- In Studio saving only works after: Game Settings > Security >
-- "Enable Studio Access to API Services" (the game must be published first).
-- Without it the game still works, it just forgets everything when you stop.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Units = require(ReplicatedStorage.Shared.Units)
local GearLooks = require(ReplicatedStorage.Shared.GearLooks)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Store = require(ReplicatedStorage.Shared.Store)

local DataService = {}

local store = nil
local storeOk = pcall(function()
	store = DataStoreService:GetDataStore("RealmGuardians_v1")
end)

local profiles = {} -- [player] = profile table

-- Session locks (2026-12-10, for trading): a save is held by one server at a time, so an item can't be copied by
-- trading it away here and loading the old save in another server before this one has written. The lock lives in
-- the save (data.Lock = { Server, At }); a server refreshes it with every save (each minute) and lets go when the
-- player leaves. A lock older than LOCK_STALE belongs to a server that crashed and is taken over.
local SERVER_ID = HttpService:GenerateGUID(false)
local LOCK_STALE = 300
local LOAD_TRIES = 8 -- x LOAD_WAIT seconds: the other server usually lets go within a few seconds of the player leaving
local LOAD_WAIT = 4
DataService.ServerId = SERVER_ID

local equippedFields = { Titles = "Title" }
for _, slot in GearLooks.Slots do
	equippedFields[slot.Id] = slot.Field
end

local function defaultProfile()
	return {
		Gems = 0,
		ThemeTokens = 0, -- from map wins only (Store.ThemeTokens): the free path to the themed tower skins
		Wins = 0,
		BestWave = 0,
		GamesPlayed = 0,
		TotalKills = 0,
		Owned = { Swords = { Classic = true }, Titles = { None = true }, Towers = {} },
		Equipped = { Sword = "Classic", Title = "None" },
		DailyLast = 0,
		DailyStreak = 0,
		Gold = 0, -- earned only by playing, never bought
		Scrap = 0, -- from salvaging gear
		PetDust = 0, -- from recycling spare pets; buys a pet of your choice (never sold)
		PetPity = {}, -- [eggId] = hatches of that egg since its last Legendary or better (Config.Eggs PityAt)
		Items = {}, -- the backpack: a list of items (see shared/Items)
		Gear = {}, -- [slot] = id of the equipped item
		Heroes = {}, -- [heroId] = { Level, Xp, Points = { Power, Vitality, Command, Engineering } }
		SelectedHero = "Swordmaster",
		TowerKills = {}, -- [towerType] = kills its towers landed (tower mastery, Config.TowerMastery)
		NamedFound = {}, -- [namedId] = true: the Legends book (shared/Loot), kept even if the item is salvaged
		Hunt = {}, -- ["Map/Difficulty"] = won runs there since its named Legendary last dropped
		DryRuns = 0, -- won runs in a row without an upgrade (the bad-luck shield, shared/Loot)
		-- summonable defenders (shared/Units, UnitService): copies, the build card each one sits on, the shared pity,
		-- free summons (Scrolls: from map wins, never sold; new and old saves start with Units.WelcomeScrolls) and Crests
		Units = {},
		Squad = {},
		-- the defenders this player brings into a run (Config.Loadout): a list of tower ids, nil until they pick
		-- (then it is filled from Config.Loadout.Default)
		Loadout = nil,
		LoadoutTold = nil, -- true once the "a run takes 5 defenders" line was shown (GameService.StartRun)
		UnitPity = { Legend = 0, Mythic = 0 },
		Scrolls = Units.WelcomeScrolls,
		Crests = 0,
		Guild = {}, -- this week's guild quests and opened goal steps (the guild itself lives in Guilds_v1: GuildService)
	}
end

-- what the Storm Obelisk and Ballista cost in gems before they unlocked by play (refunded once, see fixUp)
local TOWER_GEM_PRICES = { StormObelisk = 60, Ballista = 100 }

-- each map's final boss (Config.Maps waves): beating it shows the player has fought through that map
local BOSS_MAPS = { GoblinKing = "CursedForest", MoltenGolem = "MagmaFortress", ShadowQueen = "CrystalCaves",
	StormRoc = "StormspireCliffs", BoneKing = "SunkenCrypt" }

-- fill in anything an older save is missing
local function fixUp(data)
	local fresh = defaultProfile()
	for k, v in fresh do
		if data[k] == nil then
			data[k] = v
		end
	end
	if type(data.Gear) ~= "table" then
		data.Gear = {}
	end
	if type(data.Heroes) ~= "table" then
		data.Heroes = {}
	end
	if type(data.TowerKills) ~= "table" then
		data.TowerKills = {}
	end
	if type(data.Owned) ~= "table" then
		data.Owned = fresh.Owned
	end
	for k, v in fresh.Owned do
		if type(data.Owned[k]) ~= "table" then
			data.Owned[k] = v
		end
	end
	if type(data.Equipped) ~= "table" then
		data.Equipped = fresh.Equipped
	end
	-- 2026-11-30: towers unlock by play now, not with gems. Whoever bought one keeps it and gets its gems back, once.
	if not data.TowerGemsRefunded then
		data.TowerGemsRefunded = true
		local back = 0
		for towerType, price in TOWER_GEM_PRICES do
			if data.Owned.Towers[towerType] == true then
				back += price
			end
		end
		if back > 0 then
			data.Gems = (tonumber(data.Gems) or 0) + back
			data.TowerGemsBack = back -- told once on join (load), then cleared
		end
	end
	for _, slot in GearLooks.Slots do
		if type(data.Owned[slot.Id]) ~= "table" then
			data.Owned[slot.Id] = {}
		end
	end
	-- 2026-12-01: wins on Magma Fortress were not counted, so the Storm Obelisk stayed locked (Lemp won it twice).
	-- A player who already beat a map's final boss gets that map counted as won, which unlocks its tower. It is
	-- marked as an Easy win: Easy is always open, so this opens nothing else (Hard still needs a Normal win).
	if type(data.Cleared) ~= "table" then
		data.Cleared = {}
	end
	if type(data.BossFirst) == "table" then
		for bossName, mapId in BOSS_MAPS do
			if data.BossFirst[bossName] == true then
				if type(data.Cleared[mapId]) ~= "table" then
					data.Cleared[mapId] = {}
				end
				if next(data.Cleared[mapId]) == nil then
					data.Cleared[mapId].Easy = true
					data.MapWinsRepaired = data.MapWinsRepaired or {}
					table.insert(data.MapWinsRepaired, mapId)
				end
			end
		end
	end

	-- 2026-12-15 the 8 gear sets stopped being free (Lemp: "nothing free", GearLooks.SetPrices). Saves from before
	-- got every set piece, set outfit and matching defender/pet look for free on load: take those back once. Nothing
	-- was paid for them (the game was private, testers only), and a Robux or gem buy after this keeps its own flag.
	if data.GearSetsSold ~= true then
		data.Owned.Skins = type(data.Owned.Skins) == "table" and data.Owned.Skins or {}
		for _, set in GearLooks.Sets do
			for _, slot in GearLooks.Slots do
				data.Owned[slot.Id][set.Id] = nil
			end
			for _, skinId in Store.SetSkins[set.Id] do
				data.Owned.Skins[skinId] = nil
			end
		end
		if type(data.Equipped.Skins) == "table" then
			for target, skinId in data.Equipped.Skins do
				if data.Owned.Skins[skinId] ~= true then
					data.Equipped.Skins[target] = nil
				end
			end
		end
		data.GearSetsSold = true
	end

	-- the wardrobe keeps the look of everything already in the backpack (saves from before the wardrobe)
	if type(data.Items) == "table" then
		for _, item in data.Items do
			local kind, id = GearLooks.FoundId(item)
			if kind then
				data.Owned[kind][id] = true
			end
		end
	end
	for _, slot in GearLooks.Slots do
		local owned = data.Owned[slot.Id]
		owned[slot.Default] = true
		for _, look in GearLooks.Items[slot.Id] do
			if look.Free then
				owned[look.Id] = true
			end
		end
		if not GearLooks.Find(slot.Id, data.Equipped[slot.Field])
			or owned[data.Equipped[slot.Field]] ~= true then
			data.Equipped[slot.Field] = slot.Default
		end
	end
	return data
end

-- A player who owns all five pieces of a set (bought one by one, with gems or Robux) also gets what the full set
-- gives: its outfit button and matching defender and pet looks (Store.SetSkins). Returns true when something is new.
function DataService.CompleteSets(p)
	local added = false
	p.Owned.Skins = p.Owned.Skins or {}
	for _, set in GearLooks.Sets do
		local whole = true
		for _, slot in GearLooks.Slots do
			if p.Owned[slot.Id][set.Id] ~= true then
				whole = false
				break
			end
		end
		if whole then
			for _, skinId in Store.SetSkins[set.Id] do
				if not p.Owned.Skins[skinId] then
					p.Owned.Skins[skinId] = true
					added = true
				end
			end
		end
	end
	return added
end

-- a set piece or a full set bought with Robux (StoreService receipts): owned and worn straight away.
-- `setId` alone = the full set (all five pieces and its looks), `kind` + `setId` = one piece.
function DataService.GrantSetLook(player, kind, setId)
	local p = profiles[player]
	if not p then
		return false
	end
	for _, slot in GearLooks.Slots do
		if (kind == nil or kind == slot.Id) and GearLooks.Find(slot.Id, setId) then
			p.Owned[slot.Id][setId] = true
			p.Equipped[slot.Field] = setId
		end
	end
	if kind == nil then
		p.Owned.Skins = p.Owned.Skins or {}
		for _, skinId in Store.SetSkins[setId] or {} do
			p.Owned.Skins[skinId] = true
		end
	end
	DataService.CompleteSets(p)
	return true
end

-- copy the profile onto the player so their screen can show it
local function publish(player)
	local p = profiles[player]
	if not p then
		return
	end
	player:SetAttribute("Gems", p.Gems)
	player:SetAttribute("ThemeTokens", p.ThemeTokens or 0)
	player:SetAttribute("Wins", p.Wins)
	player:SetAttribute("BestWave", p.BestWave)
	player:SetAttribute("Owned", HttpService:JSONEncode(p.Owned))
	for _, slot in GearLooks.Slots do
		player:SetAttribute("Equipped" .. slot.Field, p.Equipped[slot.Field])
	end
	player:SetAttribute("EquippedTitle", p.Equipped.Title)
	player:SetAttribute("DailyStreak", p.DailyStreak)
	player:SetAttribute("DailyNextAt", p.DailyLast + Config.DailyCooldownHours * 3600)
	player:SetAttribute("Gold", p.Gold)
	player:SetAttribute("Scrap", p.Scrap)
	player:SetAttribute("BestEndless", p.BestEndless or 0)
	player:SetAttribute("MythicBest", p.MythicBest or 0)
	player:SetAttribute("FirstWinReady", p.FirstWinDay ~= Config.Today())
	player:SetAttribute("Cleared", HttpService:JSONEncode(p.Cleared or {}))
	-- the build bar's cards (Config.LoadoutOf): the saved picks that are unlocked, filled up from the default order
	player:SetAttribute("Loadout", table.concat(Config.LoadoutFor(p.Loadout, p.Cleared, p.Owned.Towers), ","))
	player:SetAttribute("LoadoutPicked", type(p.Loadout) == "table")
	for _, towerType in Config.TowerOrder do
		player:SetAttribute("TowerKills" .. towerType, p.TowerKills[towerType] or 0)
	end
	player:SetAttribute("TutorialDone", p.TutorialDone == true or (p.GamesPlayed or 0) > 0)

	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Gems.Value = p.Gems
		stats.Wins.Value = p.Wins
		stats["Best Wave"].Value = p.BestWave
	end
end

local function makeLeaderstats(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats" -- this exact name shows the numbers in the player list
	for _, name in { "Gems", "Wins", "Best Wave" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = stats
	end
	stats.Parent = player
end

-- reads the save and takes its lock. Returns "ok" + data, "locked" (another server still holds it) or "error".
local function loadLocked(key)
	local status, data = "error", nil
	local ok = pcall(function()
		store:UpdateAsync(key, function(old)
			local lock = type(old) == "table" and old.Lock or nil
			if type(lock) == "table" and lock.Server ~= SERVER_ID and os.time() - (tonumber(lock.At) or 0) < LOCK_STALE then
				status, data = "locked", nil
				return nil -- (nil = leave the save as it is)
			end
			local fresh = type(old) == "table" and old or defaultProfile()
			fresh.Lock = { Server = SERVER_ID, At = os.time() }
			status, data = "ok", fresh
			return fresh
		end)
	end)
	if not ok then
		return "error", nil
	end
	return status, data
end

local function load(player)
	local data = nil
	if storeOk and store then
		local key = "player_" .. player.UserId
		local status
		for try = 1, LOAD_TRIES do
			status, data = loadLocked(key)
			if status ~= "locked" or not player.Parent then
				break
			end
			if try == 1 then
				player:SetAttribute("SaveWaiting", true) -- (the loading screen can say "loading your save...")
			end
			task.wait(LOAD_WAIT)
		end
		player:SetAttribute("SaveWaiting", nil)
		if not player.Parent then
			return
		end
		if status == "locked" then
			-- still open in another server (the same account playing twice): never load a copy of it
			player:Kick("Your save is still open in another server. Wait a minute, then join again.")
			return
		elseif status == "error" then
			player:SetAttribute("SavesOff", true)
			data = nil
		end
	else
		player:SetAttribute("SavesOff", true)
	end
	profiles[player] = fixUp(type(data) == "table" and data or defaultProfile())
	-- things that must happen before anything reads the profile (TradeService: finish a trade a crash cut short)
	for _, callback in DataService.BeforeReady do
		local ok, err = pcall(callback, player, profiles[player])
		if not ok then
			warn("[DataService] BeforeReady failed:", err)
		end
	end
	makeLeaderstats(player)
	publish(player)
	for _, callback in DataService.OnLoaded do
		task.spawn(callback, player, profiles[player])
	end
	local repaired = profiles[player].MapWinsRepaired
	if repaired then
		profiles[player].MapWinsRepaired = nil
		local names = {}
		for _, towerType in Config.TowerOrder do
			local tower = Config.Towers[towerType]
			if tower.UnlockMap and table.find(repaired, tower.UnlockMap) and not profiles[player].Owned.Towers[towerType] then
				table.insert(names, tower.DisplayName)
			end
		end
		if #names > 0 then
			task.delay(8, function()
				if player.Parent then
					Remotes.Notify:FireClient(player, table.concat(names, " and ") .. " unlocked! You already beat that map's boss",
						Color3.fromRGB(255, 215, 120))
				end
			end)
		end
	end
	local back = profiles[player].TowerGemsBack
	if back then
		profiles[player].TowerGemsBack = nil
		task.delay(6, function()
			Remotes.Notify:FireClient(player, "Defenders now unlock by winning maps. Your " .. back .. " gems are back!", Color3.fromRGB(120, 220, 255))
		end)
	end
	if player:GetAttribute("SavesOff") then
		task.delay(4, function()
			Remotes.Notify:FireClient(player, "Saving is off in Studio (turn on API access to save gems)", Color3.fromRGB(200, 200, 200))
		end)
	end
end

-- saves still on their way to the store, per player: a reset waits for them, so an old save can't land
-- after the delete and bring the progress (tutorial done, heroes, everything) back
local saving = setmetatable({}, { __mode = "k" })

-- writes the profile if this server still holds its lock. release = let go of the lock (the player left).
-- Returns true when it was written. When another server took the save over, this server's copy is dropped and
-- the player is sent out (this copy is old: writing it would undo what happened in the other server).
local function write(player, p, release)
	local lost = false
	saving[player] = (saving[player] or 0) + 1
	local ok = pcall(function()
		store:UpdateAsync("player_" .. player.UserId, function(old)
			local lock = type(old) == "table" and old.Lock or nil
			if type(lock) == "table" and lock.Server ~= SERVER_ID then
				lost = true
				return nil
			end
			p.Lock = (not release) and { Server = SERVER_ID, At = os.time() } or nil
			return p
		end)
	end)
	saving[player] -= 1
	if lost then
		warn(("[DataService] %s's save is held by another server: not written"):format(player.Name))
		if profiles[player] == p then
			profiles[player] = nil
		end
		if player.Parent then
			player:Kick("Your save was opened in another server. Join again to keep playing.")
		end
		return false
	end
	return ok
end

local function save(player, release)
	local p = profiles[player]
	if not p or player:GetAttribute("SaveLocked") then
		return false -- (locked: the save was just reset, nothing may write the old progress back)
	end
	for _, callback in DataService.BeforeSave do
		pcall(callback, player, p)
	end
	if player:GetAttribute("SavesOff") or not store then
		return false
	end
	return write(player, p, release)
end

DataService.OnLoaded = {} -- functions called with (player, profile) once a profile is loaded
DataService.BeforeReady = {} -- called with (player, profile) right after loading, before anything else sees it
DataService.BeforeSave = {} -- functions called with (player, profile) just before saving
-- when the player was last here (for what their pet dug up while they were away, PetService)
table.insert(DataService.BeforeSave, function(_player, profile)
	profile.LastSeen = os.time()
end)

-- (for the autotest: what an old save looks like after loading)
DataService.FixUp = fixUp

function DataService.Publish(player)
	publish(player)
end

function DataService.Save(player)
	save(player)
end

-- saves right now and says if it worked (used before confirming a Robux purchase)
function DataService.SaveNow(player)
	local p = profiles[player]
	if not p or player:GetAttribute("SavesOff") or player:GetAttribute("SaveLocked") or not store then
		return false
	end
	return write(player, p, false)
end

-- true when this player's progress really is saved (not Studio without API access, not mid-reset): trading needs it
function DataService.CanSave(player)
	return profiles[player] ~= nil and store ~= nil and not player:GetAttribute("SavesOff")
		and not player:GetAttribute("SaveLocked")
end

function DataService.AddGold(player, amount)
	local p = profiles[player]
	if not p or amount <= 0 then
		return
	end
	p.Gold += math.floor(amount)
	publish(player)
end

function DataService.Get(player)
	return profiles[player]
end

function DataService.AddGems(player, amount)
	local p = profiles[player]
	if not p or amount <= 0 then
		return
	end
	p.Gems += amount
	publish(player)
end

-- theme tokens: earned only by winning a map (GameService), spent on themed tower skins (StoreService)
function DataService.AddThemeTokens(player, amount)
	local p = profiles[player]
	if not p or amount <= 0 then
		return
	end
	p.ThemeTokens = (tonumber(p.ThemeTokens) or 0) + amount
	publish(player)
end

-- the wardrobe: keeps the look of a gear item the player picked up (GearLooks Found looks). Returns true when it is new.
function DataService.NoteFoundLook(player, item)
	local p = profiles[player]
	local kind, id = GearLooks.FoundId(item)
	if not p or not kind or p.Owned[kind][id] then
		return false
	end
	p.Owned[kind][id] = true
	return true
end

function DataService.Owns(player, kind, id)
	local p = profiles[player]
	return p ~= nil and p.Owned[kind] ~= nil and p.Owned[kind][id] == true
end

-- called by the game when it ends
function DataService.RecordGame(player, waveReached, won, kills)
	local p = profiles[player]
	if not p then
		return
	end
	p.GamesPlayed += 1
	p.TotalKills += kills
	p.BestWave = math.max(p.BestWave, waveReached)
	if won then
		p.Wins += 1
	end
	publish(player)
	task.spawn(save, player)
end

-- a kill landed by one of this player's towers (tower mastery): counts it and shows it on the player's
-- "TowerKills<type>" attribute; returns the old and the new count. Saved with the next save (a run's end saves).
function DataService.AddTowerKills(player, towerType, amount)
	local p = profiles[player]
	if not p or not Config.Towers[towerType] then
		return nil
	end
	local before = p.TowerKills[towerType] or 0
	local after = before + (amount or 1)
	p.TowerKills[towerType] = after
	player:SetAttribute("TowerKills" .. towerType, after)
	return before, after
end

local function findItem(kind, id)
	if GearLooks.Items[kind] then
		local item = GearLooks.Find(kind, id)
		return item, item and item.Price
	elseif kind == "Titles" then
		local item = Config.FindById(Config.Titles, id)
		return item, item and item.Price
	end
	-- (towers are not sold: they unlock by winning a map, Config.TowerUnlocked)
	return nil, nil
end

local function buy(player, kind, id)
	if type(kind) ~= "string" or type(id) ~= "string" then
		return false, "Unknown item"
	end
	local p = profiles[player]
	local item, price = findItem(kind, id)
	if item and item.Found then
		return false, "This look comes from gear drops"
	end
	if not p or not item or not price then
		return false, "Unknown item"
	end
	if p.Owned[kind][id] then
		return false, "You already own this"
	end
	if item.RebirthOnly then
		return false, "This one is a Rebirth reward"
	end
	if item.SeasonOnly then
		return false, item.Source and ("Earned only: " .. item.Source) or "This one is a Season reward"
	end
	if item.ComingSoon then
		return false, "Coming soon on its own. It comes with the full set now"
	end
	if p.Gems < price then
		return false, "Not enough gems (need " .. price .. ")"
	end
	p.Gems -= price
	p.Owned[kind][id] = true
	local field = equippedFields[kind]
	if field then
		p.Equipped[field] = id
	end
	if item.SetPiece and DataService.CompleteSets(p) then
		player:SetAttribute("OwnedSkins", HttpService:JSONEncode(p.Owned.Skins)) -- (StoreService shows skins)
	end
	publish(player)
	task.spawn(save, player)
	return true
end

local function equip(player, kind, id)
	if type(kind) ~= "string" or type(id) ~= "string" then
		return false, "Unknown item"
	end
	local p = profiles[player]
	local field = equippedFields[kind]
	local item = findItem(kind, id)
	if not p or not item or not p.Owned[kind] or p.Owned[kind][id] ~= true then
		return false, "You don't own this yet"
	end
	if not field then
		return false, "Can't equip that"
	end
	p.Equipped[field] = id
	publish(player)
	return true
end

-- "Start over" for the game's owner only (Lemp 2026-11-19: reset my own save from the phone). Typed in the
-- Codes box: RESETMYSAVE, then once more within a minute to confirm. Deletes the whole save (and the Endless
-- leaderboard entry) and sends the owner out, so the next join starts like a brand-new player. For every other
-- player the code simply doesn't exist. Robux game passes come back by themselves; bought gems do not.
local resetAsked = setmetatable({}, { __mode = "k" }) -- [player] = when they typed it the first time

-- deletes the whole save (and the Endless leaderboard entry) and sends the player out a moment later
local function wipeSave(player)
	if player:GetAttribute("SavesOff") or not (storeOk and store) then
		-- Studio without API access: nothing is ever saved, so every join already starts as a new player
		return false, "Saving is off here (Studio), so every join already starts fresh"
	end
	player:SetAttribute("SaveLocked", true)
	local waited = 0
	while (saving[player] or 0) > 0 and waited < 15 do
		waited += task.wait(0.2)
	end
	local ok = true
	do
		ok = pcall(function()
			store:RemoveAsync("player_" .. player.UserId)
		end)
		pcall(function()
			DataStoreService:GetOrderedDataStore("EndlessBestWave_v1"):RemoveAsync(tostring(player.UserId))
		end)
	end
	if not ok then
		player:SetAttribute("SaveLocked", nil)
		return false, "Couldn't reach the save right now. Try again in a moment"
	end
	print(("[DEV] %s reset their save"):format(player.Name))
	task.delay(2, function()
		if player.Parent then
			player:Kick("Your save was reset. Join again to start fresh.")
		end
	end)
	return true, "Save reset. Join again to start fresh"
end

local function ownerReset(player)
	local isOwner = game.CreatorType == Enum.CreatorType.User and game.CreatorId == player.UserId
	if not isOwner and not game:GetService("RunService"):IsStudio() then
		return false, "That code doesn't exist (yet)"
	end
	local asked = resetAsked[player]
	if not asked or os.clock() - asked > 60 then
		resetAsked[player] = os.clock()
		return false, "This DELETES all your progress. Type the code again within 1 minute to confirm"
	end
	resetAsked[player] = nil
	return wipeSave(player)
end

-- The same reset from the developer panel (Lemp 2026-11-26: "add the reset to the dev panel"). DevService
-- checks the developer first. Two presses: the first (confirm = false) only arms it, the second must come
-- between 0.6 s (so a double tap can't do it by accident) and 10 s later.
DataService.ResetConfirmSeconds = 10
local panelResetAsked = setmetatable({}, { __mode = "k" })
function DataService.ResetSave(player, confirm)
	if not confirm then
		panelResetAsked[player] = os.clock()
		return true
	end
	local asked = panelResetAsked[player]
	panelResetAsked[player] = nil
	if not asked or os.clock() - asked > DataService.ResetConfirmSeconds then
		return false, "Took too long. Press Reset again"
	end
	if os.clock() - asked < 0.6 then
		return false, "Too fast. Press Reset again, then once more"
	end
	return wipeSave(player)
end

local function redeemCode(player, text)
	local p = profiles[player]
	if not p or type(text) ~= "string" then
		return false, "Still loading"
	end
	local code = string.upper((text:gsub("%s", "")))
	if code == "RESETMYSAVE" then
		return ownerReset(player)
	end
	local info = Config.Codes[code]
	if not info then
		return false, "That code doesn't exist (yet)"
	end
	p.UsedCodes = p.UsedCodes or {}
	if p.UsedCodes[code] then
		return false, "You already used this code"
	end
	p.UsedCodes[code] = true
	p.Gems += info.Gems or 0
	p.Gold += info.Gold or 0
	publish(player)
	task.spawn(save, player)
	return true, info.Text
end

local function claimDaily(player)
	local p = profiles[player]
	if not p then
		return false, "Still loading"
	end
	local now = os.time()
	if now < p.DailyLast + Config.DailyCooldownHours * 3600 then
		return false, "Come back later for your next reward"
	end
	if now > p.DailyLast + Config.DailyStreakHours * 3600 then
		p.DailyStreak = 0 -- missed a day, streak starts over
	end
	p.DailyStreak += 1
	local day = Config.CalendarDay(p.DailyStreak)
	local gift = Config.DailyCalendar[day]
	local reward = gift.Gems or 0
	if player:GetAttribute("PassVIP") then
		reward = math.floor(reward * 1.5) -- VIP bonus
	end
	p.Gems += reward
	local gold = gift.Gold or 0
	p.Gold += gold
	-- the Day 30 cape, the first time only (after that day 30 is gems and gold)
	local skin
	if gift.Skin then
		p.Owned.Skins = p.Owned.Skins or {}
		if not p.Owned.Skins[gift.Skin] then
			p.Owned.Skins[gift.Skin] = true
			skin = gift.Skin
			player:SetAttribute("OwnedSkins", HttpService:JSONEncode(p.Owned.Skins)) -- (as StoreService shows it)
		end
	end
	p.DailyLast = now
	publish(player)
	task.spawn(save, player)
	return true, reward, gold, skin
end

function DataService.Start()
	Remotes.BuyItem.OnServerInvoke = buy
	Remotes.EquipItem.OnServerInvoke = equip
	Remotes.ClaimDaily.OnServerInvoke = claimDaily
	Remotes.RedeemCode.OnServerInvoke = redeemCode
	Remotes.FinishTutorial.OnServerEvent:Connect(function(player)
		local p = profiles[player]
		if p then
			p.TutorialDone = true
			player:SetAttribute("TutorialDone", true)
		end
	end)

	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		player:SetAttribute("Leaving", true)
		save(player, true) -- (and let go of the lock, so the next server can load at once)
		profiles[player] = nil
	end)
	game:BindToClose(function()
		local left = 0
		for _, player in Players:GetPlayers() do
			left += 1
			task.spawn(function()
				save(player, true)
				left -= 1
			end)
		end
		local waited = 0
		while left > 0 and waited < 25 do
			waited += task.wait(0.2)
		end
	end)
	-- save everyone every minute, just in case
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in Players:GetPlayers() do
				save(player)
			end
		end
	end)
end

return DataService
