-- Cosmetic palettes shared by the shop and the character renderer, and the wardrobe: every gear look a player
-- has picked up in a drop ("Found" looks) is kept and can be worn over any stat gear (skins doc, rollout step 2).
local Config = require(script.Parent.Config)
local Items = require(script.Parent.Items)

local GearLooks = {}

GearLooks.Slots = {
	{ Id = "Swords", Field = "Sword", Name = "Weapons", Default = "Classic" },
	{ Id = "ArmorSkins", Field = "ArmorSkin", Name = "Armor", Default = "Default" },
	{ Id = "HelmSkins", Field = "HelmSkin", Name = "Helms", Default = "Default" },
	{ Id = "BootSkins", Field = "BootSkin", Name = "Boots", Default = "Default" },
	{ Id = "AmuletSkins", Field = "AmuletSkin", Name = "Amulets", Default = "Default" },
}

local rgb = Color3.fromRGB
-- HelmScale (2026-12-13, coordinator: "make the Rimewarden and Brambleguard helms read bigger"): a set's own helm model
-- is fitted to the head by its HEIGHT like the base model. The Brambleguard hood carries a shoulder cape and the
-- Rimewarden crown tall ice spikes, so their part on the head came out small (crown width/height 1.31 against the base
-- crown's 1.68; hood depth/height 0.57 against 0.80). Their own model is worn this much bigger.
GearLooks.Sets = {
	{ Id = "Brambleguard", Name = "Brambleguard", Finish = "Moss green and aged brass", Color = rgb(171, 222, 108), PaintTint = rgb(147, 194, 108),
		Leather = rgb(68, 97, 57), Metal = rgb(162, 130, 72), Armor = "Tunic", Helm = "Hood",
		Jewel = Enum.PartType.Ball, BootCuff = 0.28, HelmScale = 1.35 },
	{ Id = "Cinderforge", Name = "Cinderforge", Finish = "Ember orange and hammered copper", Color = rgb(246, 150, 70), PaintTint = rgb(209, 133, 102),
		Leather = rgb(88, 56, 47), Metal = rgb(180, 114, 69), Armor = "Chestplate", Helm = "Helm",
		Jewel = Enum.PartType.Block, BootCuff = 0.42 },
	{ Id = "Rimewarden", Name = "Rimewarden", Finish = "Ice blue and silver", Color = rgb(150, 227, 247), PaintTint = rgb(139, 191, 225),
		Leather = rgb(63, 87, 111), Metal = rgb(161, 188, 196), Armor = "Mail", Helm = "Crown",
		Jewel = Enum.PartType.Block, BootCuff = 0.36, HelmScale = 1.3 },
	{ Id = "Riftkeeper", Name = "Riftkeeper", Finish = "Amethyst and pale iron", Color = rgb(199, 160, 245), PaintTint = rgb(162, 132, 211),
		Leather = rgb(81, 64, 112), Metal = rgb(169, 152, 197), Armor = "Chestplate", Helm = "Helm",
		Jewel = Enum.PartType.Ball, BootCuff = 0.32 },
	{ Id = "Hearthwatch", Name = "Hearthwatch", Finish = "Brick red and worn bronze", Color = rgb(220, 151, 91),
		PaintTint = rgb(181, 103, 94), Leather = rgb(103, 59, 51), Metal = rgb(152, 112, 78),
		Armor = "Mail", Helm = "Helm", Jewel = Enum.PartType.Block, BootCuff = 0.38 },
	{ Id = "Lanternwood", Name = "Lanternwood", Finish = "Honey amber and dark oak", Color = rgb(255, 205, 118),
		PaintTint = rgb(217, 168, 102), Leather = rgb(110, 79, 54), Metal = rgb(174, 130, 64),
		Armor = "Tunic", Helm = "Hood", Jewel = Enum.PartType.Ball, BootCuff = 0.25 },
	{ Id = "Moonstone", Name = "Moonstone", Finish = "Pearl white and slate blue", Color = rgb(206, 219, 248),
		PaintTint = rgb(166, 171, 210), Leather = rgb(60, 75, 108), Metal = rgb(206, 195, 179),
		Armor = "Mail", Helm = "Crown", Jewel = Enum.PartType.Block, BootCuff = 0.28 },
	{ Id = "Suncrest", Name = "Suncrest", Finish = "Sunlit brass and ivory", Color = rgb(255, 224, 139),
		PaintTint = rgb(229, 197, 143), Leather = rgb(114, 85, 63), Metal = rgb(188, 138, 69),
		Armor = "Chestplate", Helm = "Crown", Jewel = Enum.PartType.Ball, BootCuff = 0.45 },
}

-- What the 8 sets cost (Lemp 2026-12-15: "Each of the pieces should be sold, nothing free - full sets for robux -
-- single pieces for either robux or diamonds"). One piece = one slot of a set: its weapon look covers all six hero
-- weapons, its armor look the chest, shoulder pads, arm and leg guards. Gems are the free path (earned in play):
-- about 70 a Normal win plus dailies, so the armor is about 15-20 wins. The full set is Robux only and also gives
-- the set's matching defender and pet looks. Boots and amulets are still plain coloured blocks, so they are not
-- sold on their own until they have painted models (ComingSoon); the full set already includes them.
-- Robux products: Store.GearLookProducts (one per piece and per set; Id 0 shows "Robux: soon").
GearLooks.SetPrices = {
	Swords = { Gems = 800, Robux = 79 },
	ArmorSkins = { Gems = 1200, Robux = 99 },
	HelmSkins = { Gems = 800, Robux = 79 },
	BootSkins = { Gems = 500, Robux = 49, ComingSoon = true },
	AmuletSkins = { Gems = 500, Robux = 49, ComingSoon = true },
}
GearLooks.SetRobux = 399

GearLooks.BySlot = {}
GearLooks.Items = {}
for _, slot in GearLooks.Slots do
	GearLooks.BySlot[slot.Id] = slot
	local items = {}
	if slot.Id == "Swords" then
		items[1] = Config.Swords[1]
	else
		items[1] = { Id = slot.Default, Name = "Your gear", Price = 0, Color = rgb(201, 194, 179) }
	end
	local price = GearLooks.SetPrices[slot.Id]
	for _, set in GearLooks.Sets do
		local item = table.clone(set)
		item.Price = price.Gems
		item.Robux = price.Robux
		item.Product = "Look" .. slot.Id .. set.Id
		item.ComingSoon = price.ComingSoon
		item.SetPiece = true
		table.insert(items, item)
	end
	if slot.Id == "Swords" then
		for i = 2, #Config.Swords do
			table.insert(items, Config.Swords[i])
		end
	end
	GearLooks.Items[slot.Id] = items
end

-- Found looks: what a dropped helmet, armor or weapon looks like on the hero (its shape and its rarity colour).
-- Picking one up keeps that look in the wardrobe forever; it never comes from the shop.
--   Swords      "Found:6"        a weapon's rarity glow (the weapon's shape stays the one its stats use)
--   HelmSkins   "Found:Crown:6"  a helmet shape in a rarity colour
--   ArmorSkins  "Found:Mail:6"
GearLooks.FoundSlots = {
	{ Item = "Weapon", Kind = "Swords", Field = "Sword", Bases = { "" }, Name = "Weapon glow" },
	{ Item = "Helmet", Kind = "HelmSkins", Field = "HelmSkin", Bases = Items.ArmorNames.Helmet },
	{ Item = "Armor", Kind = "ArmorSkins", Field = "ArmorSkin", Bases = Items.ArmorNames.Armor },
}
GearLooks.FoundByItemSlot = {}
for _, found in GearLooks.FoundSlots do
	GearLooks.FoundByItemSlot[found.Item] = found
	for _, base in found.Bases do
		for rarity, info in Items.Rarities do
			local isWeapon = base == ""
			table.insert(GearLooks.Items[found.Kind], {
				Id = isWeapon and ("Found:" .. rarity) or ("Found:" .. base .. ":" .. rarity),
				Name = info.Name .. " " .. (isWeapon and "glow" or base),
				Found = true, Base = not isWeapon and base or nil, Rarity = rarity, Color = info.Color,
			})
		end
	end
end

-- the Found look id for a gear item (an Items table: slot, base, rarity), or nil for slots without one
function GearLooks.FoundId(item)
	local found = type(item) == "table" and GearLooks.FoundByItemSlot[item.slot]
	if not found or type(item.rarity) ~= "number" or not Items.Rarities[item.rarity] then
		return nil, nil
	end
	if found.Item == "Weapon" then
		return found.Kind, "Found:" .. item.rarity
	end
	if not table.find(found.Bases, item.base) then
		return nil, nil
	end
	return found.Kind, "Found:" .. item.base .. ":" .. item.rarity
end

function GearLooks.OutfitItem(slot, outfitId)
	return outfitId == "Original" and slot.Default or outfitId
end

function GearLooks.IsOutfitWorn(player, outfitId)
	for _, slot in GearLooks.Slots do
		if player:GetAttribute("Equipped" .. slot.Field) ~= GearLooks.OutfitItem(slot, outfitId) then
			return false
		end
	end
	return true
end

function GearLooks.Find(kind, id)
	local items = GearLooks.Items[kind]
	return items and Config.FindById(items, id) or nil
end

function GearLooks.Worn(player, kind, field)
	local look = GearLooks.Find(kind, player:GetAttribute("Equipped" .. field))
	return look and look.PaintTint and look or nil
end

-- the Found look worn over an item slot ("Helmet", "Armor", "Weapon"), or nil. `who` is a player or a preview model.
function GearLooks.FoundWorn(who, itemSlot)
	local found = GearLooks.FoundByItemSlot[itemSlot]
	local look = found and GearLooks.Find(found.Kind, who:GetAttribute("Equipped" .. found.Field))
	return look and look.Found and look or nil
end

-- The glowing part of a piece (c_255_255_255): the long core of a blade or a bow's string is light and stays Neon. A cut
-- stone, lens or crystal is a stone in the set's colour: as Neon it was a white blot without facets (2026-12-25, cycle 20).
-- (the curved blades and the wrenches carry one stone on each face: their part is long too, from face to face)
-- A lantern's windows, a flame and the fire ball of the Hearthwatch staff are light as well.
local LAMPS = { gear_bracer_lanternwood = true, gear_cuisse_lanternwood = true, gear_mail_hearthwatch = true, gear_staff_hearthwatch = true }
function GearLooks.StoneMaterial(model: string, size: Vector3)
	local a = { size.X, size.Y, size.Z }
	table.sort(a)
	local light = string.find(model, "_bow") or string.find(model, "sword_long") or string.find(model, "sword_great")
	return (LAMPS[model] or light and a[3] > 3.2 * a[2]) and Enum.Material.Neon or Enum.Material.SmoothPlastic
end

return GearLooks
