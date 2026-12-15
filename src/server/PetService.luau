-- Pets: hatch eggs with gold, equip up to three (Config.PetTeamLevels), they follow your hero and give
-- a small bonus. The first one is the lead. Pets level up while you play and can evolve once.
-- New kinds go into the Pet Index and pay a one-off reward.
-- Five copies fuse into a Golden pet, five Goldens into a Rainbow one (Config.PetTiers). Spare pets recycle into
-- Pet Dust, which buys a pet of your choice from the Pet Index (Config.PetDustPrice).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Effects = require(script.Parent.Effects)
local ArtService = require(script.Parent.ArtService)
local StoreService = require(script.Parent.StoreService)
local BookService = require(script.Parent.BookService)

local PetService = {}

local followers = {} -- [player] = list of { pet = the pet's data, model = its model following the hero }, lead first
local rng = Random.new()

-- set by HeroService: recomputes stats when the pet changes
PetService.OnPetChanged = function(_player) end

local function findPet(profile, id)
	for i, pet in profile.Pets or {} do
		if pet.id == id then
			return pet, i
		end
	end
	return nil, nil
end

-- the bonus a pet gives right now, as { stat, percent }
function PetService.BonusOf(pet)
	local info = Config.Pets[pet.kind]
	if not info then
		return nil, 0
	end
	return info.Stat, Config.PetBonusValue(pet)
end

-- how many pets may walk with this player: by the level of their best hero
function PetService.SlotsOf(player)
	local profile = DataService.Get(player)
	local best = 1
	for _, hero in (profile and profile.Heroes) or {} do
		best = math.max(best, type(hero) == "table" and hero.Level or 1)
	end
	if profile and (profile.Rebirths or 0) > 0 then
		best = math.huge -- a reborn hero starts at level 1 again, but keeps its pet team
	end
	local slots = 0
	for _, level in Config.PetTeamLevels do
		if best >= level then
			slots += 1
		end
	end
	return math.max(slots, 1)
end

-- the ids of the team, lead first. Older saves only know EquippedPet: that one is the lead.
local function teamIds(profile, slots)
	local ids = {}
	local function add(id)
		if id and #ids < slots and not table.find(ids, id) and findPet(profile, id) then
			table.insert(ids, id)
		end
	end
	add(profile.EquippedPet)
	for _, id in profile.PetTeam or {} do
		add(id)
	end
	return ids
end

local function setTeam(profile, ids)
	profile.EquippedPet = ids[1]
	profile.PetTeam = ids
end

-- the pets walking with this player, lead first
function PetService.Team(player)
	local profile = DataService.Get(player)
	local team = {}
	if profile then
		for _, id in teamIds(profile, PetService.SlotsOf(player)) do
			table.insert(team, (findPet(profile, id)))
		end
	end
	return team
end

-- every bonus of the team as { stat, percent }: the lead in full, helpers a part (Config.PetHelperBonus)
function PetService.TeamBonuses(player)
	local list = {}
	for i, pet in PetService.Team(player) do
		local stat, value = PetService.BonusOf(pet)
		if stat then
			table.insert(list, { stat, value * (i == 1 and 1 or Config.PetHelperBonus) })
		end
	end
	return list
end

-- the lead pet's model following this player's hero (or nil)
function PetService.FollowerOf(player)
	local f = followers[player]
	return f and f[1] and f[1].model
end

-- every pet of the team with its model: a list of { pet, model }
function PetService.FollowersOf(player)
	return followers[player] or {}
end

function PetService.EquippedPet(player)
	local profile = DataService.Get(player)
	if not profile then
		return nil
	end
	local lead = teamIds(profile, 1)[1]
	if not lead then
		return nil
	end
	return findPet(profile, lead)
end

-- kinds this player has ever hatched (older saves: the pets they still have)
local function indexOf(profile)
	if type(profile.PetIndex) ~= "table" then
		profile.PetIndex = {}
	end
	for _, pet in profile.Pets or {} do
		profile.PetIndex[pet.kind] = true
	end
	return profile.PetIndex
end

local function send(player)
	local profile = DataService.Get(player)
	if profile then
		BookService.Scan(player) -- (every pet change passes here: the Collection Book stamps new forms)
		Remotes.Pets:FireClient(player, profile.Pets or {}, profile.EquippedPet,
			teamIds(profile, PetService.SlotsOf(player)), indexOf(profile), PetService.SlotsOf(player), profile.PetDust or 0)
	end
end

-- sends the pet bag again (after a trade, TradeService)
function PetService.Refresh(player)
	send(player)
end

-------------------------------------------------------------------------------
-- the pet model following the hero
-------------------------------------------------------------------------------
local function buildModel(pet, skin, withTag)
	local info = Config.Pets[pet.kind]
	local color = skin and skin.Primary or info.Color
	local scale = pet.evolved and 1.6 or 1
	local model = Instance.new("Model")
	model.Name = "Pet"
	local function p(props)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		for k, v in props do
			part[k] = v
		end
		part.Parent = model
		return part
	end
	local body = p({ Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.6 * scale, Color = color,
		Material = info.Shape == "Bug" and Enum.Material.Neon or Enum.Material.SmoothPlastic })
	model.PrimaryPart = body
	local offsets = {} -- [part] = offset from the body
	local function add(props, offset)
		local part = p(props)
		offsets[part] = offset
	end
	-- the painted Blender model of this pet (art/blender/pets.py); the simple shapes below are the fallback
	local template = ArtService.Model("pet_" .. string.lower(pet.kind))
	if template then
		local look = template:Clone()
		local _, size = look:GetBoundingBox()
		look:ScaleTo(look:GetScale() * (2.3 * scale) / size.Y)
		local box = look:GetBoundingBox()
		StoreService.ApplyModelSkin(look, skin)
		for _, part in look:GetChildren() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				offsets[part] = CFrame.new(-box.Position) * part.CFrame
				part.Parent = model
			end
		end
		look:Destroy()
		body.Transparency = 1
	end
	if not template then
		for side = -1, 1, 2 do
			add({ Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.35 * scale, Color = Color3.new(0, 0, 0) },
				CFrame.new(side * 0.35 * scale, 0.25 * scale, -0.7 * scale))
		end
		if info.Shape == "Pup" then
			for side = -1, 1, 2 do
				add({ Name = "Ear", Size = Vector3.new(0.3, 0.7, 0.3) * scale, Color = color }, CFrame.new(side * 0.5 * scale, 0.9 * scale, 0))
			end
		elseif info.Shape == "Sprout" then
			add({ Name = "Leaf", Size = Vector3.new(0.9, 0.15, 0.5) * scale, Color = Color3.fromRGB(60, 200, 60) },
				CFrame.new(0, 1 * scale, 0) * CFrame.Angles(0, 0, math.rad(20)))
		elseif info.Shape == "Bug" then
			for side = -1, 1, 2 do
				add({ Name = "Wing", Size = Vector3.new(1, 0.1, 0.6) * scale, Color = Color3.new(1, 1, 1), Transparency = 0.4 },
					CFrame.new(side * 0.9 * scale, 0.4 * scale, 0.2))
			end
			local light = Instance.new("PointLight")
			light.Color = color
			light.Range = 8
			light.Parent = body
		elseif info.Shape == "Golem" then
			body.Material = Enum.Material.Basalt
			add({ Name = "Core", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.6 * scale, Color = Color3.fromRGB(255, 140, 40),
				Material = Enum.Material.Neon }, CFrame.new(0, 0, -0.6 * scale))
		elseif info.Shape == "Dragon" then
			for side = -1, 1, 2 do
				add({ Name = "Wing", Size = Vector3.new(1.4, 0.15, 0.8) * scale, Color = color:Lerp(Color3.new(0, 0, 0), 0.3) },
					CFrame.new(side * 1.1 * scale, 0.5 * scale, 0.2) * CFrame.Angles(0, 0, side * math.rad(25)))
				add({ Name = "Horn", Size = Vector3.new(0.2, 0.5, 0.2) * scale, Color = Color3.fromRGB(255, 220, 120) },
					CFrame.new(side * 0.35 * scale, 0.85 * scale, -0.2 * scale))
			end
		end
	end
	local tier, tierLevel = Config.PetTierOf(pet)
	if tierLevel > 0 then
		-- Golden and Rainbow: a soft wash of colour over the painted pet, never seen through walls. (A texture on a
		-- MeshPart can't be tinted by its Color, a Highlight fill can.) Rainbow turns slowly on each device.
		local wash = Instance.new("Highlight")
		wash.Name = "TierWash"
		wash.FillColor = tier.Color
		wash.FillTransparency = tier.Wash
		wash.OutlineTransparency = 1
		wash.DepthMode = Enum.HighlightDepthMode.Occluded
		wash.Parent = model
	end
	if pet.evolved then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = skin and skin.Accent or info.Color
		sparkles.Parent = body
	end
	if withTag == false then
		return model, offsets -- helpers of the team carry no name tag: three labels round one hero is clutter
	end
	-- (sized in studs, not pixels: from the far battle camera on a phone a pixel-sized tag was bigger than the pet)
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromScale(5, 0.8)
	tag.StudsOffset = Vector3.new(0, 1.8 * scale, 0)
	tag.MaxDistance = 60
	tag.Parent = body
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = tierLevel == 1 and tier.Color or Items.Rarities[info.Rarity].Color
	label.TextStrokeTransparency = 0.3
	label.Text = Config.PetNameOf(pet) .. " Lv " .. (pet.level or 1)
	if tierLevel == 2 then
		label.TextColor3 = Color3.new(1, 1, 1)
		local keys = {}
		for i, hue in Config.RainbowHues do
			table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#Config.RainbowHues - 1), hue))
		end
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(keys)
		gradient.Parent = label
	end
	label.Parent = tag
	return model, offsets
end

local function placeFollower(player, pet, slot)
	local model, offsets = buildModel(pet, StoreService.SkinFor(player, "Pet"), slot == 1)
	-- The server only places the pet once, as one welded piece. Every player's own device then moves it
	-- (src/client/PetFollow.client.luau): motion sent from the server stutters on phones.
	local body = model.PrimaryPart
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	body.CFrame = root and root.CFrame * CFrame.new(3, 0, 2.5) or CFrame.new(0, -200, 0)
	for part, offset in offsets do
		part.CFrame = body.CFrame * offset
		part.Anchored = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = body
		weld.Part1 = part
		weld.Parent = part
	end
	model:SetAttribute("PetOwner", player.UserId)
	model:SetAttribute("PetKind", pet.kind)
	model:SetAttribute("PetTier", select(2, Config.PetTierOf(pet))) -- 2 = Rainbow: PetShine.client.luau turns its colour
	model:SetAttribute("PetScale", pet.evolved and 1.6 or 1)
	model:SetAttribute("PetStarlit", pet.starlit == true) -- the faint star shimmer (PetShine.client.luau)
	model:SetAttribute("PetSlot", slot) -- 1 = lead; where it walks (PetFollow.client.luau)
	CollectionService:AddTag(model, "PetFollower")
	model.Parent = workspace
	return model
end

local function refreshFollower(player)
	for _, f in followers[player] or {} do
		f.model:Destroy()
	end
	followers[player] = nil
	local list = {}
	for slot, pet in PetService.Team(player) do
		table.insert(list, { pet = pet, model = placeFollower(player, pet, slot) })
	end
	if #list > 0 then
		followers[player] = list
	end
	player:SetAttribute("PetTeamSize", #list) -- (the Auto Collect pass works through the pets, ItemService and LootService)
end

-------------------------------------------------------------------------------
-- actions
-------------------------------------------------------------------------------
local function newPet(kind, fields)
	local pet = { id = HttpService:GenerateGUID(false):sub(1, 12), kind = kind, level = 1, xp = 0, evolved = false }
	for k, v in fields or {} do
		pet[k] = v
	end
	return pet
end

-- puts a new pet in the bag (hatched or bought with Dust): the Pet Index pays for a new kind, a free team place
-- takes it at once. Returns the pet and what the Index paid.
local function addPet(player, profile, kind, fields)
	local pet = newPet(kind, fields)
	local index = indexOf(profile)
	local isNew = not index[kind]
	table.insert(profile.Pets, pet)
	index[kind] = true
	local indexGold, indexGems = 0, 0
	if isNew then
		-- a new kind for the Pet Index: a one-off reward, and maybe a milestone
		local rarity = Config.Pets[kind].Rarity
		indexGold, indexGems = Config.PetIndexGold[rarity] or 0, Config.PetIndexGems[rarity] or 0
		local found = 0
		for _ in index do
			found += 1
		end
		for _, m in Config.PetIndexMilestones do
			if found == m.At then
				indexGold += m.Gold or 0
				indexGems += m.Gems or 0
			end
		end
		profile.Gold += indexGold
		DataService.AddGems(player, indexGems)
	end
	local ids = teamIds(profile, PetService.SlotsOf(player))
	if #ids < PetService.SlotsOf(player) then
		-- a free place in the team: it joins straight away
		table.insert(ids, pet.id)
		setTeam(profile, ids)
		refreshFollower(player)
		PetService.OnPetChanged(player)
	end
	DataService.Publish(player)
	send(player)
	task.spawn(DataService.Save, player)
	return pet, indexGold, indexGems
end

-- players whose country restricts paid random items (Roblox PolicyService) hatch with gold only. Unknown = restricted.
local function paidRandomRestricted(player)
	local value = player:GetAttribute("PaidRandomRestricted")
	return value ~= false
end

local function checkPolicy(player)
	local ok, info = pcall(function()
		return game:GetService("PolicyService"):GetPolicyInfoForPlayerAsync(player)
	end)
	player:SetAttribute("PaidRandomRestricted", not (ok and type(info) == "table" and info.ArePaidRandomItemsRestricted == false))
end

local function publishPity(player, profile)
	for _, egg in Config.Eggs do
		player:SetAttribute("PetPity_" .. egg.Id, (profile.PetPity or {})[egg.Id] or 0)
	end
end

-- can this player pay count eggs of this kind? pay = "Gems" or nil (gold)
local function canPay(player, profile, egg, pay, count)
	if pay == "Gems" then
		if not egg.GemPrice then
			return false, "This egg has no gem price"
		end
		if paidRandomRestricted(player) then
			return false, "Gem hatching isn't available in your country. Gold hatching works the same"
		end
		if (profile.Gems or 0) < egg.GemPrice * count then
			return false, "Not enough gems (need " .. egg.GemPrice * count .. ")"
		end
	elseif profile.Gold < egg.Price * count then
		return false, "Not enough gold (need " .. egg.Price * count .. ")"
	end
	return true
end

local function hatch(player, eggId, pay)
	local profile = DataService.Get(player)
	local egg = Config.FindById(Config.Eggs, eggId)
	if not profile or not egg then
		return false, "Unknown egg"
	end
	profile.Pets = profile.Pets or {}
	if #profile.Pets >= Config.PetBagSize then
		return false, "Pet bag full (" .. Config.PetBagSize .. "). Fuse or recycle a pet first"
	end
	local ok, why = canPay(player, profile, egg, pay, 1)
	if not ok then
		return false, why
	end
	if pay == "Gems" then
		profile.Gems -= egg.GemPrice
	else
		profile.Gold -= egg.Price
	end
	-- pity: the hatch that reaches PityAt rolls only the Legendary-or-better pets (the screen shows those odds then)
	profile.PetPity = profile.PetPity or {}
	local count = profile.PetPity[eggId] or 0
	local pity = egg.PityAt ~= nil and count + 1 >= egg.PityAt
	local odds = Config.EggOdds(egg, pity)
	local roll = rng:NextNumber() * 100
	local kind, chance = nil, 0
	for _, c in odds do
		if c[2] > 0 then
			kind, chance = c[1], c[2]
			roll -= c[2]
			if roll <= 0 then
				break
			end
		end
	end
	local info = Config.Pets[kind]
	profile.PetPity[eggId] = info.Rarity >= Config.EggPityRarity and 0 or count + 1
	publishPity(player, profile)
	-- the Collection Book's ultra-rare form: the same exact chance on every hatch (Config.StarlitChance)
	local starlit = rng:NextNumber() < Config.StarlitChance
	local pet, indexGold, indexGems = addPet(player, profile, kind, starlit and { starlit = true } or nil)
	if starlit then
		Remotes.Notify:FireAllClients(string.format("%s hatched a STARLIT %s! (1 in %d)", player.DisplayName, info.Name,
			math.floor(1 / Config.StarlitChance + 0.5)), Color3.fromRGB(170, 200, 255))
	elseif info.Rarity >= 5 then
		-- a big moment for the whole server
		Remotes.Notify:FireAllClients(string.format("%s hatched a %s %s! (%s)", player.DisplayName,
			Items.Rarities[info.Rarity].Name, info.Name, pity and "pity" or string.format("%.2f%% chance", chance)),
			Items.Rarities[info.Rarity].Color)
	end
	-- (a copy for the hatch screen, with what the Pet Index paid and the odds it was rolled at)
	local shown = table.clone(pet)
	shown.indexGold, shown.indexGems, shown.chance, shown.pity = indexGold, indexGems, chance, pity
	return true, shown
end

-- action: nil = join the team (when it is full, it takes the last place), "Lead" = becomes the lead,
-- "Off" = leaves the team
local function equip(player, id, action)
	local profile = DataService.Get(player)
	if not profile or not findPet(profile, id) then
		return false, "Pet not found"
	end
	local slots = PetService.SlotsOf(player)
	local ids = teamIds(profile, slots)
	local at = table.find(ids, id)
	if action == "Off" then
		if at then
			table.remove(ids, at)
		end
	elseif action == "Lead" then
		if at then
			table.remove(ids, at)
		end
		table.insert(ids, 1, id)
		while #ids > slots do
			table.remove(ids)
		end
	elseif not at then
		if #ids >= slots then
			table.remove(ids)
		end
		table.insert(ids, id)
	end
	setTeam(profile, ids)
	refreshFollower(player)
	PetService.OnPetChanged(player)
	send(player)
	return true
end

local function evolve(player, id)
	local profile = DataService.Get(player)
	local pet = profile and findPet(profile, id)
	if not pet then
		return false, "Pet not found"
	end
	if pet.evolved then
		return false, "Already evolved"
	end
	if (pet.level or 1) < Config.PetMaxLevel then
		return false, "Needs level " .. Config.PetMaxLevel
	end
	if profile.Gold < Config.PetEvolveGold then
		return false, "Evolving costs " .. Config.PetEvolveGold .. " gold"
	end
	profile.Gold -= Config.PetEvolveGold
	pet.evolved = true
	DataService.Publish(player)
	if table.find(teamIds(profile, PetService.SlotsOf(player)), id) then
		refreshFollower(player)
		PetService.OnPetChanged(player)
	end
	send(player)
	return true
end

-- recycle a spare pet into Pet Dust (Config.PetDustOf). It used to pay gold; Dust is worth more to a player
-- because it buys the pet they want.
local function release(player, id)
	local profile = DataService.Get(player)
	local pet, index = nil, nil
	if profile then
		pet, index = findPet(profile, id)
	end
	if not pet then
		return false, "Pet not found"
	end
	if table.find(teamIds(profile, PetService.SlotsOf(player)), id) then
		return false, "Take it out of your team first"
	end
	table.remove(profile.Pets, index)
	local dust = Config.PetDustOf(pet)
	profile.PetDust = (profile.PetDust or 0) + dust
	send(player)
	task.spawn(DataService.Save, player)
	return true, dust
end

-------------------------------------------------------------------------------
-- fusing: five of the same pet and tier make one of the next tier. Always works.
-------------------------------------------------------------------------------
-- fuses one set of five (kind, tier) in the profile. Returns the new pet, or nil when there are not five.
-- The five are picked team first, then evolved, then highest level: the new pet keeps the best of them and
-- takes the team place of the best-placed one, so a fuse never makes the team weaker.
local function fuseOnce(profile, slots, kind, tier)
	if not Config.Pets[kind] or not Config.PetTiers[tier + 1] then
		return nil
	end
	local ids = teamIds(profile, slots)
	local group = {}
	for _, pet in profile.Pets or {} do
		-- (Starlit pets never go into a fuse: each one stays a rare collectible)
		if pet.kind == kind and select(2, Config.PetTierOf(pet)) == tier and not pet.starlit then
			table.insert(group, pet)
		end
	end
	if #group < Config.PetFuseCount then
		return nil
	end
	table.sort(group, function(a, b)
		local ta, tb = table.find(ids, a.id) or 99, table.find(ids, b.id) or 99
		if ta ~= tb then
			return ta < tb
		end
		if (a.evolved == true) ~= (b.evolved == true) then
			return a.evolved == true
		end
		if (a.level or 1) ~= (b.level or 1) then
			return (a.level or 1) > (b.level or 1)
		end
		return (a.xp or 0) > (b.xp or 0)
	end)
	local used = {}
	local evolved = false
	for n = 1, Config.PetFuseCount do
		used[group[n].id] = true
		evolved = evolved or group[n].evolved == true
	end
	local best = group[1]
	local fused = newPet(kind, { level = best.level or 1, xp = best.xp or 0, evolved = evolved, tier = tier + 1 })
	for i = #profile.Pets, 1, -1 do
		if used[profile.Pets[i].id] then
			table.remove(profile.Pets, i)
		end
	end
	table.insert(profile.Pets, fused)
	local team, placed = {}, false
	for _, id in ids do
		if not used[id] then
			table.insert(team, id)
		elseif not placed then
			table.insert(team, fused.id)
			placed = true
		end
	end
	setTeam(profile, team)
	return fused
end

local function afterFuse(player)
	refreshFollower(player)
	PetService.OnPetChanged(player)
	DataService.Publish(player)
	send(player)
	task.spawn(DataService.Save, player)
end

local function fuse(player, kind, tier)
	local profile = DataService.Get(player)
	tier = tonumber(tier) or 0
	if not profile or type(kind) ~= "string" or not Config.Pets[kind] or tier ~= math.floor(tier) or tier < 0 then
		return false, "Pet not found"
	end
	if not Config.PetTiers[tier + 1] then
		return false, "Rainbow is the top"
	end
	local fused = fuseOnce(profile, PetService.SlotsOf(player), kind, tier)
	if not fused then
		return false, "Needs " .. Config.PetFuseCount .. " of the same pet"
	end
	afterFuse(player)
	return true, fused
end

-- Fuse all: every set of five, Goldens made on the way count for Rainbows. Returns the new pets, best first.
local function fuseAll(player)
	local profile = DataService.Get(player)
	if not profile then
		return false, "Pet not found"
	end
	local slots = PetService.SlotsOf(player)
	local made = {}
	for tier = 0, #Config.PetTiers - 1 do
		for kind in Config.Pets do
			while true do
				local fused = fuseOnce(profile, slots, kind, tier)
				if not fused then
					break
				end
				table.insert(made, fused)
			end
		end
	end
	if #made == 0 then
		return false, "No set of " .. Config.PetFuseCount .. " yet"
	end
	-- (a Golden fused again into a Rainbow is gone: list only the pets that are still in the bag)
	local kept = {}
	for _, pet in made do
		if findPet(profile, pet.id) then
			table.insert(kept, pet)
		end
	end
	table.sort(kept, function(a, b)
		if (a.tier or 0) ~= (b.tier or 0) then
			return (a.tier or 0) > (b.tier or 0)
		end
		return Config.Pets[a.kind].Rarity > Config.Pets[b.kind].Rarity
	end)
	afterFuse(player)
	return true, kept
end

-------------------------------------------------------------------------------
-- the Dust shop in the Pet Index: a pet of your choice, at a fixed price
-------------------------------------------------------------------------------
local function buyWithDust(player, kind)
	local profile = DataService.Get(player)
	if not profile or type(kind) ~= "string" or not Config.Pets[kind] or not Config.PetDustPrice[kind] then
		return false, "Pet not found"
	end
	profile.Pets = profile.Pets or {}
	if Config.PetDustFoundOnly and not indexOf(profile)[kind] then
		return false, "Hatch one first to unlock it in your Pet Index"
	end
	if #profile.Pets >= Config.PetBagSize then
		return false, "Pet bag full (" .. Config.PetBagSize .. "). Fuse or recycle a pet first"
	end
	local price = Config.PetDustPrice[kind]
	if (profile.PetDust or 0) < price then
		return false, "Needs " .. price .. " Pet Dust"
	end
	profile.PetDust -= price
	local pet, indexGold, indexGems = addPet(player, profile, kind)
	local shown = table.clone(pet)
	shown.indexGold, shown.indexGems = indexGold, indexGems
	return true, shown
end

-- for the developer panel (DevService): Dust, and n copies of one pet to try fusing
function PetService.AddDust(player, amount)
	local profile = DataService.Get(player)
	if profile then
		profile.PetDust = (profile.PetDust or 0) + amount
		send(player)
	end
end
function PetService.Give(player, kind, n)
	local profile = DataService.Get(player)
	if not profile or not Config.Pets[kind] then
		return false, "Pet not found"
	end
	profile.Pets = profile.Pets or {}
	if #profile.Pets + n > Config.PetBagSize then
		return false, "Pet bag full"
	end
	for _ = 1, n do
		addPet(player, profile, kind)
	end
	return true
end

-- every pet of the team learns from every enemy defeated
function PetService.AddXpAll(amount)
	for _, player in Players:GetPlayers() do
		local leveled = false
		local gain = amount * (StoreService.Boosted(player, "PetXp") and 2 or 1) -- the Pet Trainer boost
		for _, pet in PetService.Team(player) do
			if (pet.level or 1) < Config.PetMaxLevel then
				pet.xp = (pet.xp or 0) + gain
				if pet.xp >= Config.PetXpPerLevel * pet.level then
					pet.xp -= Config.PetXpPerLevel * pet.level
					pet.level += 1
					leveled = true
					Remotes.Notify:FireClient(player, Config.Pets[pet.kind].Name .. " is now level " .. pet.level .. "!",
						Config.Pets[pet.kind].Color)
				end
			end
		end
		if leveled then
			refreshFollower(player)
			PetService.OnPetChanged(player)
			send(player)
		end
	end
end

PetService.Hatch = function(player, eggId, pay)
	return hatch(player, eggId, pay)
end

PetService.Equip = function(player, id, action)
	return equip(player, id, action)
end

function PetService.Start()
	-- count 3 = Hatch x3: three eggs in one tap (research report: automate low-value steps). Same price each, same
	-- odds (pity counts each one). pay = "Gems" pays with gems (Config.Eggs GemPrice). Returns the three, rarest first.
	Remotes.HatchEgg.OnServerInvoke = function(player, eggId, count, pay)
		pay = pay == "Gems" and "Gems" or nil
		if count ~= 3 then
			return hatch(player, eggId, pay)
		end
		local profile = DataService.Get(player)
		local egg = Config.FindById(Config.Eggs, eggId)
		if not profile or not egg then
			return false, "Unknown egg"
		end
		if #(profile.Pets or {}) + 3 > Config.PetBagSize then
			return false, "Not enough room in the pet bag for 3 (" .. Config.PetBagSize .. " max)"
		end
		local ok, why = canPay(player, profile, egg, pay, 3)
		if not ok then
			return false, why
		end
		local hatched = {}
		for _ = 1, 3 do
			local done, pet = hatch(player, eggId, pay)
			if done then
				table.insert(hatched, pet)
			end
		end
		table.sort(hatched, function(a, b)
			return Config.Pets[a.kind].Rarity > Config.Pets[b.kind].Rarity
		end)
		return #hatched > 0, hatched
	end
	Players.PlayerAdded:Connect(checkPolicy)
	for _, p in Players:GetPlayers() do
		task.spawn(checkPolicy, p)
	end
	table.insert(DataService.OnLoaded, function(player)
		local profile = DataService.Get(player)
		if profile then
			publishPity(player, profile)
		end
	end)
	Remotes.EquipPet.OnServerInvoke = equip
	Remotes.EvolvePet.OnServerInvoke = evolve
	Remotes.ReleasePet.OnServerInvoke = release
	Remotes.FusePet.OnServerInvoke = fuse
	Remotes.FuseAllPets.OnServerInvoke = fuseAll
	Remotes.BuyPetWithDust.OnServerInvoke = buyWithDust
	Remotes.GetPets.OnServerInvoke = function(player)
		local profile = DataService.Get(player)
		if not profile then
			return {}, nil, {}, {}, 1, 0
		end
		return profile.Pets or {}, profile.EquippedPet, teamIds(profile, PetService.SlotsOf(player)), indexOf(profile),
			PetService.SlotsOf(player), profile.PetDust or 0
	end
	table.insert(DataService.OnLoaded, function(player)
		-- what the equipped pet dug up while its owner was away (Config.ComeBack)
		local profile = DataService.Get(player)
		local pet = PetService.EquippedPet(player)
		local cb = Config.ComeBack
		if profile and pet and Config.Pets[pet.kind] and (profile.LastSeen or 0) > 0 then
			local hours = math.min((os.time() - profile.LastSeen) / 3600, cb.AwayMaxHours)
			if hours * 60 >= cb.AwayMinMinutes then
				local info = Config.Pets[pet.kind]
				local gold = math.floor(hours * (cb.AwayGoldPerHour[info.Rarity] or cb.AwayGoldPerHour[1])
					* (1 + 0.1 * ((pet.level or 1) - 1)) * (pet.evolved and 2 or 1) * Config.PetTierOf(pet).Bonus + 0.5)
				profile.LastSeen = os.time() -- counted once, also when this server keeps running
				DataService.AddGold(player, gold)
				task.delay(6, function() -- after the loading screen
					if player.Parent then
						Remotes.Notify:FireClient(player, string.format("Welcome back! %s dug up %d gold while you were away",
							info.Name, gold), info.Color)
					end
				end)
			end
		end
		player:GetAttributeChangedSignal("EquippedPetSkin"):Connect(function()
			refreshFollower(player)
		end)
		-- a new team slot may open with a hero level
		local slotsBefore = PetService.SlotsOf(player)
		player:GetAttributeChangedSignal("HeroLevel"):Connect(function()
			local slotsNow = PetService.SlotsOf(player)
			if slotsNow ~= slotsBefore then
				if slotsNow > slotsBefore then
					Remotes.Notify:FireClient(player, "Pet team slot " .. slotsNow .. " unlocked! Equip another pet",
						Color3.fromRGB(140, 255, 160))
				end
				slotsBefore = slotsNow
				refreshFollower(player)
				PetService.OnPetChanged(player)
				send(player)
			end
		end)
		refreshFollower(player)
		send(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, f in followers[player] or {} do
			f.model:Destroy()
		end
		followers[player] = nil
	end)
end

return PetService
