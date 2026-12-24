-- Sends only the selected shop model to the requesting player.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Config = require(ReplicatedStorage.Shared.Config)
local GearLooks = require(ReplicatedStorage.Shared.GearLooks)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Store = require(ReplicatedStorage.Shared.Store)
local ArtService = require(script.Parent.ArtService)
local HeroService = require(script.Parent.HeroService)
local PetService = require(script.Parent.PetService)
local StoreService = require(script.Parent.StoreService)

local ShopPreviewService = {}
local V = Vector3.new
local wood = Color3.fromRGB(151, 116, 85)
local cloth = Color3.fromRGB(74, 64, 56)
local lastRequest = {}

local function figurePart(model, name, size, x, y, z, color, rotation)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = CFrame.new(x, y, z) * (rotation or CFrame.identity)
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.Parent = model
	return part
end

local function gearPreview(player, slotId, id, outfitId)
	local model = Instance.new("Model")
	local hero = player:GetAttribute("HeroId") or "Swordmaster"
	model:SetAttribute("HeroId", hero)
	model:SetAttribute("WeaponType", player:GetAttribute("WeaponType"))
	model:SetAttribute("WeaponRarity", player:GetAttribute("WeaponRarity"))
	local anchors = {}
	local function body(name, size, x, y, z, color, rotation)
		table.insert(anchors, figurePart(model, name, size, x, y, z, color, rotation))
	end

	for _, slot in GearLooks.Slots do
		if outfitId or slot.Id == slotId then
			model:SetAttribute("Equipped" .. slot.Field, outfitId and GearLooks.OutfitItem(slot, outfitId) or id)
		end
	end
	if outfitId == "Original" or slotId == "HelmSkins" then
		model:SetAttribute("WornHelmet", player:GetAttribute("WornHelmet"))
	end
	if outfitId == "Original" or slotId == "ArmorSkins" then
		model:SetAttribute("WornArmor", player:GetAttribute("WornArmor"))
	end

	if outfitId or slotId == "ArmorSkins" or slotId == "AmuletSkins" then
		body("UpperTorso", V(2, 1.5, 1), 0, 3.05, 0, cloth)
	end
	if outfitId or slotId == "HelmSkins" then
		local head = figurePart(model, "Head", V(1.16, 1.16, 1.16), 0, 4.39, 0, wood)
		head.Shape = Enum.PartType.Ball
		table.insert(anchors, head)
	end
	if outfitId or slotId == "BootSkins" then
		for _, side in { -1, 1 } do
			local prefix = side < 0 and "Left" or "Right"
			body(prefix .. "Foot", V(0.83, 0.56, 1.07), side * 0.5, 0.28, -0.08, cloth)
			if outfitId then
				body(prefix .. "Leg", V(0.81, 1.66, 0.83), side * 0.5, 1.29, 0, cloth)
			end
		end
	end
	if outfitId or slotId == "Swords" then
		local angle = hero == "Engineer" or hero == "Swordmaster"
		local right = CFrame.Angles(math.rad(hero == "RuneMage" and 84 or angle and 72 or -5), 0, math.rad(-14))
		local left = CFrame.Angles(math.rad(hero == "BeastHunter" and 84 or angle and 67 or 0), 0, math.rad(14))
		body("RightHand", V(0.51, 0.63, 0.52), 1.41, 2.05, -0.29, wood, right)
		-- (the hunter's bow arm is held forward: beside the body the bow hid behind the arm)
		local bow = hero == "BeastHunter" and outfitId ~= nil
		body("LeftHand", V(0.51, 0.63, 0.52), -1.39, bow and 2.53 or 2.03, bow and -1.03 or -0.08, wood, left)
		for _, side in { "Right", "Left" } do   -- (the weapon goes through the wooden fist, not under it: HeroMoves.Grip)
			local grip = Instance.new("Attachment")
			grip.Name = side .. "GripAttachment"
			grip.Parent = model:FindFirstChild(side .. "Hand")
		end
		if outfitId then
			body("RightArm", V(0.65, 1.13, 0.75), 1.35, 2.85, -0.1, cloth, CFrame.Angles(0, 0, math.rad(9)))
			body("LeftArm", V(0.65, 1.13, 0.75), -1.35, bow and 3.04 or 2.85, bow and -0.43 or 0, cloth,
				CFrame.Angles(bow and math.rad(50) or 0, 0, math.rad(-9)))
		end
	end
	HeroService.RenderAppearance(model)
	for _, part in model:GetChildren() do
		part.Anchored = true
		local weld = part:FindFirstChildOfClass("WeldConstraint")
		if weld then
			weld:Destroy()
		end
	end
	if not outfitId then
		-- The piece alone fills the frame. Keep the head and chest only for crowns and pendants.
		local hasPiece = #model:GetChildren() > #anchors
		for _, anchor in anchors do
			if not hasPiece or (slotId ~= "AmuletSkins" and slotId ~= "HelmSkins") then
				anchor:Destroy()
			end
		end
	end
	return model
end

local function skinPreview(player, skin, stage)
	if skin.Outfit then
		return gearPreview(player, nil, nil, skin.Outfit)
	end
	if skin.Target == "Cape" then
		local model = Instance.new("Model")
		figurePart(model, "UpperTorso", V(2, 1.5, 1), 0, 2.4, 0, cloth)
		StoreService.AttachCape(model, skin)
		model:SetAttribute("RearView", true)
		return model
	end
	if skin.Target == "Aura" then
		-- a wooden figure with everything a Mythic hero shows, in this style: ring at the feet, halo, a few sparks
		local model = Instance.new("Model")
		figurePart(model, "Legs", V(1.5, 2, 0.9), 0, 1, 0, cloth)
		figurePart(model, "UpperTorso", V(2, 2, 1), 0, 3, 0, wood)
		figurePart(model, "Head", V(1.2, 1.2, 1.2), 0, 4.6, 0, wood)
		local function bead(x, y, z, size, color)
			local part = figurePart(model, "Bead", V(size, size, size), x, y, z, color,
				skin.Bead == "Block" and CFrame.Angles(math.rad(45), math.rad(45), 0) or nil)
			part.Shape = skin.Bead == "Block" and Enum.PartType.Block or Enum.PartType.Ball
			part.Material = Enum.Material.Neon
		end
		for i = 1, 16 do
			local a = i / 16 * math.pi * 2
			bead(math.cos(a) * 2.1, 0.15, math.sin(a) * 2.1, 0.3, skin.Primary)
		end
		for i = 1, 10 do
			local a = i / 10 * math.pi * 2
			bead(math.cos(a) * 0.8, 5.75, math.sin(a) * 0.8, 0.2, skin.Accent or skin.Primary)
		end
		for i, spot in { V(-1.3, 2.2, 0.3), V(1.4, 3.4, -0.2), V(-0.9, 4.1, -0.4), V(1.1, 1.3, 0.4) } do
			bead(spot.X, spot.Y, spot.Z, 0.14, i % 2 == 0 and skin.Primary or (skin.Accent or skin.Primary))
		end
		return model
	end
	local modelName = Config.TowerIcons[skin.Target]
	-- (a themed tower skin: its own model per level, level 1 unless the full view asks for another, Store.SkinStages)
	local validStage = false
	for _, s in Store.SkinStages(skin) or {} do
		validStage = validStage or s.Id == stage
	end
	stage = validStage and stage or "l1"
	if skin.Theme and modelName and ArtService.Model(modelName .. "_" .. stage .. "_" .. skin.Theme) then
		modelName = modelName .. "_" .. stage .. "_" .. skin.Theme
	end
	if skin.Target == "Pet" then
		local pet = PetService.EquippedPet(player)
		modelName = "pet_" .. string.lower(pet and pet.kind or "babydragon")
	end
	local template = modelName and ArtService.Model(modelName)
	if not template then
		return nil
	end
	local model = template:Clone()
	StoreService.ApplyModelSkin(model, skin)
	return model
end

-- Try on (Lemp 2026-12-15: "a full screen where you can wear it and see it in full"): a copy of the player's own
-- hero, standing still, wearing the look. Only for things a hero wears (gear pieces, outfits, capes); the copy goes
-- to this player alone and is never put in the world, so nobody gets the look for free.
local KEEP_CLASSES = { "BasePart", "Accessory", "Attachment", "Motor6D", "Weld", "WeldConstraint", "SpecialMesh",
	"Decal", "SurfaceAppearance", "WrapLayer", "WrapTarget", "Shirt", "Pants", "ShirtGraphic", "BodyColors",
	"CharacterMesh", "Humanoid", "HumanoidDescription", "Texture" }
local function keep(instance)
	for _, class in KEEP_CLASSES do
		if instance:IsA(class) then
			return true
		end
	end
	return false
end

function ShopPreviewService.Wearable(kind, id)
	local skin = kind == "Skins" and Store.Skins[id]
	if skin then
		return skin.Target == "Cape" or (skin.Outfit ~= nil)
	end
	return GearLooks.BySlot[kind] ~= nil and GearLooks.Find(kind, id) ~= nil
end

local function tryOnPreview(player, kind, id)
	local character = player.Character
	if not character or not character:FindFirstChild("Head") then
		return nil
	end
	local skin = kind == "Skins" and Store.Skins[id]
	local archivable = character.Archivable
	character.Archivable = true
	local ok, copy = pcall(character.Clone, character)
	character.Archivable = archivable
	if not ok or not copy then
		return nil
	end
	for _, item in copy:GetDescendants() do
		if item.Parent and not keep(item) then
			item:Destroy()
		end
	end
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	for _, part in copy:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	-- the owner's looks, with the one being tried swapped in
	local owner = Instance.new("Folder")
	for key, value in player:GetAttributes() do
		owner:SetAttribute(key, value)
	end
	if skin and skin.Outfit then
		for _, slot in GearLooks.Slots do
			owner:SetAttribute("Equipped" .. slot.Field, GearLooks.OutfitItem(slot, skin.Outfit))
		end
	elseif not skin then
		owner:SetAttribute("Equipped" .. GearLooks.BySlot[kind].Field, id)
	end
	HeroService.RenderAppearance(copy, owner)
	owner:Destroy()
	if skin and skin.Target == "Cape" then
		StoreService.AttachCape(copy, skin)
	end
	for _, part in copy:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			local weld = part:FindFirstChildOfClass("WeldConstraint")
			if weld and part.Name ~= "HumanoidRootPart" then
				weld:Destroy()
			end
		end
	end
	local root = copy:FindFirstChild("HumanoidRootPart")
	if root then
		root.Transparency = 1
		copy.PrimaryPart = root
		-- stand it at the origin facing -Z: the viewer's camera starts on that side, so it sees the front
		copy:PivotTo(CFrame.new(0, 3, 0))
	end
	copy:SetAttribute("TryOn", true)
	copy:SetAttribute("RearView", skin ~= nil and skin.Target == "Cape")
	return copy
end

local function preview(player, kind, id, tryOn, stage)
	if type(kind) ~= "string" or type(id) ~= "string" then
		return nil
	end
	local skin = kind == "Skins" and Store.Skins[id]
	local gear = GearLooks.Find(kind, id)
	if not skin and not gear then
		return nil
	end
	if tryOn == true and not ShopPreviewService.Wearable(kind, id) then
		tryOn = false
	end
	local now = os.clock()
	if now - (lastRequest[player] or -1) < 0.15 then
		return nil, "Try again"
	end
	lastRequest[player] = now
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return nil, "Preview is loading"
	end
	local model
	if tryOn == true then
		model = tryOnPreview(player, kind, id)
	end
	model = model or (skin and skinPreview(player, skin, type(stage) == "string" and stage or nil)) or (gear and gearPreview(player, kind, id))
	if not model or #model:GetChildren() == 0 then
		if model then
			model:Destroy()
		end
		local slot = GearLooks.BySlot[kind]
		local original = slot and id == slot.Default
		return nil, original and "No piece equipped in this slot" or "Preview is loading", original
	end

	local transport = gui:FindFirstChild("ShopPreviewModels")
	if not transport then
		transport = Instance.new("Folder")
		transport.Name = "ShopPreviewModels"
		transport.Parent = gui
	end
	transport:ClearAllChildren()
	model.Name = HttpService:GenerateGUID(false)
	model.Parent = transport
	task.delay(15, function()
		if model.Parent then
			model:Destroy()
		end
	end)
	return model.Name
end

function ShopPreviewService.Start()
	Remotes.GetLookPreview.OnServerInvoke = preview
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
end

return ShopPreviewService
