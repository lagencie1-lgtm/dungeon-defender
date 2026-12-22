-- The codex: every look in the game, where it is earned and whether you have it (skins doc, rollout step 2:
-- "one screen listing every look and where it is earned"). Built from the same tables the game uses
-- (Store.Skins, GearLooks, Config.Swords), so a new look shows up here by itself. Every entry must say where it
-- comes from: the autotest fails on an entry without a Source.
local Config = require(script.Parent.Config)
local GearLooks = require(script.Parent.GearLooks)
local Items = require(script.Parent.Items)
local Store = require(script.Parent.Store)

local Codex = {}

Codex.Groups = {
	{ Id = "Gear", Name = "Gear" },
	{ Id = "Defenders", Name = "Defenders" },
	{ Id = "Pet", Name = "Pets" },
	{ Id = "Cape", Name = "Capes" },
	{ Id = "Aura", Name = "Glows" },
}

-- the season level whose reward is a skin: SeasonSkins[skinId] = { Level, Paid }
Codex.SeasonSkins = {}
for level = 1, Store.Season.Levels do
	local free, paid = Store.SeasonReward(level)
	for _, reward in { { free, false }, { paid, true } } do
		if reward[1] and reward[1].Kind == "Skin" then
			Codex.SeasonSkins[reward[1].Id] = { Level = level, Paid = reward[2] }
		end
	end
end

-- where a skin from Store.Skins comes from, in words a player can follow (nil = nobody can get it: a bug)
function Codex.SkinSource(id, skin)
	if skin.Source then
		return skin.Source
	end
	local season = Codex.SeasonSkins[id]
	if season then
		return string.format("Season %d%s, level %d", Store.Season.Id, season.Paid and " Pass" or "", season.Level)
	end
	if skin.Free then
		return "Free for everyone"
	end
	if skin.Robux then
		return "Shop > Skins, " .. skin.Robux .. " Robux or " .. skin.TokenPrice .. " theme tokens from map wins"
	end
	if not skin.NotForSale and (skin.Price or 0) > 0 then
		return "Shop > Skins, " .. skin.Price .. " gems"
	end
	return nil
end

-- where a gear look (GearLooks.Items) comes from
local function gearSource(item)
	if item.RebirthOnly then
		return "Your first Rebirth (a hero at the level cap, Heroes screen)"
	elseif item.Free then
		return "Free for everyone"
	elseif item.ComingSoon then
		return "Comes with the full set (Shop > Skins > Outfits, " .. GearLooks.SetRobux .. " Robux)"
	elseif item.SetPiece then
		return "Wardrobe, " .. item.Price .. " gems or " .. item.Robux .. " Robux"
	elseif (item.Price or 0) > 0 then
		return "Wardrobe > Weapons, " .. item.Price .. " gems"
	end
	return nil
end

local function skinGroup(skin)
	return Config.Towers[skin.Target] and "Defenders" or skin.Target
end

-- every skin id: the shop's order first, then the rest (season and pack rewards) by name
local function skinIds()
	local ids, seen = {}, {}
	for _, id in Store.SkinOrder do
		table.insert(ids, id)
		seen[id] = true
	end
	local rest = {}
	for id in Store.Skins do
		if not seen[id] then
			table.insert(rest, id)
		end
	end
	table.sort(rest, function(a, b)
		return Store.Skins[a].Name < Store.Skins[b].Name
	end)
	for _, id in rest do
		table.insert(ids, id)
	end
	return ids
end

-- All entries of a group. `owned` = the player's Owned table (gear looks by slot), `ownedSkins` = OwnedSkins.
-- An entry: Name, Color, Source, Have (looks owned), Total (looks in it), and for the wardrobe jump Kind + Pick.
-- Found rows also carry Chips = { { Color, Have } x 6 }, one per rarity.
function Codex.Entries(groupId, owned, ownedSkins)
	owned, ownedSkins = owned or {}, ownedSkins or {}
	local entries = {}
	if groupId == "Gear" then
		-- drop looks: one row per shape, a chip per rarity
		for _, found in GearLooks.FoundSlots do
			local have = owned[found.Kind] or {}
			for _, base in found.Bases do
				local entry = { Name = base == "" and found.Name or base, Kind = found.Kind, Chips = {}, Have = 0, Total = 0,
					Source = "Gear drops in runs (rarer on Hard and Insane)" }
				for rarity, info in Items.Rarities do
					local id = base == "" and ("Found:" .. rarity) or ("Found:" .. base .. ":" .. rarity)
					local got = have[id] == true
					table.insert(entry.Chips, { Color = info.Color, Have = got })
					entry.Total += 1
					if got then
						entry.Have += 1
						entry.Pick = id -- (the rarest one found: the wardrobe opens on it)
						entry.Color = info.Color
					end
				end
				entry.Color = entry.Color or Items.Rarities[1].Color
				table.insert(entries, entry)
			end
		end
		-- the matching sets: one piece in each of the five slots
		for _, set in GearLooks.Sets do
			local entry = { Name = set.Name .. " set", Color = set.PaintTint or set.Color, Have = 0, Total = 0,
				Kind = "ArmorSkins", Pick = set.Id }
			for _, slot in GearLooks.Slots do
				local item = GearLooks.Find(slot.Id, set.Id)
				if item then
					entry.Total += 1
					entry.Source = gearSource(item)
					if (owned[slot.Id] or {})[set.Id] == true then
						entry.Have += 1
					end
				end
			end
			-- (short: the longer line was cut off with "..." on every phone, device pass 2026-12-22)
			entry.Source = "Wardrobe: by piece or as a set (" .. GearLooks.SetRobux
				.. " Robux) · " .. entry.Total .. " pieces" -- (its colours show in the wardrobe)
			table.insert(entries, entry)
		end
		-- the special weapons (not the Classic one everybody starts with)
		for i = 2, #Config.Swords do
			local item = GearLooks.Find("Swords", Config.Swords[i].Id)
			if item then
				local got = (owned.Swords or {})[item.Id] == true
				table.insert(entries, { Name = item.Name, Color = item.Color, Source = gearSource(item), Have = got and 1 or 0,
					Total = 1, Kind = "Swords", Pick = item.Id })
			end
		end
		return entries
	end
	for _, id in skinIds() do
		local skin = Store.Skins[id]
		if skin.Target ~= "Outfit" and skinGroup(skin) == groupId then
			local got = ownedSkins[id] == true
			local detail = Config.Towers[skin.Target] and Config.Towers[skin.Target].DisplayName
			table.insert(entries, { Id = id, Name = skin.Name, Color = skin.Primary, Source = Codex.SkinSource(id, skin),
				For = detail, Have = got and 1 or 0, Total = 1, Season = Codex.SeasonSkins[id] })
		end
	end
	return entries
end

-- how many looks the player has, of how many there are
function Codex.Count(owned, ownedSkins)
	local have, total = 0, 0
	for _, group in Codex.Groups do
		for _, entry in Codex.Entries(group.Id, owned, ownedSkins) do
			have += entry.Have
			total += entry.Total
		end
	end
	return have, total
end

return Codex
