-- Only in the test build: uses hero abilities, switches heroes, spends stat
-- points and works the backpack, printing [AUTOTEST-CLIENT] lines.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GearLooks = require(ReplicatedStorage.Shared.GearLooks)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Store = require(ReplicatedStorage.Shared.Store)
local GameState = ReplicatedStorage:WaitForChild("GameState")

local UI_TOUR = false -- true: shoot the HUD and panels; false: the map look tours
local player = game:GetService("Players").LocalPlayer

local function log(...)
	print("[AUTOTEST-CLIENT]", ...)
end

task.wait(8)
log("client started, state", GameState:GetAttribute("State"))

local function waitFor(predicate)
	for _ = 1, 120 do
		local result = predicate()
		if result then
			return result
		end
		task.wait(0.1)
	end
	return nil
end

local function verifyGearLooks()
	assert(waitFor(function() return player:GetAttribute("TestRewardReady") end), "test reward did not replicate")
	task.wait()
	local before = {}
	for _, attr in { "Gems", "WeaponType", "WeaponRarity", "WornArmor", "WornHelmet", "GearPower", "GearCommand" } do
		before[attr] = player:GetAttribute(attr)
	end
	local equippedLooks = {}
	for index, slot in GearLooks.Slots do
		assert(not Remotes.EquipItem:InvokeServer(slot.Id, "Unknown"), "equipped an unknown look")
		local chosen = GearLooks.Items[slot.Id][index % 4 + 2]
		assert(Remotes.EquipItem:InvokeServer(slot.Id, chosen.Id))
		equippedLooks[slot.Id] = chosen
		assert(waitFor(function()
			return player:GetAttribute("Equipped" .. slot.Field) == chosen.Id
		end), "missing selection for " .. slot.Name)
	end
	for attr, value in before do
		assert(player:GetAttribute(attr) == value, "gear look changed " .. attr)
	end
	local function partCount(name)
		local count = 0
		for _, part in player.Character:GetChildren() do
			if part.Name == name then
				count += 1
				assert(part.Massless and not part.CanCollide and not part.CanQuery and not part.CanTouch, name .. " affects physics")
			end
		end
		return count
	end
	local function hasAccent(limb, expected)
		for _, part in player.Character:GetChildren() do
			local weld = part:FindFirstChildOfClass("WeldConstraint")
			if part.Name == "HeroWeapon" and weld and weld.Part0 and weld.Part0.Name == limb and part.Color == expected then
				return true
			end
		end
		return false
	end
	assert(waitFor(function()
		return hasAccent("RightHand", equippedLooks.Swords.Color)
			and hasAccent("UpperTorso", equippedLooks.ArmorSkins.Color)
			and hasAccent("Head", equippedLooks.HelmSkins.Color)
	end), "weapon, armor or helm accent missing")
	-- (2026-12-17) a set's own Tripo boot is 1-2 parts a foot and its amulet 1-2 parts; the block boots are 3 a foot
	-- and the block amulet 2. The amulet's cord (2026-12-25) runs round the neck in 12 to 18 thin rods. Twice that means
	-- the old pieces were not cleared.
	local function onFoot(side)
		local count = 0
		for _, part in player.Character:GetChildren() do
			local weld = part:FindFirstChildOfClass("WeldConstraint")
			if part.Name == "HeroBoot" and weld and weld.Part0 and weld.Part0.Name == side .. "Foot" then
				count += 1
			end
		end
		return count
	end
	assert(waitFor(function()
		local left, right, amulets, rods = onFoot("Left"), onFoot("Right"), partCount("HeroAmulet"), 0
		for _, part in player.Character:GetChildren() do
			if part.Name == "HeroAmulet" and part:IsA("Part") and part.Shape == Enum.PartType.Cylinder then
				rods += 1
			end
		end
		amulets -= rods
		partCount("HeroBoot")   -- (the physics check)
		return left >= 1 and left <= 3 and left == right and amulets >= 1 and amulets <= 2
			and rods >= 8 and rods <= 20
	end), "missing or duplicated accessory pieces")
	for _, slot in GearLooks.Slots do
		assert(Remotes.EquipItem:InvokeServer(slot.Id, slot.Default))
	end
	assert(waitFor(function()
		return partCount("HeroBoot") == 0 and partCount("HeroAmulet") == 0
	end), "accessories stayed visible after restoring Default")
end

-- every sound loaded on this device (client/SoundBank: batches, retries; the iPad-silence check)
local soundOk, soundError = pcall(function()
	local SoundBank = require(player:WaitForChild("PlayerScripts"):WaitForChild("Client"):WaitForChild("SoundBank"))
	local report = SoundBank.CheckAll()
	log("sounds:", SoundBank.Summary(report))
	assert(#report.failed == 0, #report.failed .. " sound files did not load")
	local names = 0
	for _ in require(ReplicatedStorage.Shared.Config).Sounds do
		names += 1
	end
	assert(report.files >= 1 and report.files <= names, "the sound check missed the sound list")
	assert(waitFor(function() return player:GetAttribute("SoundCheck") end) == "ok", "SoundCheck.client did not report")
end)
log("sound check", soundOk and "OK" or ("FAILED: " .. tostring(soundError)))

-- set pieces are sold (the server test left Lanternwood unowned and 1,000 gems): not wearable before buying,
-- boots only with the full set, not enough gems for the armor, the helm bought with gems and worn
local soldOk, soldError = pcall(function()
	assert(waitFor(function() return player:GetAttribute("TestRewardReady") end), "test reward did not replicate")
	local gems = player:GetAttribute("Gems")
	assert(not Remotes.EquipItem:InvokeServer("ArmorSkins", "Lanternwood"), "wore an armor look nobody bought")
	assert(not Remotes.EquipSkin:InvokeServer("LanternwoodOutfit"), "wore a set outfit nobody bought")
	assert(not Remotes.BuyItem:InvokeServer("BootSkins", "Lanternwood"), "sold boots on their own")
	local helm, armor = GearLooks.Find("HelmSkins", "Lanternwood"), GearLooks.Find("ArmorSkins", "Lanternwood")
	assert(gems >= helm.Price and gems < armor.Price, "test gems should buy the helm but not the armor: " .. gems)
	assert(not Remotes.BuyItem:InvokeServer("ArmorSkins", "Lanternwood"), "bought the armor without enough gems")
	assert(player:GetAttribute("Gems") == gems, "a refused buy spent gems")
	assert(Remotes.BuyItem:InvokeServer("HelmSkins", "Lanternwood"), "could not buy the helm with gems")
	assert(waitFor(function()
		return player:GetAttribute("Gems") == gems - helm.Price and player:GetAttribute("EquippedHelmSkin") == "Lanternwood"
	end), "the helm was not paid or not worn")
	assert(not Remotes.BuyItem:InvokeServer("HelmSkins", "Lanternwood"), "bought the same helm twice")
	assert(Remotes.EquipItem:InvokeServer("HelmSkins", "Default"))
end)
log("set pieces sold", soldOk and "OK" or ("FAILED: " .. tostring(soldError)))

local looksOk, looksError = pcall(verifyGearLooks)
log("gear looks", looksOk and "OK" or ("FAILED: " .. tostring(looksError)))

local matchingOk, matchingError = pcall(function()
	assert(Remotes.EquipSkin:InvokeServer("BrambleguardRanger"))
	assert(Remotes.EquipSkin:InvokeServer("RimewardenPet"))
	assert(Remotes.EquipSkin:InvokeServer("None:Pet"))
	assert(Remotes.EquipSkin:InvokeServer("RiftkeeperPet"))
end)
log("matching looks", matchingOk and "OK" or ("FAILED: " .. tostring(matchingError)))

-- (2026-12-16, the 48 gear-set Robux products) every set piece and full set has its product, and the Wardrobe and
-- Shop > Skins > Outfits show Robux prices, not "Robux: soon"
local robuxOk, robuxError = pcall(function()
	local Store = require(ReplicatedStorage.Shared.Store)
	local GearLooks = require(ReplicatedStorage.Shared.GearLooks)
	local missing = {}
	for _, set in GearLooks.Sets do
		if (Store.Products["Set" .. set.Id] or {}).Id == 0 then
			table.insert(missing, "Set" .. set.Id)
		end
		for _, slot in GearLooks.Slots do
			local item = GearLooks.Find(slot.Id, set.Id)
			if item and item.Product and ((Store.Products[item.Product] or {}).Id or 0) == 0 then
				table.insert(missing, item.Product)
			end
		end
	end
	assert(#missing == 0, #missing .. " set products without an id: " .. table.concat(missing, ", "))
	local gui = player.PlayerGui
	local function texts(root)
		local soon, priced, sample = 0, 0, nil
		for _, d in root:GetDescendants() do
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Visible then
				if d.Text == "Robux: soon" then
					soon += 1
				elseif d.Text:match("R%$ %d+") then
					priced += 1
					sample = sample or d.Text
				end
			end
		end
		return soon, priced, sample
	end
	gui.SideMenu.Root.Dock.Looks.Press:Fire()
	local looks = gui:WaitForChild("LooksHud").Root.Looks
	task.wait(1)
	local soon, priced, sample = texts(looks)
	log("robux labels wardrobe", "soon", soon, "priced", priced, sample)
	looks.Visible = false
	local shop = gui.RealmGuardiansHud:FindFirstChild("Shop", true)
	gui.SideMenu.Root.Dock.Shop.Press:Fire()
	shop:FindFirstChild("Skins", true).Press:Fire()
	task.wait(1)
	local soon2, priced2, sample2 = texts(shop)
	log("robux labels outfits", "soon", soon2, "priced", priced2, sample2)
	shop.Visible = false
	assert(soon == 0 and soon2 == 0, "a set look still says Robux: soon")
end)
log("gear robux", robuxOk and "OK" or ("FAILED: " .. tostring(robuxError)))

local previewOk, previewError = pcall(function()
	local gui = player.PlayerGui
	local shop = assert(waitFor(function()
		local hud = gui:FindFirstChild("RealmGuardiansHud")
		return hud and hud:FindFirstChild("Shop", true)
	end), "Shop was not built")
	gui.SideMenu.Root.Dock.Shop.Press:Fire()
	shop:FindFirstChild("Skins", true).Press:Fire()
	local viewport = shop.LookDisplay.SkinPreview
	local figure = assert(waitFor(function()
		return viewport:FindFirstChildOfClass("Model")
	end), "Outfits did not show a 3D preview")
	assert(shop.Visible and viewport.Visible and viewport.CurrentCamera, "preview is not visible")
	local screen = workspace.CurrentCamera.ViewportSize
	assert(shop.AbsoluteSize.X <= screen.X and shop.AbsoluteSize.Y <= screen.Y, "shop preview layout exceeds the screen")
	assert(figure:FindFirstChild("HeroBoot") and figure:FindFirstChild("HeroAmulet")
		and figure:FindFirstChild("HeroWeapon"), "outfit preview is missing gear")
	-- Try on: the outfit on the player's own hero, full screen (Lemp 2026-12-15)
	local fullView = assert(shop.LookDisplay:FindFirstChild("FullView"), "no Try on button")
	assert(fullView.Visible and fullView.Text == "Try on", "outfit button says " .. fullView.Text)
	fullView.Press:Fire()
	local viewer = assert(gui:FindFirstChild("LookViewer" .. shop.Name), "no full view").LookViewer
	local worn = assert(waitFor(function()
		local m = viewer.BigPreview:FindFirstChildOfClass("Model")
		return m and m:GetAttribute("TryOn") and m
	end), "Try on did not show the player's hero")
	assert(worn:FindFirstChildOfClass("Humanoid") and worn:FindFirstChild("HeroWeapon"), "the try-on hero has no gear")
	assert(viewer.AbsoluteSize.X >= workspace.CurrentCamera.ViewportSize.X * 0.95, "full view is not full screen")
	assert(viewer.Back.AbsoluteSize.Y >= 36 and viewer.ViewerAction.AbsoluteSize.Y >= 36, "full view buttons too small")
	viewer.Back.Press:Fire()
	assert(not viewer.Visible and not viewer.BigPreview:FindFirstChildOfClass("Model"), "Back left the full view open")
	shop.Visible = false
	assert(waitFor(function() return not viewport:FindFirstChildOfClass("Model") end), "closed shop kept the preview")
	-- the gear looks live in the Wardrobe on the Looks button now
	gui.SideMenu.Root.Dock.Looks.Press:Fire()
	local looks = gui.LooksHud.Root.Looks
	local wardrobeView = looks.LookDisplay.SkinPreview
	assert(waitFor(function()
		local model = wardrobeView:FindFirstChildOfClass("Model")
		return looks.Visible and model and model:FindFirstChild("HeroWeapon")
	end), "the Wardrobe did not show a weapon preview")
	local screen2 = workspace.CurrentCamera.ViewportSize
	assert(looks.AbsoluteSize.X <= screen2.X and looks.AbsoluteSize.Y <= screen2.Y, "Looks screen exceeds the screen")
	looks.Codex.Press:Fire()
	assert(waitFor(function()
		return #looks.CodexList:GetChildren() > 5 and not wardrobeView:FindFirstChildOfClass("Model")
	end), "the Codex did not list looks (or the wardrobe preview stayed)")
	assert(looks.Codex.Text:match("^Codex %d+/%d+$"), "Codex tab has no count: " .. looks.Codex.Text)
	looks.Visible = false

	for _, preview in {
		{ "Swords", "Hearthwatch" }, { "ArmorSkins", "Moonstone" }, { "Skins", "RangerRoyal" },
		{ "Skins", "RiftkeeperPet" }, { "Skins", "CapeRed" },
	} do
		task.wait(0.2)
		local key = assert(Remotes.GetLookPreview:InvokeServer(preview[1], preview[2]), "missing preview for " .. preview[2])
		local model = assert(gui.ShopPreviewModels:WaitForChild(key, 5), "preview did not replicate")
		assert(waitFor(function() return #model:GetChildren() > 0 end), "empty preview for " .. preview[2])
	end
	-- a themed tower skin shows each level in the full view (Lemp 2026-12-16)
	for _, stage in Store.SkinStages(Store.Skins.RangerFrostfall) do
		task.wait(0.2)
		local key = assert(Remotes.GetLookPreview:InvokeServer("Skins", "RangerFrostfall", false, stage.Id),
			"no Frostfall Ranger " .. stage.Id)
		local model = assert(gui.ShopPreviewModels:WaitForChild(key, 5), "level preview did not replicate")
		assert(waitFor(function() return #model:GetChildren() > 0 end), "empty Frostfall Ranger " .. stage.Id)
	end

	local gems = player:GetAttribute("Gems")
	assert(Remotes.EquipSkin:InvokeServer("SuncrestOutfit"))
	assert(waitFor(function() return GearLooks.IsOutfitWorn(player, "Suncrest") end), "full outfit did not equip")
	assert(Remotes.EquipItem:InvokeServer("ArmorSkins", "Moonstone"))
	assert(waitFor(function()
		return player:GetAttribute("EquippedArmorSkin") == "Moonstone" and not GearLooks.IsOutfitWorn(player, "Suncrest")
	end), "outfit did not allow mixing pieces")
	assert(Remotes.EquipSkin:InvokeServer("OriginalOutfit"))
	assert(waitFor(function() return GearLooks.IsOutfitWorn(player, "Original") end), "outfit defaults were not restored")
	assert(player:GetAttribute("Gems") == gems, "free outfit spent gems")
end)
log("shop preview and outfits", previewOk and "OK" or ("FAILED: " .. tostring(previewError)))

local heroes = { "Swordmaster", "RuneMage", "Engineer", "BeastHunter" }
local i = 0
task.spawn(function()
	while true do
		task.wait(0.4)
		Remotes.HeroAttack:FireServer()
		Remotes.HeroWhirlwind:FireServer()
		Remotes.HeroLeap:FireServer()
	end
end)

local heroShots = false
task.spawn(function()
	while true do
		task.wait(6)
		if heroShots then
			continue
		end
		i += 1
		local ok, reason = Remotes.SelectHero:InvokeServer(heroes[i % #heroes + 1])
		log("select hero", heroes[i % #heroes + 1], ok, reason)
		log("spend point", Remotes.SpendPoint:InvokeServer("Power"))
	end
end)

task.wait(10)
local items, gear = Remotes.GetInventory:InvokeServer()
log("inventory", items and #items or "nil")

-- the codex and the wardrobe: every look says where it comes from, every picked-up gear look is kept, and wearing
-- one changes the look only (the stats and the worn item stay)
local codexOk, codexError = pcall(function()
	local HttpService = game:GetService("HttpService")
	local Codex = require(ReplicatedStorage.Shared.Codex)
	local entries, looks = 0, 0
	for _, group in Codex.Groups do
		for _, entry in Codex.Entries(group.Id, {}, {}) do
			entries += 1
			looks += entry.Total
			assert(type(entry.Source) == "string" and #entry.Source > 3, entry.Name .. " has no place it is earned")
		end
	end
	local owned = HttpService:JSONDecode(player:GetAttribute("Owned"))
	local found
	for _, item in items or {} do
		local kind, id = GearLooks.FoundId(item)
		if kind then
			assert(owned[kind] and owned[kind][id], "the wardrobe did not keep the look of " .. item.name)
			found = found or { kind, id }
		end
	end
	assert(not Remotes.BuyItem:InvokeServer("HelmSkins", "Found:Crown:6"), "a drop look was sold")
	if found then
		local slot = GearLooks.BySlot[found[1]]
		local before = {}
		for _, attr in { "GearPower", "GearCommand", "WornHelmet", "WornArmor", "WeaponType", "WeaponRarity" } do
			before[attr] = player:GetAttribute(attr)
		end
		assert(Remotes.EquipItem:InvokeServer(found[1], found[2]), "could not wear a found look")
		assert(waitFor(function() return player:GetAttribute("Equipped" .. slot.Field) == found[2] end), "found look not worn")
		for attr, value in before do
			assert(player:GetAttribute(attr) == value, "wearing a look changed " .. attr)
		end
		assert(Remotes.EquipItem:InvokeServer(found[1], slot.Default))
	end
	log("codex", entries, "rows,", looks, "looks; found look", found and found[2] or "none in the backpack")
end)
log("codex and wardrobe", codexOk and "OK" or ("FAILED: " .. tostring(codexError)))
if items and #items > 0 then
	for n = 1, math.min(5, #items) do
		local item = items[n]
		log("equip", item.name, Remotes.EquipGear:InvokeServer(item.id))
		log("upgrade", item.name, Remotes.UpgradeGear:InvokeServer(item.id))
	end
	local last = items[#items]
	log("salvage", last.name, Remotes.SalvageGear:InvokeServer(last.id))
end
-- the backpack grid holds only loot: worn items show in their slots, never as cards (Lemp 2026-12-01)
local gridOk, gridError = pcall(function()
	local Items = require(ReplicatedStorage.Shared.Items)
	local grid = waitFor(function()
		return player.PlayerGui:FindFirstChild("LootGrid", true)
	end)
	assert(grid, "no LootGrid")
	local function check(label)
		local now, worn = Remotes.GetInventory:InvokeServer()
		local loot = Items.Loot(now, worn)
		local settled = waitFor(function()
			local cards = 0
			for _, child in grid:GetChildren() do
				if child:IsA("TextButton") then
					cards += 1
				end
			end
			return cards == #loot
		end)
		assert(settled, label .. ": grid cards do not match the " .. #loot .. " loot items")
		for _, id in worn do
			assert(not grid:FindFirstChild(id), label .. ": a worn item is in the grid")
		end
		return now, worn, loot
	end
	local _, worn, loot = check("start")
	-- wear a carried item: it leaves the grid and the one it replaced comes back
	local swap = loot[1]
	if swap then
		local old = worn[swap.slot]
		assert(Remotes.EquipGear:InvokeServer(swap.id), "equip failed")
		assert(waitFor(function()
			return not grid:FindFirstChild(swap.id) and (old == nil or grid:FindFirstChild(old) ~= nil)
		end), "the worn and carried items did not swap places")
		check("after swap")
		if old then
			assert(Remotes.EquipGear:InvokeServer(old), "equip back failed")
			check("after swap back")
		end
	end
end)
log("backpack grid only loot", gridOk and "OK" or ("FAILED: " .. tostring(gridError)))
log("buy", Remotes.BuyItem:InvokeServer("Swords", "Baguette"))
log("buy skin", Remotes.BuySkin:InvokeServer("RangerRoyal"))
log("skin off for the look check", Remotes.EquipSkin:InvokeServer("None:Ranger"))
log("buy cape", Remotes.BuySkin:InvokeServer("CapeRed"))
log("buy VIP cape (should fail)", Remotes.BuySkin:InvokeServer("CapeVIP"))
log("take cape off", Remotes.EquipSkin:InvokeServer("None:Cape"))
log("wear cape", Remotes.EquipSkin:InvokeServer("CapeRed"))
log("buy rebirth sword (should fail)", Remotes.BuyItem:InvokeServer("Swords", "Starforged"))
for _ = 1, 3 do
	local ok, pet = Remotes.HatchEgg:InvokeServer("ForestEgg")
	log("hatch", ok, ok and pet.kind or pet)
	if ok and not player:GetAttribute("TestPetLocked") then
		log("equip pet", Remotes.EquipPet:InvokeServer(pet.id))
	end
end
-- Golden and Rainbow fusing, Pet Dust (PetService)
log("fuse a bad kind (should fail)", Remotes.FusePet:InvokeServer("Nope", 0))
log("fuse past Rainbow (should fail)", Remotes.FusePet:InvokeServer("Slimey", 2))
local devGrant = game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("DevGrant", 10)
if devGrant then
	log("dev +5 Slimey", devGrant:InvokeServer("FivePets"))
	local fusedOk, fused = Remotes.FuseAllPets:InvokeServer()
	log("fuse all", fusedOk, fusedOk and fused[1] and (fused[1].kind .. " tier " .. tostring(fused[1].tier)) or fused)
	log("dev +500 Pet Dust", devGrant:InvokeServer("PetDust"))
	local boughtOk, bought = Remotes.BuyPetWithDust:InvokeServer("MossKitten")
	log("buy with Dust", boughtOk, boughtOk and bought.kind or bought)
	if boughtOk then
		log("recycle it", Remotes.ReleasePet:InvokeServer(bought.id))
	end
	local _, _, _, _, _, dustLeft = Remotes.GetPets:InvokeServer()
	log("Pet Dust left", dustLeft)
end
log("buy a Mythic with no Dust (should fail)", Remotes.BuyPetWithDust:InvokeServer("VoidDrake"))
log("quests", #Remotes.GetQuests:InvokeServer())
log("claim quest 1", Remotes.ClaimQuest:InvokeServer(1))
task.delay(150, function()
	local season = Remotes.GetSeason:InvokeServer()
	log("season level", season and season.Level, "xp", season and season.Xp)
	log("claim season free 1", Remotes.ClaimSeason:InvokeServer(1, "Free"))
	log("claim season paid 1 (should fail)", Remotes.ClaimSeason:InvokeServer(1, "Paid"))
	-- Mastery Atlas and ranked season (shared/Atlas): the board, a star from the dev panel, the ladder
	local atlas = Remotes.GetAtlas:InvokeServer()
	local starCount = 0
	for _, mask in (atlas and atlas.Stars or {}) do
		starCount += mask // 1 % 2 + mask // 2 % 2 + mask // 4 % 2
	end
	log("atlas stars", starCount, "attribute", player:GetAttribute("AtlasStars"), "next", player:GetAttribute("AtlasNext"))
	if devGrant then
		log("dev atlas star", devGrant:InvokeServer("AtlasStar"))
		log("atlas stars after dev star", player:GetAttribute("AtlasStars"), "season points", player:GetAttribute("SeasonPoints"))
	end
	log("claim atlas reward (fails below 5 stars)", Remotes.ClaimAtlas:InvokeServer())
	local ranked = Remotes.GetRanked:InvokeServer()
	log("ranked", ranked and ranked.Season, "points", ranked and ranked.Points, "bracket", ranked and ranked.Bracket,
		"online board", ranked and ranked.Online, "top", ranked and #ranked.Top)
end)
task.delay(200, function()
	log("spend ascension", Remotes.SpendAscension:InvokeServer("Power"))
	log("rebirth", Remotes.Rebirth:InvokeServer())
end)
log("daily", Remotes.ClaimDaily:InvokeServer())
log("code", Remotes.RedeemCode:InvokeServer("goblinmode"))
log("code again", Remotes.RedeemCode:InvokeServer("GOBLINMODE"))
log("bad code", Remotes.RedeemCode:InvokeServer("nope"))
log("reset code, first time only (should ask to confirm)", Remotes.RedeemCode:InvokeServer("resetmysave"))

-- look at a Ranger for a screenshot check (test build only; off while the map tour runs)
task.delay(25, function()
	if true then
		return
	end
	local towers = workspace:FindFirstChild("Towers")
	local ranger = towers and towers:FindFirstChild("Ranger")
	if ranger and ranger.PrimaryPart then
		local cam = workspace.CurrentCamera
		cam.CameraType = Enum.CameraType.Scriptable
		local p = ranger.PrimaryPart.Position
		cam.CFrame = CFrame.lookAt(p + Vector3.new(40, 34, 40), p + Vector3.new(0, 2, 0))
		local hidden = {}
		for _, g in game:GetService("Players").LocalPlayer.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled then
				g.Enabled = false
				table.insert(hidden, g)
			end
		end
		log("camera on a Ranger")
		task.wait(20)
		for _, g in hidden do
			g.Enabled = true
		end
		cam.CameraType = Enum.CameraType.Custom
	end
end)

-- a short map tour for the look check on each rebuilt map: overview, the enemy gate, the portal,
-- and (on Magma) each defender up close (test build only)
local function tour(mapId, prefix, withTowers)
	log("tour waiting for", mapId)
	local n = 0
	repeat
		task.wait(0.5)
		n += 1
		if n % 20 == 0 then
			log("tour sees", GameState:GetAttribute("Map"), GameState:GetAttribute("State"), workspace:FindFirstChild("Map") ~= nil)
		end
	until GameState:GetAttribute("Map") == mapId and GameState:GetAttribute("State") ~= "Lobby" and workspace:FindFirstChild("Map")
	task.wait(3) -- let the models load in
	-- positions from the built map itself (the client's Config doesn't know which map is on)
	local map = workspace.Map
	local gateMark = map:WaitForChild("GateGlow", 5) or map:FindFirstChild("CampHut") or map:FindFirstChild("CampFire")
	local gate = gateMark and gateMark.Position or Vector3.new(-80, 0, 0)
	local portal = map:WaitForChild("Portal", 10).Position
	local flat = Vector3.new(1, 0, 1)
	local toPortal = ((portal - gate) * flat).Unit
	local cam = workspace.CurrentCamera
	local hidden = {}
	for _, g in game:GetService("Players").LocalPlayer.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			g.Enabled = false
			table.insert(hidden, g)
		end
	end
	local shots = {
		{ "overview", CFrame.lookAt(Vector3.new(0, 120, 110), Vector3.new(0, 0, 0)) },
		{ "gate", CFrame.lookAt(Vector3.new(gate.X, 18, gate.Z) + toPortal * 34, Vector3.new(gate.X, 8, gate.Z)) },
		{ "portal", CFrame.lookAt(Vector3.new(portal.X, 16, portal.Z) - toPortal * 34, portal) },
		{ "low", CFrame.lookAt(Vector3.new(0, 14, 60), Vector3.new(0, 4, 0)) },
	}
	local names = {}
	for _, c in map:GetChildren() do
		names[c.Name] = (names[c.Name] or 0) + 1
	end
	local list = {}
	for k, v in names do
		table.insert(list, k .. "=" .. v)
	end
	log("map children", table.concat(list, " "))
	local trees = map:FindFirstChild("Trees")
	local tree = trees and trees:GetChildren()[3]
	if tree then
		local cf, size = tree:GetBoundingBox()
		log("tree", tree.Name, tostring(cf.Position), tostring(size))
		for _, part in tree:GetDescendants() do
			if part:IsA("BasePart") then
				log("tree part", part.Name, part.ClassName, part.Transparency, tostring(part.Size), part:IsA("MeshPart") and part.TextureID or "")
			end
		end
		table.insert(shots, 1, { "tree", CFrame.lookAt(cf.Position + Vector3.new(size.Y, size.Y * 0.3, size.Y), cf.Position) })
	end
	local towers = workspace:FindFirstChild("Towers")
	for _, kind in withTowers and { "Ranger", "Flame Cannon", "Frost Crystal", "Storm Obelisk", "Ballista" } or {} do
		local tower = towers and towers:FindFirstChild(kind)
		if tower and tower.PrimaryPart then
			local p = tower.PrimaryPart.Position
			local size = kind == "Ranger" and 16 or kind == "Storm Obelisk" and 15 or 10
			table.insert(shots, { string.lower((kind:gsub(" ", ""))), CFrame.lookAt(p + Vector3.new(size, size * 0.7, -size), p + Vector3.new(0, size * 0.35, 0)) })
		end
	end
	for _, shot in shots do
		-- (popups that opened since keep hidden too)
		for _, g in game:GetService("Players").LocalPlayer.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled then
				g.Enabled = false
				table.insert(hidden, g)
			end
		end
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = shot[2]
		log("camera-tour " .. prefix .. "_" .. shot[1], tostring(shot[2].Position))
		task.wait(6)
	end
	for _, g in hidden do
		g.Enabled = true
	end
	cam.CameraType = Enum.CameraType.Custom
end
-- the Outpost as a player sees it on joining (HUD on), then from above
local function outpostTour()
	repeat
		task.wait(0.5)
	until workspace:FindFirstChild("Outpost") and GameState:GetAttribute("State") == "Lobby"
	task.wait(4)
	log("camera-tour outpost_join")
	task.wait(6)
	local c = workspace.Outpost:FindFirstChild("OutpostSpawn")
	local center = c and c.Position or Vector3.zero
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	local hidden = {}
	for _, g in game:GetService("Players").LocalPlayer.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			g.Enabled = false
			table.insert(hidden, g)
		end
	end
	local lineup = workspace:WaitForChild("LineUp", 20)
	task.wait(1)
	local lineShots = {}
	if lineup then
		for i = -2, 2 do
			table.insert(lineShots, { "lineup" .. (i + 3), CFrame.lookAt(center + Vector3.new(i * 27, 7, -8), center + Vector3.new(i * 27, 3, -30)) })
		end
	end
	for _, shot in lineShots do
		cam.CFrame = shot[2]
		log("camera-tour " .. shot[1])
		task.wait(5)
	end
	-- the row of every pet model
	if workspace:WaitForChild("PetRow", 30) then
		task.wait(1)
		for i = -1, 1 do
			cam.CFrame = CFrame.lookAt(center + Vector3.new(i * 16.8, 7, 2), center + Vector3.new(i * 16.8, 3, -11))
			log("camera-tour petrow" .. (i + 2))
			task.wait(4)
		end
	end
	-- the pet that follows the player, up close from the front and from the side
	if player:GetAttribute("TestPetLocked") then
		log("equip dragon", Remotes.EquipPet:InvokeServer("testdragon"))
		task.wait(2.5)
	end
	local pet = workspace:FindFirstChild("Pet")
	if pet and pet.PrimaryPart then
		for i, offset in { Vector3.new(1.5, 1.2, -5.5), Vector3.new(5, 1.5, -2.5), Vector3.new(-3, 2.5, 5) } do
			local p = pet.PrimaryPart.CFrame
			cam.CFrame = CFrame.lookAt((p * CFrame.new(offset)).Position, p.Position)
			log("camera-tour pet" .. i)
			task.wait(4)
		end
		-- the pet is moved on this device (PetFollow): it must stand on the ground beside the hero, not at its spawn spot
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local d = pet.PrimaryPart.Position - root.Position
			log("pet-follow", string.format("side %.1f height %.1f", Vector3.new(d.X, 0, d.Z).Magnitude, d.Y))
		end
	end
	-- each hero up close, from the front (weapon, hat, worn armor)
	heroShots = true
	for _, heroId in heroes do
		Remotes.SelectHero:InvokeServer(heroId)
		task.wait(2.5)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			cam.CFrame = CFrame.lookAt((root.CFrame * CFrame.new(3.5, 2, -8.5)).Position, root.Position + Vector3.new(0, 1.2, 0))
			log("camera-tour hero_" .. string.lower(heroId))
			task.wait(4)
		end
	end
	heroShots = false
	for _, shot in {
		{ "outpost_overview", CFrame.lookAt(center + Vector3.new(0, 60, 50), center + Vector3.new(0, 0, -26)) },
		{ "outpost_low", CFrame.lookAt(center + Vector3.new(0, 8, 14), center + Vector3.new(0, 4, -30)) },
	} do
		cam.CFrame = shot[2]
		log("camera-tour " .. shot[1])
		task.wait(6)
	end
	for _, g in hidden do
		g.Enabled = true
	end
	cam.CameraType = Enum.CameraType.Custom
end

-- the screens as a player sees them during a run (HUD on): the battle, every menu panel, the boss
local function uiTour(mapId)
	repeat
		task.wait(0.5)
	until GameState:GetAttribute("Map") == mapId and (GameState:GetAttribute("Wave") or 0) >= 2
	log("camera-tour ui_battle")
	task.wait(5)
	-- close-ups of up to three different enemies
	local seen, shots = {}, 0
	local cam = workspace.CurrentCamera
	for _ = 1, 40 do
		for _, e in workspace.Enemies:GetChildren() do
			if not seen[e.Name] and e.PrimaryPart and shots < 3 then
				seen[e.Name] = true
				shots += 1
				cam.CameraType = Enum.CameraType.Scriptable
				log("camera-tour ui_enemy" .. shots, e.Name)
				for _ = 1, 60 do
					if e.PrimaryPart then
						local p = e.PrimaryPart.Position
						cam.CFrame = CFrame.lookAt(p + Vector3.new(6, 4, 6), p)
					end
					task.wait(0.05)
				end
			end
		end
		if shots >= 3 then
			break
		end
		task.wait(0.5)
	end
	cam.CameraType = Enum.CameraType.Custom
	local dock = nil
	for _, d in player.PlayerGui:GetDescendants() do
		if d:IsA("TextButton") and d.Name == "Backpack" and d:FindFirstChild("Press") then
			dock = d.Parent
		end
	end
	for _, name in { "Backpack", "Heroes", "Quests", "Pets", "Season", "Daily", "Shop" } do
		local button = dock and dock:FindFirstChild(name)
		if button then
			button.Press:Fire()
			log("camera-tour ui_" .. string.lower(name))
			task.wait(5)
			if name ~= "Daily" and name ~= "Shop" then
				button.Press:Fire() -- toggles it shut
			end
			task.wait(0.5)
		end
	end
	repeat
		task.wait(0.5)
	until (GameState:GetAttribute("Wave") or 0) >= (GameState:GetAttribute("MaxWave") or 10) or GameState:GetAttribute("Map") ~= mapId
	task.wait(2)
	log("camera-tour ui_boss")
end

task.spawn(function()
	outpostTour()
	if UI_TOUR then
		uiTour("MagmaFortress")
		return
	end
	tour("MagmaFortress", "magma", true)
	tour("CrystalCaves", "crystal", false)
	tour("StormspireCliffs", "storm", false)
	tour("SunkenCrypt", "crypt", false)
	tour("CursedForest", "forest", false)
end)
