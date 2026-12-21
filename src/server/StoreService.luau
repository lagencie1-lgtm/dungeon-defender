-- Skins (bought with gems, looks only) and the Robux shop: game passes,
-- developer products (gem packs, boosts, starter pack). Every purchase is
-- saved before Roblox is told it went through, so nobody pays for nothing.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Store = require(ReplicatedStorage.Shared.Store)
local GearLooks = require(ReplicatedStorage.Shared.GearLooks)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local SeasonService = require(script.Parent.SeasonService)

local StoreService = {}

local function skinsOf(profile)
	profile.Owned.Skins = profile.Owned.Skins or {}
	profile.Equipped.Skins = profile.Equipped.Skins or {}
	return profile.Owned.Skins, profile.Equipped.Skins
end

local function publish(player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local owned, equipped = skinsOf(profile)
	player:SetAttribute("OwnedSkins", HttpService:JSONEncode(owned))
	player:SetAttribute("EquippedSkins", HttpService:JSONEncode(equipped))
	player:SetAttribute("EquippedCape", equipped.Cape or "")
	player:SetAttribute("EquippedPetSkin", equipped.Pet or "")
	player:SetAttribute("EquippedAura", equipped.Aura or "") -- the Might style (MightLook.client.luau)
	player:SetAttribute("StarterBought", profile.StarterBought == true)
	local boosts = profile.Boosts or {}
	player:SetAttribute("BoostXpUntil", boosts.Xp or 0)
	player:SetAttribute("BoostGoldUntil", boosts.Gold or 0)
	player:SetAttribute("BoostPetXpUntil", boosts.PetXp or 0)
end

-- shows the owned/equipped skins again (after a trade, TradeService)
function StoreService.Refresh(player)
	publish(player)
end

-- the skin a player wears for a target ("Ranger", "Cape"...), or nil
function StoreService.SkinFor(player, target)
	local profile = DataService.Get(player)
	if not profile then
		return nil
	end
	local _, equipped = skinsOf(profile)
	local id = equipped[target]
	return id and Store.Skins[id] or nil
end

-- Recolours a painted model while letting the baked shading show through.
function StoreService.ApplyModelSkin(model, skin)
	if not skin or skin.Theme then   -- (a themed skin is its own painted model: no tint)
		return
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			if part.Material == Enum.Material.Neon then
				part.Color = skin.Accent or skin.Primary
			elseif part.Name == "Body" then
				-- a painted model: a light wash of the skin's colour, so the paint still shows through
				part.Color = Color3.new(1, 1, 1):Lerp(skin.Primary, skin.TintStrength or 0.4)
			elseif part.Name ~= "Base" then
				part.Color = skin.Primary:Lerp(part.Color, 0.25)
			end
		end
	end
end

-------------------------------------------------------------------------------
-- capes
-------------------------------------------------------------------------------
function StoreService.AttachCape(character, skin)
	for _, old in character:GetChildren() do
		if old.Name == "HeroCape" then
			old:Destroy()
		end
	end
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if not skin or not torso then
		return
	end
	local cape = Instance.new("Part")
	cape.Name = "HeroCape"
	cape.Size = Vector3.new(2.2, 3.2, 0.12)
	cape.Color = skin.Primary
	cape.Material = Enum.Material.Fabric
	cape.CanCollide = false
	cape.CanQuery = false
	cape.Massless = true
	cape.CFrame = torso.CFrame * CFrame.new(0, -0.9, 0.62) * CFrame.Angles(math.rad(8), 0, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = torso
	weld.Part1 = cape
	weld.Parent = cape
	cape.Parent = character
	-- a painted cape (skin.Picture, e.g. the raid capes) once its picture is uploaded: on the outside, no stripe
	local Art = require(game:GetService("ReplicatedStorage").Shared.Art)
	local picture = skin.Picture and Art.Image(skin.Picture)
	if picture then
		cape.Color = Color3.new(1, 1, 1)
		local decal = Instance.new("Decal")
		decal.Texture = picture
		decal.Face = Enum.NormalId.Back
		decal.Parent = cape
		return
	end
	if skin.Accent then
		local stripe = cape:Clone()
		stripe.Name = "HeroCape"
		stripe:ClearAllChildren()
		stripe.Size = Vector3.new(2.25, 0.3, 0.14)
		stripe.Color = skin.Accent
		stripe.Material = Enum.Material.Neon
		stripe.CFrame = cape.CFrame * CFrame.new(0, -1.3, 0)
		local w = Instance.new("WeldConstraint")
		w.Part0 = torso
		w.Part1 = stripe
		w.Parent = stripe
		stripe.Parent = character
	end
end

local function giveCape(player, character)
	StoreService.AttachCape(character, StoreService.SkinFor(player, "Cape"))
end

-------------------------------------------------------------------------------
-- skins bought with gems
-------------------------------------------------------------------------------
local function wearSkin(profile, id, skin)
	if skin.Outfit then
		-- (only the pieces the player owns: an outfit is worn only once it is owned, and then all five are)
		for _, slot in GearLooks.Slots do
			local look = GearLooks.OutfitItem(slot, skin.Outfit)
			if (profile.Owned[slot.Id] or {})[look] == true then
				profile.Equipped[slot.Field] = look
			end
		end
	else
		local _, equipped = skinsOf(profile)
		equipped[skin.Target] = id
	end
end

-- withTokens: a themed tower skin paid with theme tokens from map wins (the free path) instead of gems
local function buySkin(player, id, withTokens)
	local profile = DataService.Get(player)
	local skin = Store.Skins[id]
	if not profile or not skin then
		return false, "Unknown skin"
	end
	local owned = skinsOf(profile)
	if owned[id] then
		return false, "You already own this"
	end
	if skin.NotForSale then
		return false, "This skin comes from a pack or pass"
	end
	if withTokens == true then
		local need = skin.TokenPrice
		local have = tonumber(profile.ThemeTokens) or 0
		if not need then
			return false, "This skin is for gems only"
		end
		if have < need then
			return false, "Not enough theme tokens (need " .. need .. "). Win maps to earn them"
		end
		profile.ThemeTokens = have - need
	elseif skin.Robux then
		return false, "Pay with Robux, or win maps for theme tokens"
	else
		local price = Store.PriceOf(id)
		if profile.Gems < price then
			return false, "Not enough gems (need " .. price .. ")"
		end
		profile.Gems -= price
	end
	owned[id] = true
	wearSkin(profile, id, skin)
	DataService.Publish(player)
	publish(player)
	if skin.Target == "Cape" and player.Character then
		giveCape(player, player.Character)
	end
	task.spawn(DataService.Save, player)
	return true
end

-- id = a skin to wear, or "None:<target>" to take it off
local function equipSkin(player, id)
	local profile = DataService.Get(player)
	if not profile or type(id) ~= "string" then
		return false, "Still loading"
	end
	local owned, equipped = skinsOf(profile)
	local target = id:match("^None:(.+)$")
	if target then
		equipped[target] = nil
	else
		local skin = Store.Skins[id]
		if not skin or not owned[id] then
			return false, "You don't own this skin"
		end
		wearSkin(profile, id, skin)
		if skin.Outfit then
			DataService.Publish(player)
		end
		target = skin.Target
	end
	publish(player)
	if target == "Cape" and player.Character then
		giveCape(player, player.Character)
	end
	return true
end

-------------------------------------------------------------------------------
-- Robux: game passes
-------------------------------------------------------------------------------
local function passKeyById(id)
	for key, pass in Store.GamePasses do
		if pass.Id ~= 0 and pass.Id == id then
			return key
		end
	end
	return nil
end

local function grantPass(player, key)
	player:SetAttribute("Pass" .. key, true)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	if key == "VIP" then
		skinsOf(profile).CapeVIP = true
	end
	publish(player)
end

local function checkPasses(player)
	local profile = DataService.Get(player)
	if profile and profile.DevPassesOff then
		return -- the developer is looking at the shop as a new player (see SetPassesOff)
	end
	for key, pass in Store.GamePasses do
		if pass.Id ~= 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id)
			end)
			if ok and owns then
				grantPass(player, key)
			end
		end
	end
end

-- Roblox counts the account that made a game pass as owning it, so on Lemp's own account every pass showed
-- "Owned" (2026-12-15: "everything here is unlocked from start"). Real players don't get them. The developer
-- panel switch turns the passes off for the developer, to see and play the game as a new player; it is saved, so
-- it stays off after rejoining, until switched back on.
function StoreService.SetPassesOff(player, off)
	local profile = DataService.Get(player)
	if not profile then
		return false
	end
	profile.DevPassesOff = off or nil
	if off then
		for key in Store.GamePasses do
			player:SetAttribute("Pass" .. key, nil)
		end
	else
		checkPasses(player)
	end
	publish(player)
	return true
end

function StoreService.HasPass(player, key)
	return player:GetAttribute("Pass" .. key) == true
end

-------------------------------------------------------------------------------
-- Robux: developer products
-------------------------------------------------------------------------------
local function productById(id)
	for key, product in Store.Products do
		if product.Id ~= 0 and product.Id == id then
			return key, product
		end
	end
	return nil, nil
end

local function processReceipt(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local profile = player and DataService.Get(player)
	if not profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox will try again later
	end
	profile.Receipts = profile.Receipts or {}
	if profile.Receipts[receipt.PurchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- already given
	end
	local key, product = productById(receipt.ProductId)
	if not product then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if product.Gems then
		profile.Gems += product.Gems
	end
	if product.Boost then
		profile.Boosts = profile.Boosts or {}
		local now = os.time()
		profile.Boosts[product.Boost] = math.max(profile.Boosts[product.Boost] or 0, now) + product.Minutes * 60
	end
	if product.Look then
		DataService.GrantSetLook(player, product.Look.Kind, product.Look.Id) -- one set piece, worn straight away
	end
	if product.GearSet then
		DataService.GrantSetLook(player, nil, product.GearSet) -- the full set: all five pieces and its looks
	end
	if product.Skin then
		skinsOf(profile)[product.Skin] = true
		-- a themed tower skin bought with Robux goes on straight away
		local skin = Store.Skins[product.Skin]
		if skin and skin.Theme then
			wearSkin(profile, product.Skin, skin)
		end
	end
	if product.SeasonPass then
		SeasonService.UnlockPaid(profile, player)
	end
	if key == "StarterPack" then
		profile.StarterBought = true
	end
	profile.Receipts[receipt.PurchaseId] = true
	DataService.Publish(player)
	publish(player)
	-- save first: only tell Roblox it worked once it's stored
	local saved = DataService.SaveNow(player)
	if not saved and not player:GetAttribute("SavesOff") then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	Remotes.Notify:FireClient(player, "Thank you! " .. product.Name .. " added", Color3.fromRGB(120, 255, 160))
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

StoreService.ProcessReceipt = processReceipt -- (the autotest sends test receipts through it)

-- true while a 2x boost is running
function StoreService.Boosted(player, kind)
	return (player:GetAttribute("Boost" .. kind .. "Until") or 0) > os.time()
end

function StoreService.Start()
	Remotes.BuySkin.OnServerInvoke = buySkin
	Remotes.EquipSkin.OnServerInvoke = equipSkin
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local key = passKeyById(passId)
		if purchased and key then
			grantPass(player, key)
			Remotes.Notify:FireClient(player, "Thank you! " .. Store.GamePasses[key].Name .. " is yours", Color3.fromRGB(120, 255, 160))
		end
	end)
	table.insert(DataService.OnLoaded, function(player, profile)
		-- free skins for everyone
		local owned = skinsOf(profile)
		for id, skin in Store.Skins do
			if skin.Free then
				owned[id] = true
			end
		end
		publish(player)
		checkPasses(player)
		if player.Character then
			giveCape(player, player.Character)
		end
	end)
	local function onPlayer(player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("UpperTorso", 5)
			giveCape(player, character)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return StoreService
