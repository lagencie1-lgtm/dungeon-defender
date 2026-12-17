-- Trading (Lemp 2026-12-10: "make everything tradeable", plus a huge trading plaza). The rules shared by the
-- server (TradeService) and the trade window (Trade.client). The server alone moves things between saves.
--
-- What can be traded (an "asset"):
--   { Kind = "Pet",  Id = <pet id> }                    a pet from the pet bag (any tier, Starlit too)
--   { Kind = "Item", Id = <item id> }                   a gear item from the backpack
--   { Kind = "Unit", Id = <unit copy id> }              a summoned defender unit (profile.Units, summon thread)
--   { Kind = "Look", Slot = <Owned kind>, Id = <id> }   a look you own: a skin, a gear look, a title
-- Never traded: gems, gold, scrap, dust, game passes, heroes, towers, free looks and Found looks (those are
-- records of what you picked up, not things). Paid currencies stay out so nobody can sell gems for real money.
--
-- Scam rules (stop the classic "swap at the last second"):
--   1. Any change to either offer takes back both Ready presses and greys Ready for ChangeLockSeconds.
--   2. Both Ready -> a second screen shows exactly what leaves and what arrives, and Confirm only works after
--      ConfirmSeconds. Any change there sends both players back to step 1.
--   3. Nothing in a player's team, worn or equipped can be offered (so the hero never changes mid-trade).
local Config = require(script.Parent.Config)
local Items = require(script.Parent.Items)
local GearLooks = require(script.Parent.GearLooks)
local Store = require(script.Parent.Store)

local Trade = {}

Trade.MaxPerSide = 9
Trade.UnlockWins = 1 -- a player can trade after winning one map (stops brand-new throwaway accounts)
Trade.RequestSeconds = 20 -- a trade request waits this long for an answer
Trade.RequestCooldown = 5 -- seconds between two requests to the same player
Trade.ChangeLockSeconds = 3
Trade.ConfirmSeconds = 3
Trade.HistorySize = 20 -- trades kept in each save's history
Trade.MaxPerHour = 40 -- finished trades per player per hour (stops bots draining an account fast)
Trade.LedgerKeepDays = 30

-- looks that come back by themselves (a game pass or a pack re-grants them): trading them would copy them
Trade.LookNoTrade = {
	Skins = { CapeVIP = true, CapeHero = true },
	Titles = { None = true },
}

-- the kinds of Owned looks that can be traded, with how to read and reset their equipped field
local LOOK_SLOTS = { Skins = true, Titles = true }
local DEFAULT_LOOK = {} -- [gear look slot] = the look everyone has
for _, slot in GearLooks.Slots do
	LOOK_SLOTS[slot.Id] = true
	DEFAULT_LOOK[slot.Id] = slot.Default
end

-------------------------------------------------------------------------------
-- reading assets in a profile
-------------------------------------------------------------------------------
function Trade.Key(asset)
	if type(asset) ~= "table" then
		return nil
	end
	if asset.Kind == "Look" then
		return "Look:" .. tostring(asset.Slot) .. ":" .. tostring(asset.Id)
	end
	return tostring(asset.Kind) .. ":" .. tostring(asset.Id)
end

-- a clean copy of what the client sent (only the fields we use, all strings)
function Trade.Clean(asset)
	if type(asset) ~= "table" or type(asset.Kind) ~= "string" or type(asset.Id) ~= "string" or #asset.Id > 80 then
		return nil
	end
	if asset.Kind == "Look" then
		if type(asset.Slot) ~= "string" or not LOOK_SLOTS[asset.Slot] then
			return nil
		end
		return { Kind = "Look", Slot = asset.Slot, Id = asset.Id }
	elseif asset.Kind == "Pet" or asset.Kind == "Item" or asset.Kind == "Unit" then
		return { Kind = asset.Kind, Id = asset.Id }
	end
	return nil
end

local LISTS = { Pet = "Pets", Item = "Items", Unit = "Units" }

local function findIn(list, id)
	for i, thing in type(list) == "table" and list or {} do
		if type(thing) == "table" and thing.id == id then
			return thing, i
		end
	end
	return nil, nil
end

-- the thing an asset points at in a profile (a pet/item/unit table, or true for an owned look), and its index
function Trade.Find(profile, asset)
	if type(profile) ~= "table" or type(asset) ~= "table" then
		return nil
	end
	local list = LISTS[asset.Kind]
	if list then
		return findIn(profile[list], asset.Id)
	end
	if asset.Kind == "Look" then
		local owned = type(profile.Owned) == "table" and profile.Owned[asset.Slot]
		if type(owned) == "table" and owned[asset.Id] == true then
			return true, nil
		end
	end
	return nil
end

-- a look's catalogue entry: { Name, Rarity (1-6), Gems (what it cost in gems, for the value hint), Free, Found }
function Trade.LookInfo(slot, id)
	if slot == "Skins" then
		local skin = Store.Skins[id]
		if not skin then
			return nil
		end
		local rarity = ({ Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6 })[skin.Tier] or 3
		local gems = (skin.Price and skin.Price > 0) and skin.Price or (skin.Robux and 200 or 80)
		return { Name = skin.Name, Rarity = rarity, Gems = gems, Free = skin.Free == true }
	elseif slot == "Titles" then
		local title = Config.FindById(Config.Titles, id)
		if not title then
			return nil
		end
		local gems = title.Price or 0
		return { Name = "Title: " .. title.Name, Rarity = gems >= 200 and 4 or gems >= 60 and 3 or 2,
			Gems = gems > 0 and gems or 150, Free = id == "None" }
	elseif GearLooks.Items[slot] then
		local look = GearLooks.Find(slot, id)
		if not look then
			return nil
		end
		local gems = look.Price or 0
		return { Name = look.Name, Rarity = look.Rarity or (gems >= 300 and 5 or gems >= 120 and 4 or 3),
			Gems = gems > 0 and gems or 150, Free = look.Free == true, Found = look.Found == true,
			Default = id == DEFAULT_LOOK[slot] }
	end
	return nil
end

-- is this thing part of what the player is using right now (team pet, worn gear, squad unit)?
function Trade.InUse(profile, asset)
	if asset.Kind == "Pet" then
		if profile.EquippedPet == asset.Id then
			return true
		end
		for _, id in type(profile.PetTeam) == "table" and profile.PetTeam or {} do
			if id == asset.Id then
				return true
			end
		end
	elseif asset.Kind == "Item" then
		for _, id in type(profile.Gear) == "table" and profile.Gear or {} do
			if id == asset.Id then
				return true
			end
		end
	elseif asset.Kind == "Unit" then
		-- the summon thread keeps profile.Squad = { [towerType] = copy id }; a squad copy is in use
		for _, id in type(profile.Squad) == "table" and profile.Squad or {} do
			if id == asset.Id then
				return true
			end
		end
	end
	return false
end

-- can this player offer this asset? Returns true, or false and a reason a child can read
function Trade.CanOffer(profile, asset)
	local thing = Trade.Find(profile, asset)
	if thing == nil then
		return false, "You don't have that any more"
	end
	if asset.Kind == "Look" then
		local info = Trade.LookInfo(asset.Slot, asset.Id)
		local blocked = Trade.LookNoTrade[asset.Slot]
		if not info or info.Free or info.Found or info.Default or (blocked and blocked[asset.Id]) then
			return false, "This look can't be traded"
		end
		return true
	end
	if Trade.InUse(profile, asset) then
		return false, asset.Kind == "Pet" and "Take it out of your team first"
			or asset.Kind == "Item" and "Take it off first" or "Take it out of your squad first"
	end
	if type(thing) == "table" and thing.noTrade then
		return false, "This one can't be traded"
	end
	return true
end

-- can this profile take these assets (snapshots from the other side)? Returns true or false and why
function Trade.CanReceive(profile, incoming, outgoing)
	local pets, items = 0, 0
	for _, a in outgoing do
		if a.Kind == "Pet" then
			pets -= 1
		elseif a.Kind == "Item" then
			items -= 1
		end
	end
	for _, a in incoming do
		if a.Kind == "Pet" then
			pets += 1
		elseif a.Kind == "Item" then
			items += 1
		elseif a.Kind == "Look" then
			if Trade.Find(profile, a) then
				return false, "already owns " .. ((Trade.LookInfo(a.Slot, a.Id) or {}).Name or "that look")
			end
		end
	end
	local petCount = #(type(profile.Pets) == "table" and profile.Pets or {})
	if pets > 0 and petCount + pets > Config.PetBagSize then
		return false, "pet bag is full"
	end
	local itemCount = #(type(profile.Items) == "table" and profile.Items or {})
	if items > 0 and itemCount + items > Items.BackpackSize then
		return false, "backpack is full"
	end
	return true
end

-------------------------------------------------------------------------------
-- moving assets (pure: works on save tables, so the ledger can replay one side after a crash)
-------------------------------------------------------------------------------
local function deepCopy(v)
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = deepCopy(x)
	end
	return out
end

-- what leaves a profile, frozen: the asset plus a copy of its data (a pet keeps its level, tier, Starlit...)
function Trade.Snapshot(profile, asset)
	local thing = Trade.Find(profile, asset)
	local snap = { Kind = asset.Kind, Id = asset.Id, Slot = asset.Slot }
	if type(thing) == "table" then
		snap.Data = deepCopy(thing)
	end
	return snap
end

-- takes one asset out of a profile (no-op when it is already gone: a replay may run twice)
local function takeOut(profile, asset)
	local list = LISTS[asset.Kind]
	if list then
		local _, i = findIn(profile[list], asset.Id)
		if i then
			table.remove(profile[list], i)
		end
		return
	end
	if asset.Kind == "Look" and type(profile.Owned) == "table" and type(profile.Owned[asset.Slot]) == "table" then
		profile.Owned[asset.Slot][asset.Id] = nil
		-- whoever wore it goes back to the default look
		local eq = type(profile.Equipped) == "table" and profile.Equipped or nil
		if eq then
			if asset.Slot == "Skins" and type(eq.Skins) == "table" then
				for target, id in eq.Skins do
					if id == asset.Id then
						eq.Skins[target] = nil
					end
				end
			elseif asset.Slot == "Titles" and eq.Title == asset.Id then
				eq.Title = "None"
			else
				for _, slot in GearLooks.Slots do
					if slot.Id == asset.Slot and eq[slot.Field] == asset.Id then
						eq[slot.Field] = slot.Default
					end
				end
			end
		end
	end
end

-- puts one snapshot into a profile (no-op when it is already there)
local function putIn(profile, snap)
	local list = LISTS[snap.Kind]
	if list then
		if type(profile[list]) ~= "table" then
			profile[list] = {}
		end
		if not findIn(profile[list], snap.Id) and type(snap.Data) == "table" then
			local copy = deepCopy(snap.Data)
			copy.new = true -- (the backpack/pet bag shows it as new)
			table.insert(profile[list], copy)
		end
		return
	end
	if snap.Kind == "Look" then
		profile.Owned = type(profile.Owned) == "table" and profile.Owned or {}
		profile.Owned[snap.Slot] = type(profile.Owned[snap.Slot]) == "table" and profile.Owned[snap.Slot] or {}
		profile.Owned[snap.Slot][snap.Id] = true
	end
end

-- one side of a finished trade: `give` leaves, `get` arrives. Safe to run twice (the ledger may replay it).
-- Returns false when this trade was already applied to this profile.
function Trade.ApplySide(profile, tradeId, give, get)
	profile.AppliedTrades = type(profile.AppliedTrades) == "table" and profile.AppliedTrades or {}
	if profile.AppliedTrades[tradeId] then
		return false
	end
	for _, asset in give do
		takeOut(profile, asset)
	end
	for _, snap in get do
		putIn(profile, snap)
	end
	profile.AppliedTrades[tradeId] = os.time()
	-- forget trades older than the ledger keeps them (the ledger can't replay those any more)
	local cutoff = os.time() - Trade.LedgerKeepDays * 86400
	for id, at in profile.AppliedTrades do
		if type(at) ~= "number" or at < cutoff then
			profile.AppliedTrades[id] = nil
		end
	end
	return true
end

-------------------------------------------------------------------------------
-- describing assets (the trade window, history, value hint)
-------------------------------------------------------------------------------
-- { Name, Rarity, Color, Sub } for a snapshot or a live asset's data
function Trade.Describe(snap)
	local d = snap.Data or {}
	if snap.Kind == "Pet" then
		local info = Config.Pets[d.kind] or {}
		local tierName = (Config.PetTiers[tonumber(d.tier) or 0] or Config.PetTiers[0]).Name
		local name = info.Name or tostring(d.kind)
		if tierName ~= "" then
			name = tierName .. " " .. name
		end
		if d.starlit then
			name = "Starlit " .. name
		end
		local rarity = info.Rarity or 1
		return { Name = name, Rarity = rarity, Color = Items.Rarities[rarity].Color, Sub = "Lv " .. (d.level or 1),
			Starlit = d.starlit == true }
	elseif snap.Kind == "Item" then
		local rarity = math.clamp(tonumber(d.rarity) or 1, 1, #Items.Rarities)
		local name = type(d.name) == "string" and Items.DisplayName(d) or "Item"
		return { Name = name, Rarity = rarity, Color = Items.Rarities[rarity].Color,
			Sub = Items.Rarities[rarity].Name .. " " .. tostring(d.slot or "") }
	elseif snap.Kind == "Unit" then
		local ok, Units = pcall(require, script.Parent:FindFirstChild("Units"))
		local info = ok and type(Units) == "table" and Units.ById and Units.ById[d.kind] or {}
		local rarity = math.clamp(info.Rarity or 3, 1, #Items.Rarities)
		local name = info.Name or tostring(d.kind)
		if d.starlit then
			name = "Starlit " .. name
		end
		return { Name = name, Rarity = rarity, Color = Items.Rarities[rarity].Color,
			Sub = string.rep("*", math.clamp(tonumber(d.stars) or 1, 1, 5)), Starlit = d.starlit == true }
	elseif snap.Kind == "Look" then
		local info = Trade.LookInfo(snap.Slot, snap.Id) or { Name = snap.Id, Rarity = 3 }
		local rarity = math.clamp(info.Rarity or 3, 1, #Items.Rarities)
		return { Name = info.Name, Rarity = rarity, Color = Items.Rarities[rarity].Color, Sub = "Look" }
	end
	return { Name = "?", Rarity = 1, Color = Items.Rarities[1].Color, Sub = "" }
end

-- A rough value in "points" so a child can see when a trade is lopsided. Not a price: the window shows it as
-- a bar ("fair" / "you give a lot more"), never as a number to haggle over.
Trade.RarityPoints = { 1, 3, 10, 40, 250, 1200 }
Trade.StarlitTimes = 40 -- 1 in 400 hatches (Config.StarlitChance) but Starlit pets don't fuse: worth ~40 copies
function Trade.Value(snap)
	local d = snap.Data or {}
	local desc = Trade.Describe(snap)
	local base = Trade.RarityPoints[desc.Rarity] or 1
	if snap.Kind == "Pet" then
		local tier = tonumber(d.tier) or 0
		local v = base * (Config.PetFuseCount ^ tier)
		if d.evolved then
			v *= 1.3
		end
		if d.starlit then
			v *= Trade.StarlitTimes
		end
		return v
	elseif snap.Kind == "Item" then
		local v = base * (1 + (tonumber(d.plus) or 0) * 0.15) * (1 + (tonumber(d.ilvl) or 1) / 40)
		if d.named then
			v *= 6
		end
		return v
	elseif snap.Kind == "Unit" then
		local v = base * 4 * (tonumber(d.stars) or 1)
		if d.starlit then
			v *= Trade.StarlitTimes
		end
		return v
	elseif snap.Kind == "Look" then
		local info = Trade.LookInfo(snap.Slot, snap.Id)
		return info and info.Gems / 4 or 5
	end
	return 1
end

-- "Fair", "You give more" or "You get more" for a pair of value totals (within 25% counts as fair)
function Trade.Balance(giveValue, getValue)
	if giveValue <= 0 and getValue <= 0 then
		return "Empty"
	end
	local hi, lo = math.max(giveValue, getValue), math.min(giveValue, getValue)
	if lo >= hi * 0.75 then
		return "Fair"
	end
	return giveValue > getValue and "YouGiveMore" or "YouGetMore"
end

return Trade
