-- Summonable defenders (shared/Units): summons from banners with the exact odds on screen and a shared pity, stars
-- from duplicates, Crests for spares and for every summon, a Crest and a fixed gem price for every unit, free Scrolls
-- from map wins, and the Squad (which unit each build card places).
--
-- The save (a list of copies, so the trading thread can move single copies; 2026-12-10):
--   profile.Units = { { id = "<12 chars>", kind = "<unit id>", stars = 1..5, tier = 0 } }
--   profile.Squad = { [towerType] = copy id }
--   profile.UnitPity = { Legend = summons since the last Legendary or better, Mythic = since the last Mythic }
--   profile.Scrolls (free summons, never sold), profile.Crests
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Units = require(ReplicatedStorage.Shared.Units)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local State = require(script.Parent.State)

local UnitService = {}

local rng = Random.new()

-- players whose country restricts paid random items (Roblox PolicyService) summon with Scrolls only and buy units at
-- their fixed price. Unknown (the check failed or has not answered yet) = restricted.
function UnitService.PaidRandomRestricted(player)
	return player:GetAttribute("PaidRandomRestricted") ~= false
end

local function checkPolicy(player)
	local ok, info = pcall(function()
		return game:GetService("PolicyService"):GetPolicyInfoForPlayerAsync(player)
	end)
	player:SetAttribute("PaidRandomRestricted", not (ok and type(info) == "table" and info.ArePaidRandomItemsRestricted == false))
end

local function fix(profile)
	if type(profile.Units) ~= "table" then
		profile.Units = {}
	end
	if type(profile.Squad) ~= "table" then
		profile.Squad = {}
	end
	if type(profile.UnitPity) ~= "table" then
		profile.UnitPity = { Legend = 0, Mythic = 0 }
	end
	profile.UnitPity.Legend = tonumber(profile.UnitPity.Legend) or 0
	profile.UnitPity.Mythic = tonumber(profile.UnitPity.Mythic) or 0
	profile.Scrolls = tonumber(profile.Scrolls) or 0
	profile.Crests = tonumber(profile.Crests) or 0
	-- a squad entry whose copy left the save (traded away) or names another defender is dropped
	for towerType, id in profile.Squad do
		local found = false
		for _, copy in profile.Units do
			if copy.id == id then
				local unit = Units.ById[copy.kind]
				found = unit ~= nil and unit.Base == towerType
				break
			end
		end
		if not found then
			profile.Squad[towerType] = nil
		end
	end
end

local function copyById(profile, id)
	for _, copy in profile.Units do
		if copy.id == id then
			return copy
		end
	end
	return nil
end

-- the best copy of a kind (most stars)
local function bestCopy(profile, kind)
	local best
	for _, copy in profile.Units do
		if copy.kind == kind and (not best or (copy.stars or 1) > (best.stars or 1)) then
			best = copy
		end
	end
	return best
end

-- what the screens need: Scrolls, Crests, the two pity counts, and the squad's unit and stars per defender
-- (Squad_<towerType> = unit id, SquadStars_<towerType> = stars), so the build bar can show it without asking
local function publish(player, profile)
	player:SetAttribute("Scrolls", profile.Scrolls)
	player:SetAttribute("Crests", profile.Crests)
	player:SetAttribute("UnitPityLegend", profile.UnitPity.Legend)
	player:SetAttribute("UnitPityMythic", profile.UnitPity.Mythic)
	for _, towerType in Config.TowerOrder do
		local copy = profile.Squad[towerType] and copyById(profile, profile.Squad[towerType])
		player:SetAttribute("Squad_" .. towerType, copy and copy.kind or nil)
		player:SetAttribute("SquadStars_" .. towerType, copy and (copy.stars or 1) or nil)
	end
end

-- the unit (and stars) this player's build card places for a defender, or nil for the plain one
function UnitService.SquadUnit(player, towerType)
	local profile = typeof(player) == "Instance" and DataService.Get(player)
	if not profile or type(profile.Squad) ~= "table" or type(profile.Units) ~= "table" then
		return nil
	end
	local id = profile.Squad[towerType]
	local copy = id and copyById(profile, id)
	local unit = copy and Units.ById[copy.kind]
	if not unit or unit.Base ~= towerType then
		return nil
	end
	return unit.Id, math.clamp(copy.stars or 1, 1, Units.MaxStars)
end

-- gives one copy of a unit: a new copy, or a star on the best one, or Crests when it is full.
-- Returns what happened: { kind, stars, crests, new }
local function give(player, profile, kind)
	local unit = Units.ById[kind]
	local copy = bestCopy(profile, kind)
	local result = { kind = kind, rarity = unit.Rarity }
	if not copy then
		copy = { id = HttpService:GenerateGUID(false):sub(1, 12), kind = kind, stars = 1, tier = 0 }
		table.insert(profile.Units, copy)
		result.new = true
		-- the first unit of a defender goes straight onto its build card if that card has none yet
		if not profile.Squad[unit.Base] then
			profile.Squad[unit.Base] = copy.id
		end
	elseif (copy.stars or 1) < Units.MaxStars then
		copy.stars = (copy.stars or 1) + 1
	else
		result.crests = Units.SpareCrests[unit.Rarity] or 0
		profile.Crests += result.crests
	end
	result.stars = copy.stars
	result.id = copy.id
	return result
end
UnitService.Give = function(player, kind)
	local profile = DataService.Get(player)
	if not profile or not Units.ById[kind] then
		return nil
	end
	fix(profile)
	local result = give(player, profile, kind)
	publish(player, profile)
	return result
end

-- one summon on a banner (already paid). The roll uses Units.Odds: the very list the screen shows.
local function roll(player, profile, bannerId)
	local pity = Units.PityFor(profile.UnitPity.Legend, profile.UnitPity.Mythic)
	local odds = Units.Odds(bannerId, pity)
	local r = rng:NextNumber() * 100
	local kind, chance
	for _, entry in odds do
		if entry[2] > 0 then
			kind, chance = entry[1], entry[2]
			r -= entry[2]
			if r <= 0 then
				break
			end
		end
	end
	local unit = Units.ById[kind]
	profile.UnitPity.Legend = unit.Rarity >= Units.LegendRarity and 0 or profile.UnitPity.Legend + 1
	profile.UnitPity.Mythic = unit.Rarity >= Units.MythicRarity and 0 or profile.UnitPity.Mythic + 1
	profile.Crests += Units.CrestsPerSummon
	local result = give(player, profile, kind)
	result.chance = chance
	result.pity = pity
	if unit.Rarity >= Units.LegendRarity then
		local rarity = Items.Rarities[unit.Rarity]
		Remotes.Notify:FireAllClients(string.format("%s summoned a %s %s! (%s)", player.DisplayName, rarity.Name, unit.Name,
			pity and "sure pick" or Units.Percent(chance) .. " chance"), rarity.Color)
	end
	return result
end

-- count = 1 or 10; pay = "Scrolls" or "Gems". Returns ok, results (rarest first) or ok = false, why
function UnitService.Summon(player, bannerId, count, pay)
	local profile = DataService.Get(player)
	if not profile then
		return false, "Still loading"
	end
	fix(profile)
	if not Units.Banner(bannerId) then
		return false, "Unknown banner"
	end
	count = count == 10 and 10 or 1
	if pay == "Gems" then
		if UnitService.PaidRandomRestricted(player) then
			return false, "Gem summons aren't available in your country. Use Scrolls, or get the one you want for a fixed price"
		end
		local price = count == 10 and Units.TenGems or Units.SummonGems
		if (profile.Gems or 0) < price then
			return false, "Not enough gems (need " .. price .. ")"
		end
		profile.Gems -= price
	else
		if profile.Scrolls < count then
			return false, "Not enough Scrolls (need " .. count .. "). Win a map to earn more"
		end
		profile.Scrolls -= count
	end
	local results = {}
	for _ = 1, count do
		table.insert(results, roll(player, profile, bannerId))
	end
	table.sort(results, function(a, b)
		return a.rarity > b.rarity
	end)
	publish(player, profile)
	DataService.Publish(player)
	return true, results
end

-- a unit of your choice at its fixed price: pay = "Crests" or "Gems" (a known price, not a random item: open to all)
function UnitService.Buy(player, kind, pay)
	local profile = DataService.Get(player)
	local unit = Units.ById[kind]
	if not profile or not unit then
		return false, "Unknown defender"
	end
	fix(profile)
	if pay == "Gems" then
		local price = Units.GemPrice[unit.Rarity]
		if (profile.Gems or 0) < price then
			return false, "Not enough gems (need " .. price .. ")"
		end
		profile.Gems -= price
	else
		local price = Units.CrestPrice[unit.Rarity]
		if profile.Crests < price then
			return false, "Not enough Crests (need " .. price .. ")"
		end
		profile.Crests -= price
	end
	local result = give(player, profile, kind)
	publish(player, profile)
	DataService.Publish(player)
	return true, result
end

-- put a copy on its defender's build card; id = nil with towerType clears the card (plain defender)
function UnitService.SetSquad(player, towerType, id)
	local profile = DataService.Get(player)
	if not profile or not Config.Towers[towerType] then
		return false, "Unknown defender"
	end
	fix(profile)
	if id == nil then
		profile.Squad[towerType] = nil
	else
		local copy = copyById(profile, id)
		local unit = copy and Units.ById[copy.kind]
		if not unit or unit.Base ~= towerType then
			return false, "That unit doesn't build on this card"
		end
		profile.Squad[towerType] = id
	end
	publish(player, profile)
	return true
end

-- the loadout (Config.Loadout): put a defender on the build bar (on = true) or take it off. It changes in the
-- Outpost and until the first wave of a run starts; a defender this player has standing can't be taken off.
function UnitService.SetLoadout(player, towerType, on)
	local profile = DataService.Get(player)
	local info = Config.Towers[towerType]
	if not profile or not info then
		return false, "Unknown defender"
	end
	local state = State.Get("State")
	if state ~= "Lobby" and not (state == "Break" and (State.Get("Wave") or 0) == 0) then
		return false, "The run has started. Change your loadout before the first wave"
	end
	local owned = profile.Owned and profile.Owned.Towers
	local list = Config.LoadoutFor(profile.Loadout, profile.Cleared, owned)
	local at = table.find(list, towerType)
	if on then
		if at then
			return true
		end
		if not Config.TowerUnlocked(towerType, profile.Cleared, owned) then
			return false, Config.TowerUnlockText(towerType) .. " to unlock the " .. info.DisplayName
		end
		if #list >= Config.Loadout.Size then
			return false, "Loadout full (" .. #list .. "/" .. Config.Loadout.Size .. "). Take one out first"
		end
		table.insert(list, towerType)
	else
		if not at then
			return true
		end
		local towers = workspace:FindFirstChild("Towers")
		for _, model in towers and towers:GetChildren() or {} do
			if model:GetAttribute("Owner") == player.UserId and model:GetAttribute("TowerType") == towerType then
				return false, "Sell your " .. info.DisplayName .. " first"
			end
		end
		table.remove(list, at)
	end
	if #list == 0 then
		return false, "Keep at least one defender"
	end
	profile.Loadout = list
	DataService.Publish(player)
	return true
end

-- copies the save's unit state onto the player again (the autotest, after it restores a save)
function UnitService.Publish(player)
	local profile = DataService.Get(player)
	if profile then
		fix(profile)
		publish(player, profile)
	end
end

function UnitService.GetState(player)
	local profile = DataService.Get(player)
	if not profile then
		return nil
	end
	fix(profile)
	return {
		Units = profile.Units,
		Squad = profile.Squad,
		Pity = profile.UnitPity,
		Scrolls = profile.Scrolls,
		Crests = profile.Crests,
		Restricted = UnitService.PaidRandomRestricted(player),
	}
end

-- map wins pay Scrolls (GameService)
function UnitService.AddScrolls(player, amount)
	local profile = DataService.Get(player)
	if not profile or amount <= 0 then
		return
	end
	fix(profile)
	profile.Scrolls += amount
	publish(player, profile)
end

function UnitService.Start()
	Players.PlayerAdded:Connect(checkPolicy)
	for _, p in Players:GetPlayers() do
		task.spawn(checkPolicy, p)
	end
	table.insert(DataService.OnLoaded, function(player)
		local profile = DataService.Get(player)
		if profile then
			fix(profile)
			publish(player, profile)
		end
	end)
	Remotes.SummonUnits.OnServerInvoke = function(player, bannerId, count, pay)
		if typeof(bannerId) ~= "string" then
			return false, "Unknown banner"
		end
		return UnitService.Summon(player, bannerId, count, pay == "Gems" and "Gems" or "Scrolls")
	end
	Remotes.BuyUnit.OnServerInvoke = function(player, kind, pay)
		if typeof(kind) ~= "string" then
			return false, "Unknown defender"
		end
		return UnitService.Buy(player, kind, pay == "Gems" and "Gems" or "Crests")
	end
	Remotes.SetSquad.OnServerInvoke = function(player, towerType, id)
		if typeof(towerType) ~= "string" or (id ~= nil and typeof(id) ~= "string") then
			return false, "Unknown defender"
		end
		return UnitService.SetSquad(player, towerType, id)
	end
	Remotes.SetLoadout.OnServerInvoke = function(player, towerType, on)
		if typeof(towerType) ~= "string" then
			return false, "Unknown defender"
		end
		return UnitService.SetLoadout(player, towerType, on == true)
	end
	Remotes.GetUnits.OnServerInvoke = UnitService.GetState
end

return UnitService
