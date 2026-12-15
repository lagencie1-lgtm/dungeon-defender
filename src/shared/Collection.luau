-- The Collection Book (Lemp 2026-12-10: "a big collectible catalogue kinda like pokemon with ultra rares, and make
-- everything tradeable"). One numbered book of every creature, defender unit and named Legendary in the game.
-- Every creature has four forms: Normal, Golden and Rainbow (fusing, Config.PetTiers) and the ultra-rare Starlit
-- form (Config.StarlitChance on every hatch, exact odds shown, never fused, so each one stays rare).
--
-- Numbers never change once given: a new creature is added at the END of its order list, so "#014" means the
-- same creature forever (players talk about numbers in the Plaza). The autotest fails when a pet, unit or named
-- item is missing from the book.
--
-- profile.Book = { ["Pet:Slimey"] = { n = true, g = true, s = true }, ["Unit:..."] = {...}, ["Named:..."] = {...} }
-- A form counts once you have owned it, even after trading it away (like a real collection log).
local Config = require(script.Parent.Config)
local Items = require(script.Parent.Items)

local Collection = {}

Collection.Forms = {
	{ Id = "n", Name = "Normal" },
	{ Id = "g", Name = "Golden", Color = Color3.fromRGB(255, 196, 60) },
	{ Id = "r", Name = "Rainbow", Color = Color3.fromRGB(255, 140, 220) },
	{ Id = "s", Name = "Starlit", Color = Color3.fromRGB(170, 200, 255), UltraRare = true },
}

-- creature numbers, in the order they joined the game. ONLY ADD AT THE END.
Collection.CreatureOrder = {
	"Slimey", "Leafling", "Stonepup", "MossKitten", "Glowbug", "EmberFox", "CrystalOwl", "MiniGolem",
	"BabyDragon", "StarUnicorn", "Phoenix", "VoidDrake",
}

Collection.Sections = {
	{ Id = "Creatures", Name = "Creatures", Prefix = "Pet" },
	{ Id = "Defenders", Name = "Defenders", Prefix = "Unit" },
	{ Id = "Legends", Name = "Legends", Prefix = "Named" },
}

-- Rewards for stamps (one stamp = one form of one entry). Paid once each, gold and gems only (no paid currency
-- is ever needed). At = stamps in the whole book.
Collection.Milestones = {
	{ At = 5, Gold = 500 },
	{ At = 10, Gold = 1500 },
	{ At = 20, Gold = 4000, Gems = 25 },
	{ At = 30, Gold = 8000, Gems = 50 },
	{ At = 45, Gold = 15000, Gems = 100 },
	{ At = 60, Gold = 30000, Gems = 200 },
}

local function optional(name)
	local module = script.Parent:FindFirstChild(name)
	if not module then
		return nil
	end
	local ok, result = pcall(require, module)
	return ok and type(result) == "table" and result or nil
end

-- builds the entries of every section: { Key, Number, Section, Kind, Name, Rarity, Color, Forms = {"n","g",...} }
local function build()
	local entries, bySection, byKey = {}, {}, {}
	local function add(section, kind, name, rarity, forms, extra)
		bySection[section] = bySection[section] or {}
		local prefix = Collection.SectionById[section].Prefix
		local entry = { Key = prefix .. ":" .. kind, Number = #bySection[section] + 1, Section = section, Kind = kind,
			Name = name, Rarity = rarity, Color = Items.Rarities[math.clamp(rarity, 1, #Items.Rarities)].Color,
			Forms = forms }
		for k, v in extra or {} do
			entry[k] = v
		end
		table.insert(bySection[section], entry)
		table.insert(entries, entry)
		byKey[entry.Key] = entry
	end
	for _, kind in Collection.CreatureOrder do
		local info = Config.Pets[kind]
		if info then
			add("Creatures", kind, info.Name, info.Rarity, { "n", "g", "r", "s" })
		end
	end
	local Units = optional("Units")
	if Units and type(Units.List) == "table" then
		for _, unit in Units.List do
			local kind = unit.Id or unit.Kind
			if kind then
				add("Defenders", kind, unit.Name or kind, unit.Rarity or 3, { "n", "s" })
			end
		end
	end
	local Loot = optional("Loot")
	if Loot and type(Loot.NamedOrder) == "table" and type(Loot.Named) == "table" then
		for _, id in Loot.NamedOrder do
			local named = Loot.Named[id]
			if named then
				add("Legends", id, named.Name, 5, { "n" }, { Text = named.Text })
			end
		end
	end
	return entries, bySection, byKey
end

Collection.SectionById = {}
for _, s in Collection.Sections do
	Collection.SectionById[s.Id] = s
end
Collection.Entries, Collection.BySection, Collection.ByKey = build()

function Collection.FormName(form)
	for _, f in Collection.Forms do
		if f.Id == form then
			return f.Name, f
		end
	end
	return "?", nil
end

-- "#007"
function Collection.NumberText(entry)
	return string.format("#%03d", entry.Number)
end

-- the book key and form of an owned thing (a pet, unit copy or item table), or nil when it has no page
function Collection.KeyOf(kind, data)
	if type(data) ~= "table" then
		return nil
	end
	if kind == "Pet" and data.kind then
		local form = data.starlit and "s" or ({ [0] = "n", "g", "r" })[tonumber(data.tier) or 0] or "n"
		return "Pet:" .. data.kind, form
	elseif kind == "Unit" and data.kind then
		return "Unit:" .. data.kind, data.starlit and "s" or "n"
	elseif kind == "Item" and data.named then
		return "Named:" .. data.named, "n"
	end
	return nil
end

-- marks every form a profile holds right now. Returns the list of { Key, Form } stamps that are new.
function Collection.Scan(profile)
	if type(profile.Book) ~= "table" then
		profile.Book = {}
	end
	local new = {}
	local function note(kind, data)
		local key, form = Collection.KeyOf(kind, data)
		if not key or not Collection.ByKey[key] then
			return
		end
		local page = profile.Book[key]
		if type(page) ~= "table" then
			page = {}
			profile.Book[key] = page
		end
		if not page[form] then
			page[form] = true
			table.insert(new, { Key = key, Form = form })
		end
		-- a Starlit Golden pet is both: it fills the Golden stamp too
		if kind == "Pet" and data.starlit and (tonumber(data.tier) or 0) > 0 then
			local tierForm = ({ "g", "r" })[tonumber(data.tier)]
			if tierForm and not page[tierForm] then
				page[tierForm] = true
				table.insert(new, { Key = key, Form = tierForm })
			end
		end
	end
	for _, pet in type(profile.Pets) == "table" and profile.Pets or {} do
		note("Pet", pet)
	end
	for _, unit in type(profile.Units) == "table" and profile.Units or {} do
		note("Unit", unit)
	end
	for _, item in type(profile.Items) == "table" and profile.Items or {} do
		note("Item", item)
	end
	-- the old Pet Index counts as Normal stamps (pets released before the book existed)
	for kind, seen in type(profile.PetIndex) == "table" and profile.PetIndex or {} do
		if seen == true then
			note("Pet", { kind = kind, tier = 0 })
		end
	end
	return new
end

-- stamps owned and the book's total
function Collection.Count(book)
	local have, total = 0, 0
	for _, entry in Collection.Entries do
		local page = type(book) == "table" and book[entry.Key] or nil
		for _, form in entry.Forms do
			total += 1
			if type(page) == "table" and page[form] then
				have += 1
			end
		end
	end
	return have, total
end

-- the next milestone the book is working towards (for the "next goal" line), or nil when all are claimed.
-- claimed = { ["1"] = true, ... } (string keys: a save can't hold an array with gaps)
function Collection.NextMilestone(claimed)
	for i, m in Collection.Milestones do
		if not (type(claimed) == "table" and claimed[tostring(i)]) then
			return m, i
		end
	end
	return nil
end

return Collection
