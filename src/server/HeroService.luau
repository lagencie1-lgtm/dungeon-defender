-- The heroes players control: Swordmaster, Rune Mage and Machine Engineer.
-- Abilities on F, E and R. Hero levels and stat points are saved, one set per hero.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage.Shared.Config)
local GearLooks = require(ReplicatedStorage.Shared.GearLooks)
local Ground = require(ReplicatedStorage.Shared.Ground)
local HeroMoves = require(ReplicatedStorage.Shared.HeroMoves)
local Items = require(ReplicatedStorage.Shared.Items)
local Loot = require(ReplicatedStorage.Shared.Loot)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local EnemyService = require(script.Parent.EnemyService)
local TowerService = require(script.Parent.TowerService)
local DataService = require(script.Parent.DataService)
local ItemService = require(script.Parent.ItemService)
local State = require(script.Parent.State)
local Clock = require(script.Parent.Clock)
local Effects = require(script.Parent.Effects)
local Telemetry = require(script.Parent.Telemetry)
local Sound = require(script.Parent.Sound)
local QuestService = require(script.Parent.QuestService)
local PetService = require(script.Parent.PetService)
local ArtService = require(script.Parent.ArtService)

local HeroService = {}
local Hero = Config.Hero

local rainbowParts = {} -- weapon parts that cycle through colours

-------------------------------------------------------------------------------
-- saved hero data
-------------------------------------------------------------------------------
local function selectedId(player)
	local profile = DataService.Get(player)
	local id = profile and profile.SelectedHero or "Swordmaster"
	return Config.Heroes[id] and id or "Swordmaster"
end

local function heroData(player)
	local profile = DataService.Get(player)
	if not profile then
		return nil
	end
	local id = selectedId(player)
	local data = profile.Heroes[id]
	if not data then
		data = { Level = 1, Xp = 0, Points = {} }
		profile.Heroes[id] = data
	end
	data.Points = data.Points or {}
	return data
end

local function pointsUsed(data)
	local n = 0
	for _, v in data.Points do
		n += v
	end
	return n
end

local function ascensionOf(profile)
	profile.Ascension = profile.Ascension or { Xp = 0, Points = 0, Spent = {} }
	profile.Ascension.Spent = profile.Ascension.Spent or {}
	return profile.Ascension
end

local function ascensionSpent(asc)
	local n = 0
	for _, v in asc.Spent do
		n += v
	end
	return n
end

-- adds gear + stat points + pet + Ascension together into the numbers the game uses
function HeroService.RefreshStats(player)
	local data = heroData(player)
	local points = data and data.Points or {}
	local per = {}
	for _, s in Config.StatPoints do
		per[s.Id] = (points[s.Id] or 0) * s.Per
	end
	local extra = { Power = 0, Command = 0, Engineering = 0, Crit = 0, GoldFind = 0 }
	for _, bonus in PetService.TeamBonuses(player) do
		if extra[bonus[1]] then
			extra[bonus[1]] += bonus[2]
		end
	end
	local profile = DataService.Get(player)
	if profile then
		local asc = ascensionOf(profile)
		for _, perk in Config.AscensionPerks do
			extra[perk.Id] += (asc.Spent[perk.Id] or 0) * perk.Per
		end
		player:SetAttribute("Rebirths", profile.Rebirths or 0)
		player:SetAttribute("AscensionPoints", asc.Points - ascensionSpent(asc))
		player:SetAttribute("AscensionXp", asc.Xp)
		for _, perk in Config.AscensionPerks do
			player:SetAttribute("Asc" .. perk.Id, asc.Spent[perk.Id] or 0)
		end
	end
	player:SetAttribute("BonusPower", (player:GetAttribute("GearPower") or 0) + per.Power + extra.Power)
	player:SetAttribute("BonusCommand", (player:GetAttribute("GearCommand") or 0) + per.Command + extra.Command)
	player:SetAttribute("BonusEngineering", (player:GetAttribute("GearEngineering") or 0) + per.Engineering + extra.Engineering)
	player:SetAttribute("BonusCrit", (player:GetAttribute("GearCrit") or 0) + extra.Crit)
	player:SetAttribute("BonusGoldFind", (player:GetAttribute("GearGoldFind") or 0) + extra.GoldFind)
	local level = data and data.Level or 1
	local maxHealth = Config.HeroBaseHealth + per.Vitality + (level - 1) * 2
	player:SetAttribute("HeroMaxHealth", maxHealth)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.MaxHealth ~= maxHealth then
		local ratio = humanoid.Health / math.max(humanoid.MaxHealth, 1)
		humanoid.MaxHealth = maxHealth
		humanoid.Health = maxHealth * ratio
	end
end

-- shows the selected hero's level, xp and points on the player
local function publish(player)
	local data = heroData(player)
	if not data then
		return
	end
	player:SetAttribute("HeroId", selectedId(player))
	player:SetAttribute("HeroLevel", data.Level)
	player:SetAttribute("HeroXp", data.Xp)
	player:SetAttribute("HeroXpNeeded", Config.XpForLevel(data.Level))
	player:SetAttribute("StatPointsFree", (data.Level - 1) - pointsUsed(data))
	for _, s in Config.StatPoints do
		player:SetAttribute("Stat" .. s.Id, data.Points[s.Id] or 0)
	end
	HeroService.RefreshStats(player)
end

local function rootOf(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 then
		return root
	end
	return nil
end

function HeroService.AddXp(player, amount)
	local data = heroData(player)
	local profile = DataService.Get(player)
	if not data or not profile then
		return
	end
	amount *= 1 + (profile.Rebirths or 0) * Config.RebirthBonus / 100
	if (player:GetAttribute("BoostXpUntil") or 0) > os.time() then
		amount *= 2 -- 2x XP boost
	end
	if data.Level >= Config.HeroMaxLevel then
		-- at the cap: xp fills the Ascension bar instead
		local asc = ascensionOf(profile)
		asc.Xp += amount
		while asc.Xp >= Config.AscensionXp do
			asc.Xp -= Config.AscensionXp
			asc.Points += 1
			Remotes.Notify:FireClient(player, "Ascension Point earned! Spend it in the Heroes screen", Color3.fromRGB(255, 220, 90))
		end
		HeroService.RefreshStats(player)
		return
	end
	data.Xp += amount
	local leveled = false
	while data.Xp >= Config.XpForLevel(data.Level) and data.Level < Config.HeroMaxLevel do
		data.Xp -= Config.XpForLevel(data.Level)
		data.Level += 1
		leveled = true
	end
	if data.Level >= Config.HeroMaxLevel then
		data.Xp = 0
	end
	if leveled then
		local root = rootOf(player)
		if root then
			Effects.Burst(root.Position, 8, Color3.fromRGB(255, 220, 90), 0.6)
			Effects.Text(root.Position + Vector3.new(0, 4, 0), "LEVEL UP!", Color3.fromRGB(255, 220, 90), 1.4)
			Sound.Play("Coin", root.Position)
		end
		Remotes.Notify:FireClient(player, "Level " .. data.Level .. "! You got a stat point (Hero button)", Color3.fromRGB(255, 220, 90))
	end
	publish(player)
end

-- a new game: only the cooldowns start over (levels are kept)
function HeroService.Reset(player)
	player:SetAttribute("AttackReadyAt", 0)
	player:SetAttribute("WhirlwindReadyAt", 0)
	player:SetAttribute("LeapReadyAt", 0)
end

-------------------------------------------------------------------------------
-- damage
-------------------------------------------------------------------------------
-- level, Power and a chance to crit (double damage)
local BOON = {}
for _, boon in Config.Boons do
	BOON[boon.Id] = boon
end
-- what this run's boons add (BoonService): stacks x Per
local function boon(player, id)
	return (player:GetAttribute("Boon_" .. id) or 0) * BOON[id].Per
end

local function damageFor(player, base)
	local level = player:GetAttribute("HeroLevel") or 1
	local power = (player:GetAttribute("BonusPower") or 0) / 100
	local damage = base * (1 + (level - 1) * Config.DamagePerHeroLevel) * (1 + power) * (1 + boon(player, "Edge"))
	if math.random() * 100 < (player:GetAttribute("BonusCrit") or 0) then
		return damage * 2, true
	end
	return damage, false
end

local nextQuake = {} -- [player] = when the Cinder Maul can shake the ground again
local nextSkybolt = {} -- [player] = when the Stormcaller Blade can call lightning again
local nextGravelight = {} -- [player] = when the Gravelight Greatblade's ring may show again
local perkClock = {} -- [player] = { [perk kind] = when it can fire again, Hits = hit count }
Players.PlayerRemoving:Connect(function(player)
	nextQuake[player] = nil
	nextSkybolt[player] = nil
	nextGravelight[player] = nil
	perkClock[player] = nil
end)

-- the named Legendaries the player wears (ItemService sets "Perks" = "Bramblehide:1,Magmaw:0"): { { perk, awaken } }
local perkCache = {} -- [text] = parsed list
local function perksOf(player)
	local text = player:GetAttribute("Perks") or ""
	if text == "" then
		return nil
	end
	local list = perkCache[text]
	if not list then
		list = {}
		for id, awaken in string.gmatch(text, "(%w+):(%d+)") do
			local named = Loot.Named[id]
			if named then
				table.insert(list, { perk = named.Perk, awaken = tonumber(awaken) or 0, color = named.Color })
			end
		end
		perkCache[text] = list
	end
	return list
end

-- the others near an enemy (not the enemy itself, never a boss's ward)
local function around(enemy, radius)
	local list = {}
	for _, e in EnemyService.InRange(enemy.position, radius) do
		if e ~= enemy and not e.stats.Ward and not e.dead then
			table.insert(list, e)
		end
	end
	return list
end

-- 6A: every effect is small and short, on the enemies, never over the hero; numbers grow with awakening
local function splash(player, enemy, radius, damage, color)
	Effects.Ring(enemy.position + Vector3.new(0, 0.3, 0), radius, color, 0.3)
	if enemy.stats.Dummy then
		return
	end
	for _, e in around(enemy, radius) do
		EnemyService.Damage(e, damage, player, true, false, enemy.position)
	end
end

local function firePerks(player, enemy, damage, crit, wasAlive)
	local list = perksOf(player)
	if not list then
		return
	end
	local clocks = perkClock[player] or { Hits = 0 }
	perkClock[player] = clocks
	clocks.Hits += 1
	local killed = wasAlive and enemy.dead and not enemy.stats.Dummy
	local top = enemy.position + Vector3.new(0, enemy.stats.Size * 0.6, 0)
	for _, entry in list do
		local perk, awaken, color = entry.perk, entry.awaken, entry.color
		local function v(key)
			return Loot.PerkValue(perk, key, awaken)
		end
		local kind = perk.Kind
		if kind == "Root" then
			if Clock.now >= (clocks.Root or 0) and not enemy.dead and not enemy.stats.Boss and not enemy.stats.Ward then
				clocks.Root = Clock.now + v("Every")
				EnemyService.Freeze(enemy, v("Time"))
				Effects.Ring(enemy.position + Vector3.new(0, 0.3, 0), enemy.stats.Size * 0.9, color, 0.35)
			end
		elseif kind == "Leech" then
			if killed then
				local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				local root = rootOf(player)
				if humanoid and humanoid.Health > 0 and root then
					humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + humanoid.MaxHealth * v("Heal"))
					Effects.Particles(root.Position + Vector3.new(0, -1.5, 0), { Texture = "Sparkle", Color = color, Count = 4,
						Size = 0.5, Speed = 3, Life = 0.4 })
				end
			end
		elseif kind == "Burst" then
			if killed then
				splash(player, enemy, v("Radius"), damage * v("Share"), color)
			end
		elseif kind == "Burn" then
			if not enemy.dead and not enemy.stats.Dummy then
				EnemyService.Burn(enemy, damage * v("Share"), v("Time"), player)
			end
		elseif kind == "Pulse" then
			if Clock.now >= (clocks.Pulse or 0) then
				clocks.Pulse = Clock.now + v("Every")
				splash(player, enemy, v("Radius"), damage * v("Share"), color)
			end
		elseif kind == "Blast" then
			if crit then
				Effects.Burst(top, v("Radius") * 0.4, color, 0.25)
				splash(player, enemy, v("Radius"), damage * v("Share"), color)
			end
		elseif kind == "Chill" then
			if not enemy.dead and not enemy.stats.Ward then
				EnemyService.Slow(enemy, v("Slow"), v("Time"))
				Effects.Particles(top, { Texture = "Sparkle", Color = color, Count = 3, Size = 0.5, Speed = 4, Life = 0.3 })
			end
		elseif kind == "Echo" then
			if clocks.Hits % v("Count") == 0 then
				task.delay(0.25, function()
					if not enemy.dead then
						Effects.Particles(enemy.position + Vector3.new(0, enemy.stats.Size * 0.6, 0), { Texture = "Sparks",
							Color = color, Count = 6, Size = 0.7, Speed = 10, Life = 0.3 })
						EnemyService.Damage(enemy, damage * v("Share"), player, true, false, enemy.position)
					end
				end)
			end
		elseif kind == "Chain" then
			if clocks.Hits % v("Count") == 0 then
				local from = top
				local jumped = 0
				for _, e in around(enemy, 12) do
					if jumped >= v("Targets") then
						break
					end
					jumped += 1
					local to = e.position + Vector3.new(0, e.stats.Size * 0.6, 0)
					Effects.Lightning(from, to, color)
					EnemyService.Damage(e, damage * v("Share"), player, true, false, enemy.position)
					from = to
				end
			end
		end
	end
end

local function hit(player, enemy, base, knock)
	-- the bosses' weapons (any hero holding one). The King's Cleaver: an armored enemy it hits is cracked for a moment
	local weapon = Items.WeaponTypes[player:GetAttribute("WeaponType") or ""]
	-- (an awakened boss weapon's effect is stronger: shared/Loot.BossWeaponValue)
	local awaken = player:GetAttribute("WeaponAwaken") or 0
	if weapon and weapon.ArmorBreak and enemy.stats.Armor then
		if not (enemy.crackedUntil and Clock.now < enemy.crackedUntil) then
			Effects.Text(enemy.position + Vector3.new(0, enemy.stats.Size * 1.3, 0), "Armor cracked", Color3.fromRGB(255, 205, 90), 0.9)
		end
		enemy.crackedUntil = Clock.now + Loot.BossWeaponValue(weapon, "ArmorBreak", awaken)
	end
	-- the Cinder Maul (the Molten Golem's): now and then a hit shakes the ground and slows the enemies around it
	local quake = weapon and weapon.Quake
	if quake and Clock.now >= (nextQuake[player] or 0) then
		nextQuake[player] = Clock.now + Loot.BossWeaponValue(weapon, "QuakeEvery", awaken)
		Effects.Ring(enemy.position + Vector3.new(0, 0.3, 0), quake.Radius, Color3.fromRGB(255, 150, 70), 0.3)
		if enemy.stats.Dummy then
			-- (the training knight stands still anyway: a word shows what the quake does)
			Effects.Text(enemy.position + Vector3.new(0, enemy.stats.Size * 1.3, 0), "Slowed", Color3.fromRGB(255, 190, 120), 0.8)
		else
			for _, e in EnemyService.InRange(enemy.position, quake.Radius) do
				if not e.stats.Ward then
					EnemyService.Slow(e, Loot.BossWeaponValue(weapon, "QuakeSlow", awaken), quake.Time)
				end
			end
		end
	end
	-- the Nightglass Blades (the Shadow Queen's): the enemy you hit takes more damage from your defenders for a moment
	local mark = weapon and weapon.Mark
	if mark then
		if not (enemy.markedUntil and Clock.now < enemy.markedUntil) then
			Effects.Text(enemy.position + Vector3.new(0, enemy.stats.Size * 1.3, 0), "Marked", Color3.fromRGB(200, 150, 255), 0.8)
		end
		enemy.markedUntil = Clock.now + mark.Time
		enemy.markBonus = Loot.BossWeaponValue(weapon, "MarkBonus", awaken)
	end
	-- the Gravelight Greatblade (the Bone King's): every hit lights up the veiled enemies around it for the defenders
	local gravelight = weapon and weapon.Gravelight
	if gravelight and not enemy.stats.Dummy then
		local radius = Loot.BossWeaponValue(weapon, "GravelightRadius", awaken)
		local untilTime = Clock.now + Loot.BossWeaponValue(weapon, "GravelightTime", awaken)
		local lit = 0
		for _, e in EnemyService.InRange(enemy.position, radius) do
			if e.stats.Veil and not e.dead then
				e.shownUntil = math.max(e.shownUntil or 0, untilTime)
				lit += 1
			end
		end
		if lit > 0 and Clock.now >= (nextGravelight[player] or 0) then
			-- (the ring at most every 2 s: 6A, effects rare and small)
			nextGravelight[player] = Clock.now + 2
			Effects.Ring(enemy.position + Vector3.new(0, 0.3, 0), radius, Color3.fromRGB(150, 240, 210), 0.3)
		end
	end
	local damage, crit = damageFor(player, base)
	-- the Captain Hunter boon: more against the wave's Captain and the bosses
	if enemy.captain or enemy.stats.Boss then
		damage *= 1 + boon(player, "Hunter")
	end
	if not enemy.stats.Dummy then
		Telemetry.First(player, "FirstHeroHit")
	end
	-- the Stormcaller Blade (the Storm Roc's): now and then a hit calls lightning on more enemies, flyers first
	local skybolt = weapon and weapon.Skybolt
	if skybolt and Clock.now >= (nextSkybolt[player] or 0) then
		nextSkybolt[player] = Clock.now + Loot.BossWeaponValue(weapon, "SkyboltEvery", awaken)
		local share = Loot.BossWeaponValue(weapon, "SkyboltShare", awaken)
		if enemy.stats.Dummy then
			Effects.Text(enemy.position + Vector3.new(0, enemy.stats.Size * 1.3, 0), "Skybolt", Color3.fromRGB(170, 210, 255), 0.8)
		else
			local targets = {}
			for _, e in EnemyService.InRange(enemy.position, skybolt.Radius) do
				if e ~= enemy and not e.dead and not e.stats.Ward then
					table.insert(targets, e)
				end
			end
			-- flyers first (walls and the Flame Cannon can't touch them), then the nearest
			table.sort(targets, function(a, b)
				local fa, fb = a.stats.Flying == true, b.stats.Flying == true
				if fa ~= fb then
					return fa
				end
				return (a.position - enemy.position).Magnitude < (b.position - enemy.position).Magnitude
			end)
			for i = 1, math.min(skybolt.Targets, #targets) do
				local e = targets[i]
				local to = e.position + Vector3.new(0, e.stats.Size * 0.6, 0)
				Effects.Lightning(to + Vector3.new(0, 14, 0), to, Color3.fromRGB(170, 210, 255))
				EnemyService.Damage(e, damage * share, player, true, false, enemy.position)
			end
		end
	end
	local root = rootOf(player)
	local wasAlive = not enemy.dead
	EnemyService.Damage(enemy, damage, player, true, crit, root and root.Position)
	EnemyService.HitStop(enemy, crit and 0.11 or 0.06)
	EnemyService.Knockback(enemy, knock or Config.Knockback.Hit)
	-- the named Legendaries' effects (shared/Loot)
	firePerks(player, enemy, damage, crit, wasAlive)
end

-- the boss slam: hurts heroes standing in the circle
function HeroService.DamageArea(position, radius, damage)
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(position.X, 0, position.Z)).Magnitude <= radius then
			local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
			humanoid:TakeDamage(damage)
			root.AssemblyLinearVelocity += (root.Position - position).Unit * 40 + Vector3.new(0, 30, 0)
		end
	end
end

local function weaponOf(player)
	return Items.WeaponTypes[player:GetAttribute("WeaponType") or "Longsword"] or Items.WeaponTypes.Longsword
end

-------------------------------------------------------------------------------
-- what each hero holds
-------------------------------------------------------------------------------
local function weld(character, hand, part)
	local w = Instance.new("WeldConstraint")
	w.Part0 = hand
	w.Part1 = part
	w.Parent = part
	part.Parent = character
end

local function newPart(props)
	local p = Instance.new("Part")
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	for k, v in props do
		p[k] = v
	end
	return p
end

local function makeBlade(character, hand, skin, color, length, thick)
	local grip = hand.CFrame * CFrame.new(HeroMoves.Grip(hand))
	local blade
	if skin.Baguette then
		blade = newPart({ Name = "HeroWeapon", Shape = Enum.PartType.Cylinder, Size = Vector3.new(length + 0.5, 0.9 * thick, 0.9 * thick),
			Material = Enum.Material.Sand, Color = color,
			CFrame = grip * CFrame.new(0, 0, -length / 2 - 0.2) * CFrame.Angles(0, math.pi / 2, 0) })
	else
		blade = newPart({ Name = "HeroWeapon", Size = Vector3.new(0.3 * thick, 0.3 * thick, length),
			Material = skin.PaintTint and Enum.Material.SmoothPlastic or Enum.Material.Neon,
			Color = color, CFrame = grip * CFrame.new(0, 0, -length / 2 - 0.2) })
		weld(character, hand, newPart({ Name = "HeroWeapon", Size = Vector3.new(1.2 * thick, 0.3, 0.3),
			Color = Color3.fromRGB(120, 80, 40), CFrame = grip }))
	end
	weld(character, hand, blade)
	if skin.Rainbow then
		rainbowParts[blade] = true
	end
end

-- Welds a painted Blender gear model (art/blender/gear.py) to a body part. `center` is where the middle of the
-- model goes and `fit` is its size along `axis`. The separate accent mesh takes the rarity or the skin's colour.
-- (2026-12-08) A faction set (GearLooks.Sets, a skin with PaintTint) has its own painted model for every piece it
-- covers, "<model>_<set id>" (art/tripo/sets, art/tripo/game_upload.py): worn untinted, its glow part glowing in the
-- set's colour (the accent colour the looks contract checks). Until that model has loaded, the base model in the set's tint.
local HelmCentres = require(ReplicatedStorage.Shared.HelmCentres)
local HEAD_ROOM = 1.06     -- (a helm's inside: this times the head's width and depth)
local MAX_STRETCH = 1.25   -- (a helm is stretched sideways at most this much; beyond, it grows whole)
local ArmorCentres = require(ReplicatedStorage.Shared.ArmorCentres)
local BracerCentres = require(ReplicatedStorage.Shared.BracerCentres)
local PadCentres = require(ReplicatedStorage.Shared.PadCentres)
local SleeveColours = require(ReplicatedStorage.Shared.SleeveColours)
local BRACER_OUTER = 1.0    -- (its OUTSIDE, this times the forearm's width and depth, the forearm hidden; 1.08 in bracer cycle 5: judge 8-10, "a little wider than the forearms, the upper rims stand away")
-- (bracer cycle 7, judge 8 three rounds running: "the rims flare away from the forearms" - these two models' rims are
-- their widest part: a little narrower, so the rims end within the arm's outline)
local BRACER_OUTER_OF = { gear_bracer_rimewarden = 0.93, gear_bracer_moonstone = 0.93, gear_bracer_riftkeeper = 0.93,
	gear_greave_rimewarden = 0.93 }   -- (Riftkeeper from cycle 10: 8 four rounds running, "flares at the wrists")
-- (bracer cycle 11: Riftkeeper 8 five rounds running, "the guards flare away near the wrists" - its model is wider at
-- the wrist end)
-- (2026-12-14, Lemp: "the shoulder pads are still off the model") a set's armour cut in three (art/tripo/armour_split.py):
-- the chest piece fits the torso only (ARMOUR_TORSO times its width), each shoulder pad sits on its UpperArm like a
-- cap round it and moves with it (PadCentres: its inside, art/tripo/pad_centre.py)
local ARMOUR_TORSO = 1.06
-- (pad cycle 7: the pads wrapped round the blocky arm in Blender, art/tripo/pad_wrap.py, after six rounds of fit
-- numbers at 7-8: most of each cut pad lay inside the arm, only plate tips came out through its sides. PadCentres is
-- now the arm box each pad was wrapped round, fitted to the arm 1:1; the wrap keeps its own margin off the arm)
local PAD_ROOM = 1.0     -- (its arm box over the arm; 1.04 in cycles 1-6)
local PAD_MAX = 3        -- (no outside cap: the wrap set the outside; 1.6 to 1.12 in cycles 1-6)
local PAD_MAX_OF = {}
local PAD_DROP = 0.9     -- (at most this share of the upper arm's length)
local PAD_LIFT = 0       -- (the arm box's top on the arm's top; -0.06 to 0.02 in cycles 1-6)
local PAD_SHIFT = 0      -- (the share of the outer overhang moved toward the body; 1 in cycles 3-4, 0.5 in 5)
local PAD_RIM = 0.03     -- (the outer rim this share of the arm past its outer face, with PAD_SHIFT)
local SLEEVE = 0.98      -- (the cloth sleeve under the pads, this share of the upper arm)
local PAD_COVER = 0.5    -- (at least this share of the arm's length, stretched up to 1.5 times)
local BRACER_FLIP = { gear_bracer_riftkeeper = true }
-- (leg round 2, Claude judge 7-8: "a thin dark band above the shoes" - the black top of the avatar's own shoe;
-- "thigh and shin read as one patterned trouser") the shin guard further down over the shoe's top and a hair off the
-- leg; the thigh guard wider and reaching over the shin guard's top, so the knee reads as two layered pieces
-- (2026-12-25, the 20 cycles: measured on the dressed hero, boot and shin guard cut through each other over half of the
-- shin, the thigh guard reached the ankle inside the shin guard, the sleeve the wrist inside the arm guard: the limbs'
-- boxes overlap far, most on avatars with big feet) every guard now ends where its limb ends: the shin guard at the
-- middle of the foot over a low boot (gear_shoe), the thigh guard and the sleeve JOINT_PAST of the limb's width past
-- the knee and the elbow; SHIN_BELOW and THIGH_BELOW only for a body without those joints
local JOINT_PAST = 0.2
local SHOE_HIGH = 0.52     -- (the low boot under a shin guard, this share of the tall one: art/blender/boot_shaft.py)
local SHIN_BELOW = 0.06   -- (round 3 at 0.14: it came out through the heel; the "band" was the avatar's own black shoe top)
local SHIN_OUTER = 1.08    -- (1.03 until the low boots: the thigh guard, 1.04, stood out of it at the knee)
local THIGH_BELOW = 0.04   -- (2026-12-17 boot rounds 2-3 at 0.12 and 0.2 for "trouser at the back of the knee": judge
-- 7-8 either way; 0.2 also broke the sets film's length check, 1.16)
local THIGH_OUTER = 1.04   -- (round 3 at 1.1: "a dark band / step at the knee")
-- (2026-12-17, coordinator: "boots and amulet ... plain blocks and can't be sold yet") a set's Tripo boot REPLACES the
-- foot like a bracer the forearm: its outside BOOT_OUTER times the foot's width and depth, its sole on the foot's sole,
-- BOOT_HIGH foot heights tall so its cuff reaches over the shin guard's lower edge
-- (boots round 1, Claude judge 7-8 on all 8 sets: "a little oversized and blocky", "the tops flare wider than the shin
-- guard": 1.06 / 1.1 / 1.55 before)
-- Tried 1.0 / 1.02 / 1.5 (round 2) and 0.96 / 0.98 / 1.4 (round 3): Claude judge 6-8 and 7-8, the same as 7-8 here; the
-- flaws left are "the boot and the shin guard are one colour and run together", which is paint, not size.
local BOOT_OUTER = 1.06
local BOOT_DEEP = 1.1
local BOOT_HIGH = 1.55
-- its Tripo amulet hangs on the chest, AMULET_HIGH torso widths tall
-- (round 1, Claude judge 6-8: "sits low, near mid-chest", "small, blends into the chest armour": 0.3 and its top
-- 0.06 + 0.35 of its height below the cord's knot before)
-- Tried 0.36 high hung 0.2 and 0.05 of it below a knot raised 0.03 and 0.1 torso widths (rounds 2-3): 6-8 every time;
-- the flaw left is "the same colour as the chest emblem, reads as part of the armour", which is paint, not place.
-- (2026-12-21, amulet v2 in a metal that stands out from the armour, Claude judge 8 on all 8 sets: "a bit small",
-- "sits a little low"; with the old amulets the colour was the problem, not the size). Round 2 at 0.38 high, hung
-- 0.2 below a knot 0.04 higher: 7-8 (total 62 against 64), "too high" and "too low", "too large" and "too small" at
-- once: back to the round 1 values.
-- (2026-12-25, the 20 cycles: the cord was two loose sticks in front of the chest and the amulet lay over the armour's own
-- emblem) the cord now runs from behind the neck over the collar and down the chest to the amulet's ring, below the emblem:
-- AmuletCords, found with rays on every chest piece (art/blender/chest_cord.py); a little smaller to fit above the belt
local AMULET_HIGH = 0.26
local AmuletCords = require(ReplicatedStorage.Shared.AmuletCords)
local BARE_CORD = {   -- (no armour worn: over the avatar's own chest, fractions of UpperTorso)
	hang = Vector3.new(0, -0.02, -0.5),
	{ Vector3.new(-0.01, -0.02, -0.51), Vector3.new(-0.09, 0.10, -0.51), Vector3.new(-0.16, 0.30, -0.51), Vector3.new(-0.19, 0.5, -0.5), Vector3.new(-0.2, 0.51, 0), Vector3.new(-0.13, 0.51, 0.34), Vector3.new(0, 0.51, 0.42) },
	{ Vector3.new(0.01, -0.02, -0.51), Vector3.new(0.09, 0.10, -0.51), Vector3.new(0.16, 0.30, -0.51), Vector3.new(0.19, 0.5, -0.5), Vector3.new(0.2, 0.51, 0), Vector3.new(0.13, 0.51, 0.34), Vector3.new(0, 0.51, 0.42) },
}
local BRACER_LENGTH = 1.0   -- (a bracer: this share of the forearm's length; 0.72-0.8 of it with the forearm showing until bracer cycle 4)
local ARMOUR_DROP = 1.04   -- (body armour: its shoulders to its lower edge, this times the torso's shoulders to hips)
local ARMOUR_STRETCH = 1.6 -- (body armour is stretched sideways at most this much; 1.4 left the wide-body avatar's arms bare, cycle 7)
local HOOD_DROP = 1.04     -- (a hood: its ceiling to its collar, this many head heights: the collar on the shoulders)
local ARMOUR_REACH = 0.75   -- (shoulder to shoulder: the torso and this share of both arms' widths)
-- (a helm's rim this many head heights under its ceiling, instead of 1.12; squeezed to it, at most to 0.75)
-- (Riftkeeper, cycle 12: 1.0 still "the rim nearly touches the shoulder"; cycle 13: 0.9 "a strip of the head shows
-- below the rim"; Hearthwatch, cycle 13: "a small gap between the helmet and the collar")
-- (cycle 14: 0.95 "a neck gap below the rim"; Hearthwatch 1.18 "the faceguard over the collar", 8: back to 1.12)
local HELM_RIM_DROP = { gear_helm_riftkeeper = 0.98 }
-- (a helm's inside, instead of HEAD_ROOM)
local HELM_ROOM_OF = { gear_helm_riftkeeper = 1.045 }
local ARMOUR_REACH_OF = { gear_tunic_lanternwood = 0.65 }
-- (a crown's inside as a share of its outer width, where its measured ring is much wider than CROWN_INNER: the Moonstone
-- crown's band "overhangs narrower heads" in cycles 12-13 at 0.85; ring 0.946)
local CROWN_INNER_OF = { gear_crown_moonstone = 0.94 }   -- (cycle 14 at 0.9: "the rim overhangs smaller heads")
-- where a guard on this limb ends, in the limb's own height: a little past the joint to the next limb (or, with `foot`, at
-- the middle of the foot); nil for a body without those joints
local function guardEnd(limb, nextLimb, joint, foot)
	local here = limb and limb:FindFirstChild(joint .. "RigAttachment")
	if not here then
		return nil
	end
	if foot then
		local there = nextLimb and nextLimb:FindFirstChild(joint .. "RigAttachment")
		return there and math.min(here.Position.Y - there.Position.Y, limb.Size.Y * 0.1)
	end
	return math.clamp(here.Position.Y - JOINT_PAST * limb.Size.X, -limb.Size.Y / 2, 0)
end
local function attachGear(character, limb, modelName, center, fit, axis, color, skin, minWidth)
	local own = skin and skin.PaintTint and skin.Id and ArtService.Model(modelName .. "_" .. string.lower(skin.Id))
	local template = own or ArtService.Model(modelName)
	if not template or not limb then
		return false
	end
	-- (a set's own helm whose cape or spikes made it fit small on the head: GearLooks HelmScale)
	local headwear = modelName == "gear_helm" or modelName == "gear_hood" or modelName == "gear_crown"
	if own and headwear and skin.HelmScale then
		fit *= skin.HelmScale
	end
	-- a hero grown by its Might (MightService) wears its gear a size bigger too
	local wearer = Players:GetPlayerFromCharacter(character)
	local rank = wearer and Config.MightRanks[wearer:GetAttribute("MightRank") or 1]
	fit *= rank and rank.Scale or 1
	local look = template:Clone()
	local _, size = look:GetBoundingBox()
	local scale = fit / size[axis or "Y"]
	-- (headwear, 2026-12-13) at least this wide AND this deep (minWidth: a Vector3, X and Z used)
	local key = own and (modelName .. "_" .. string.lower(skin.Id)) or modelName
	local cavity = typeof(minWidth) == "table"
		and (minWidth.body and ArmorCentres[key] or minWidth.bracer and BracerCentres[key] or HelmCentres[key])
	if typeof(minWidth) == "table" and minWidth.bracer and not cavity then
		look:Destroy()
		return false   -- (a bracer not measured yet: art/tripo/bracer_centre.py)
	end
	if typeof(minWidth) == "Vector3" then
		scale = math.max(scale, minWidth.X / size.X, minWidth.Z / size.Z)
	end
	look:ScaleTo(look:GetScale() * scale)
	local box, fitted = look:GetBoundingBox()
	local function stretch(shell, kx, ky, kz)
		if kx > 1.001 or kx < 0.999 or ky > 1.001 or ky < 0.999 or kz > 1.001 or kz < 0.999 then
			for _, part in look:GetDescendants() do
				if part:IsA("BasePart") then
					local rel = shell:ToObjectSpace(part.CFrame)
					local p = rel.Position
					local function along(v)   -- how much this part axis is stretched
						return math.sqrt((v.X * kx) ^ 2 + (v.Y * ky) ^ 2 + (v.Z * kz) ^ 2)
					end
					part.Size = part.Size * Vector3.new(along(rel.RightVector), along(rel.UpVector), along(-rel.LookVector))
					part.CFrame = shell * CFrame.new(p.X * kx, p.Y * ky, p.Z * kz) * rel.Rotation
				end
			end
		end
	end
	if typeof(minWidth) == "table" and minWidth.pad then
		-- (pad preview: sized by its outside, the blocky arm came out through the pad) a cap round the arm: its
		-- measured inside (art/tripo/pad_centre.py) PAD_ROOM times the arm's width and depth, its inner ceiling on the
		-- arm's top, its inside's middle over the arm's middle; no more than PAD_MAX times the arm's width and depth
		-- outside, no taller than PAD_DROP of the arm
		local arm = minWidth.arm
		local a = arm.Size
		local c = PadCentres[key]
		if not c then
			look:Destroy()
			return false   -- (a pad not measured yet)
		end
		local most = PAD_MAX_OF[key] or PAD_MAX
		local kxMost = a.X * most / fitted.X
		look:ScaleTo(look:GetScale() * math.clamp(a.X * PAD_ROOM / (c.w * fitted.X), math.min(0.2, kxMost), kxMost))
		box, fitted = look:GetBoundingBox()
		local kzMost = a.Z * most / fitted.Z
		-- (cycle 7: the 0.6 floor here held the wrapped pads' arm box at 1.6-1.9 of the arm's depth, "gaps front and back")
		local kz = math.clamp(a.Z * PAD_ROOM / (c.d * fitted.Z), math.min(0.2, kzMost), kzMost)
		-- (cycle 4: the avatar's own shirt between pad and bracer read as a gap) at least PAD_COVER of the arm long
		local ky = math.clamp(a.Y * PAD_COVER / fitted.Y, 1, 1.5)
		ky = math.min(ky, a.Y * PAD_DROP / fitted.Y)
		local shell = box * CFrame.new(c.centre.X * fitted.X, c.centre.Y * fitted.Y, c.centre.Z * fitted.Z)
		stretch(shell, 1, ky, kz)
		-- (pad cycle 2, judge 7-8: "small gaps under the outer edges of the pads") the outer rim flush with the arm's
		-- outer face (PAD_RIM past it), the rest of the width toward the body, under the chest piece's shoulder
		local o = minWidth.side == "Left" and -1 or 1
		local edge = fitted.X / 2 - o * c.centre.X * fitted.X   -- (from the inside's middle to the outer rim)
		-- (cycle 4, judge: "the pads sit toward the neck, the outer tops of the arms uncovered") half that shift
		local dx = o * PAD_SHIFT * math.min(0, a.X * (0.5 + PAD_RIM) - edge)
		look:PivotTo(arm.CFrame * CFrame.new(dx, a.Y / 2 + PAD_LIFT * a.Y, 0) * shell:ToObjectSpace(look:GetPivot()))
		-- (for the sets film's checks: its inside over the arm, width and depth, and its outside width over the arm's)
		look:SetAttribute("PadFit", Vector3.new(c.w * fitted.X / a.X, fitted.X / a.X, c.d * fitted.Z * kz / a.Z))
	elseif typeof(minWidth) == "table" and minWidth.boot then
		local foot = minWidth.foot
		local a = foot.Size
		look:ScaleTo(look:GetScale() * a.X * BOOT_OUTER / fitted.X)
		box, fitted = look:GetBoundingBox()
		stretch(box, a.X * BOOT_OUTER / fitted.X, a.Y * BOOT_HIGH * (minWidth.high or 1) / fitted.Y, a.Z * BOOT_DEEP / fitted.Z)
		box, fitted = look:GetBoundingBox()
		look:PivotTo(foot.CFrame * CFrame.new(0, (fitted.Y - a.Y) / 2, 0) * box:ToObjectSpace(look:GetPivot()))
		look:SetAttribute("BootFit", Vector3.new(fitted.X / a.X, fitted.Y / a.Y, fitted.Z / a.Z))
	elseif typeof(minWidth) == "table" and minWidth.amulet then
		look:ScaleTo(look:GetScale() * minWidth.unit * AMULET_HIGH / fitted.Y)
		box, fitted = look:GetBoundingBox()
		-- its back on the chest's front (the armour's, when worn)
		look:PivotTo(minWidth.mount * CFrame.new(0, -fitted.Y * 0.5, -fitted.Z * 0.45) * box:ToObjectSpace(look:GetPivot()))
	elseif cavity and minWidth.bracer then
		-- (2026-12-14, Lemp: arm guards so the sets cover more than the torso) a bracer round the forearm, fitted like
		-- a helm round the head (until bracer cycle 4: its measured inside, bracer_centre.py, round the arm)
		local arm = minWidth.arm
		local a = arm.Size
		-- (bracer cycles 1-4, judge 7-9 at every inside room from 1.08 down to 1.0: "the cuffs are wider than the
		-- forearms, gaps at the openings" - the Tripo tube's walls are thick, round the blocky forearm a barrel.) Now
		-- like the armour: the bracer REPLACES the forearm, which is hidden under it (giveArmor): the whole forearm long,
		-- its outside BRACER_OUTER times the arm's width and depth, so no gap and no arm can show.
		local outer = (minWidth.outer or 1) * (BRACER_OUTER_OF[key] or BRACER_OUTER)
		local kx = math.clamp(a.X * outer / fitted.X, 0.3, 3)
		local kz = math.clamp(a.Z * outer / fitted.Z, 0.3, 3)
		local k = math.min(kx, kz)   -- (uniform as far as it goes, then the other axis stretched)
		look:ScaleTo(look:GetScale() * k)
		box, fitted = look:GetBoundingBox()
		-- (2026-12-15, leg round 1, judge: "a thin band above the shoes") a shin guard reaches this share further down,
		-- over the top of the shoe
		local below = minWidth.below or 0
		local long = minWidth.low and a.Y / 2 - minWidth.low or a.Y * (BRACER_LENGTH + below)
		stretch(box, a.X * outer / fitted.X, long / fitted.Y, a.Z * outer / fitted.Z)
		box, fitted = look:GetBoundingBox()
		-- (BRACER_FLIP: a model wider at its wrist end turned end over end, wide end at the elbow like a vambrace)
		local flip = BRACER_FLIP[key] and CFrame.Angles(0, 0, math.pi) or CFrame.new()
		local dy = (below > 0 or minWidth.low) and -(fitted.Y - a.Y) / 2 or (fitted.Y - a.Y) / 2
		look:PivotTo(arm.CFrame * CFrame.new(0, dy, 0) * flip * box:ToObjectSpace(look:GetPivot()))
		-- (for the sets film's checks: the outside over the arm, width and depth, and the length over the arm's)
		look:SetAttribute("BracerFit", Vector3.new(fitted.X / a.X, fitted.Y / a.Y, fitted.Z / a.Z))
	elseif cavity and minWidth.body then
		-- (gear fit cycles, 2026-12-13) Body armour, made for a person (tall, narrow, a waist) on the Roblox torso
		-- (a wide short box): it REPLACES the torso, which is hidden under it (giveArmor), so nothing can poke out.
		-- Its shoulders (art/tripo/armor_centre.py) sit on the top of UpperTorso, and it is grown until it reaches
		-- down to the hips; then stretched sideways (at most ARMOUR_STRETCH) until its waist covers the tops of the
		-- legs and its shoulders reach over the middle of the arms. Before, fitted by its whole width, it read as a
		-- narrow strip on the shirt.
		local body = minWidth
		local s = body.span * ARMOUR_DROP / ((cavity.centre.Y - cavity.bottom) * fitted.Y)
		look:ScaleTo(look:GetScale() * s)
		box, fitted = look:GetBoundingBox()
		-- (armour cycle 1, blind judge 8-9: "shoulder plates sit wide on slimmer avatars") the shoulders end over the
		-- middle of the arms: stretched OR squeezed sideways to that (0.75 to ARMOUR_STRETCH); the waist follows
		-- (and at least so wide that its waist covers half the hips: the Riftkeeper armour's narrow waist, fit17)
		-- (cycles 12-13, judge 9: the Lanternwood armour's broad pauldrons "overhang the shoulders on the wide body":
		-- its shoulders end over 0.65 of the arms, not ARMOUR_REACH)
		local share = ARMOUR_REACH_OF[key]
		local reach = share and body.torso.X + (body.reach - body.torso.X) * share / ARMOUR_REACH or body.reach
		local kx = math.clamp(math.max(reach / fitted.X, 0.5 * body.hips / (cavity.waist * fitted.X)), 0.75, ARMOUR_STRETCH)
		local kz = math.max(1, body.torso.Z * 1.08 / fitted.Z)
		local shell = box * CFrame.new(cavity.centre.X * fitted.X, cavity.centre.Y * fitted.Y, cavity.centre.Z * fitted.Z)
		stretch(shell, kx, 1, kz)
		local seat = body.top * CFrame.new(0, 0.03 * body.span, 0)
		look:PivotTo(seat * shell:ToObjectSpace(look:GetPivot()))
		-- (2026-12-25) a spot of the armour, given in fractions of its unstretched box, in the world: the amulet's cord
		body.key = key
		body.at = function(p)
			local c = cavity.centre
			return seat * Vector3.new((p.X - c.X) * fitted.X * kx, (p.Y - c.Y) * fitted.Y, (p.Z - c.Z) * fitted.Z * kz)
		end
		-- (for the sets film's checks: waist over the hips, shoulders over the arms, height over shoulders to hips)
		look:SetAttribute("ArmourFit", Vector3.new(cavity.waist * fitted.X * kx / body.hips, fitted.X * kx / body.reach,
			(cavity.centre.Y - cavity.bottom) * fitted.Y / body.span))
	elseif cavity then
		-- (PR 33 round 2) Fitted like a Roblox rigid accessory: the shell's INSIDE (art/tripo/helm_centre.py, measured
		-- with rays) goes round the head. Its inner ceiling sits on the top of the head, its middle over the head's
		-- middle, and its inner width and depth are made at least HEAD_ROOM times the head's: first by growing the
		-- whole piece (up to the part the stretch can't do), then by stretching it sideways and front-to-back at most
		-- MAX_STRETCH. Before, a plume, crest or scarf counted in its size, and the head poked out at the front and below.
		local head = minWidth.head
		local function inner()
			local w = cavity.w * fitted.X
			local d = cavity.d > 0 and cavity.d * fitted.Z or (cavity.back > 0 and 2 * cavity.back * fitted.Z) or w
			return w, d
		end
		local w, d = inner()
		-- (helm cycle 3, blind judge: hoods too big on small heads, a gap round the face; grown only, never shrunk)
		-- the whole piece grown OR shrunk until its inside fits the head on its looser side, then stretched on the
		-- other side (at most MAX_STRETCH; beyond, grown a bit more)
		local openFront = cavity.d == 0 and cavity.back > 0
		-- (cycle 13, judge 9: the Lanternwood hood "slightly oversized on smaller heads": a hood's room 1.045; cycle 14:
		-- the Riftkeeper helm "slightly oversized on the slimmer avatars", HELM_ROOM_OF)
		local room = HELM_ROOM_OF[key] or (openFront and 1.045) or HEAD_ROOM
		local nx, nz = head.X * room / w, head.Z * room / d
		local u = math.max(math.min(nx, nz), math.max(nx, nz) / MAX_STRETCH)
		-- (cycle 11, in-game judge 8: "the hood leaves a wide gap beside the face", "bulges behind the head"; inner
		-- 1.38 head widths) an open-front hood has only a back wall, so its depth said "grow" and its sides came out
		-- loose: a hood is sized by its width alone and moved back until its back wall clears the head (below)
		if openFront then
			u = head.X * room / w
		end
		look:ScaleTo(look:GetScale() * u)
		box, fitted = look:GetBoundingBox()
		w, d = inner()
		local kx = math.max(1, head.X * room / w)
		local kz = openFront and 1 or math.max(1, head.Z * room / d)
		local shell = box * CFrame.new(cavity.centre.X * fitted.X, cavity.centre.Y * fitted.Y, cavity.centre.Z * fitted.Z)
		-- (the hood: its back wall HEAD_ROOM/2 head depths behind the head's middle; the face goes forward into the opening)
		-- (cycle 12, judge 9: "the hood sits loose behind the head": 1.06 -> 1.04, the film's floor)
		local back = openFront and math.max(0, head.Z * 1.045 / 2 - cavity.back * fitted.Z) or 0
		if openFront then
			d = 2 * cavity.back * fitted.Z + 2 * back
		end
		-- (cycle 8, preview judge "a strip of the head shows below the rim"): a helm stretched down from its ceiling
		-- until its rim (helm_centre.py, the lowest height its back and side walls stand) is 1.12 head heights below it,
		-- at most MAX_STRETCH
		local ky = 1
		if modelName == "gear_helm" and cavity.rim then
			-- (cycle 11, judge 8: the Riftkeeper helm "hangs low toward the shoulders": its rim to the jaw, squeezed if longer)
			local drop = head.Y * (HELM_RIM_DROP[key] or 1.12)
			local floor = HELM_RIM_DROP[key] and 0.75 or 1
			-- (tried in cycle 16: the rim at most 0.97 of the way to the shoulders, for "oversized on the big-head avatar,
			-- down to the shoulders"; it lifted every helm and the judge saw "a strip of the head below the rim" on
			-- Cinderforge and Hearthwatch, 8-9: the big head sits on its neck like the others, it is just big. Reverted.)
			ky = math.clamp(drop / ((cavity.centre.Y - cavity.rim) * fitted.Y), floor, MAX_STRETCH)
		elseif modelName == "gear_hood" and cavity.rim then
			-- (hood v2 preview judge, 6-7: "the head shows below the hood at the back", "a large gap below the chin")
			-- a hood from its ceiling on the head's top down to its collar on the shoulders: stretched (squeezed, it read flat)
			ky = math.clamp(head.Y * HOOD_DROP / ((cavity.centre.Y - cavity.rim) * fitted.Y), 1, MAX_STRETCH)
		end
		stretch(shell, kx, ky, kz)
		-- the shell's inner ceiling on the top of the head (a hair's breadth above it)
		look:PivotTo(minWidth.top * CFrame.new(0, 0.02 * head.Y, back) * shell:ToObjectSpace(look:GetPivot()))
		-- (for the sets film's checks: the inside as a share of the head, width and depth)
		look:SetAttribute("HeadwearInner", Vector3.new(w * kx / head.X, 0, d * kz / head.Z))
	else
		-- (center can be a function of the fitted size: headwear is placed by its bottom edge)
		if type(center) == "function" then
			center = center(fitted)
		end
		-- (crown, preview judge 2026-12-14: "the back of the head clips through the band": the Moonstone crown's
		-- front ornaments put its ring 4 % forward of its box middle) a crown's measured inner ring over the head's middle
		local ring = headwear and typeof(minWidth) == "Vector3" and HelmCentres[key]
		if ring then
			center = center * CFrame.new(-ring.centre.X * fitted.X, 0, -ring.centre.Z * fitted.Z)
			-- (cycles 12-13, judge 9: "the crown band overhangs the head in side views": sized by its width, a crown
			-- whose ring is deeper than wide stuck out front and back) its ring squeezed front to back to the head's
			-- depth and 6 % (never stretched, at most to 0.8)
			if minWidth.Y > 0 and ring.d > 0 then
				local kz = math.clamp(minWidth.Y * 1.06 / (ring.d * fitted.Z), 0.8, 1)
				stretch(box, 1, 1, kz)
			end
		end
		look:PivotTo(center * box:ToObjectSpace(look:GetPivot()))
	end
	-- (headwear: how far its front is turned from the face, in degrees; the sets film checks it stays under 10)
	local turn = headwear and math.deg(math.acos(math.clamp(look:GetPivot().LookVector:Dot(limb.CFrame.LookVector), -1, 1)))
	for _, part in look:GetChildren() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			if part.Name == "c_255_255_255" and own then
				part.Color = skin.Color or color
				part.Material = GearLooks.StoneMaterial(modelName, part.Size)
			elseif part.Name == "c_255_255_255" then
				part.Color = skin and skin.Color or color
				part.Material = skin and skin.PaintTint and Enum.Material.SmoothPlastic or GearLooks.StoneMaterial(modelName, part.Size)
				if skin and skin.Rainbow then
					rainbowParts[part] = true
				end
			elseif part.Name == "Body" and skin and skin.PaintTint and not own then
				part.Color = Color3.new(1, 1, 1):Lerp(skin.PaintTint, 0.65)
			end
			part:SetAttribute("Gear", key .. "/" .. part.Name)   -- (for the tests: which model it is from)
			-- (2026-12-17) boots and amulets keep their own names (cleared with the rest in giveWeapon, found by the tests)
			part.Name = typeof(minWidth) == "table" and minWidth.name or "HeroWeapon"
			if turn then
				part:SetAttribute("HeadwearTurn", turn)
				part:SetAttribute("HeadwearInner", look:GetAttribute("HeadwearInner"))
			end
			part:SetAttribute("ArmourFit", look:GetAttribute("ArmourFit"))
			part:SetAttribute("BracerFit", look:GetAttribute("BracerFit"))
			part:SetAttribute("PadFit", look:GetAttribute("PadFit"))
			part:SetAttribute("BootFit", look:GetAttribute("BootFit"))
			weld(character, limb, part)
		end
	end
	look:Destroy()
	return true, fitted
end

-- hides (or shows again) the avatar's own hair and hat accessories
local HEAD_ACCESSORY = { [Enum.AccessoryType.Hair] = true, [Enum.AccessoryType.Hat] = true }
local function hideHair(character, hidden)
	for _, accessory in character:GetChildren() do
		if accessory:IsA("Accessory") then
			local handle = accessory:FindFirstChild("Handle")
			local onHead = HEAD_ACCESSORY[accessory.AccessoryType]
				or (handle and (handle:FindFirstChild("HairAttachment") or handle:FindFirstChild("HatAttachment")) ~= nil)
			if handle and onHead then
				handle.Transparency = hidden and 1 or 0
			end
		end
	end
end

local function wornGear(player, slot, skin)
	local base, rarity = string.match(player:GetAttribute("Worn" .. slot) or "", "^(.-):(%d+)$")
	-- the wardrobe: a Found look worn over this slot shows its own shape and rarity colour, whatever is equipped
	local found = GearLooks.FoundWorn(player, slot)
	if found then
		base, rarity = found.Base, found.Rarity
	end
	return skin and skin[slot] or base, Items.Rarities[tonumber(rarity)] or Items.Rarities[1]
end

-- a full helm, a hood or the mage's hat cover the head; a crown sits on the hair
local function hairHidden(player)
	local skin = GearLooks.Worn(player, "HelmSkins", "HelmSkin")
	local base = skin and skin.Helm or wornGear(player, "Helmet")
	if base == "Helm" or base == "Hood" then
		return true
	elseif base == "Crown" then
		-- (gear fit cycle 7, Lemp's 10/10 rule: on hair a crown always read "perched high" or "hair through the band",
		-- 6 rounds, judge 4-7; Roblox games hide the hair under headwear) a crown hides the hair too and sits on the head
		return true
	end
	return player:GetAttribute("HeroId") == "RuneMage"
end

-- A shop appearance can supply the visual even when the player has no item equipped in that slot.
-- (2026-12-13, Lemp: "is there some special integration from roblox side for helm skins?") Headwear is placed the way
-- Roblox places a rigid accessory: on the head's own HatAttachment, which Roblox keeps at the top of every head shape
-- (scaled heads, dynamic heads, bundles), and sized to that head's real height and width. Per piece: height and the
-- width it must cover (in head heights and head widths), and where its BOTTOM edge sits below the top of the head.
-- A crown sits on the avatar's hair: its bottom sinks `sink` of its height into the top of the hair, so its band shows
-- whole (before, it sat at a fixed height and was half buried in big hair: "a small crown on the hair", sets film v86).
local HELMET_MODEL = {
	-- (helm and hood: the same place as before; at least 1.25 head widths wide and deep, round the boxy Roblox head)
	Helm = { model = "gear_helm", height = 1.46, width = 1.25, bottom = 0.85 },
	Hood = { model = "gear_hood", height = 1.58, width = 1.25, bottom = 1.04 },
	-- (crown: 0.63 -> 0.8 head heights; helm cycle 5: sized by the hair's width where it rests, giveArmor, its lower
	-- edge `sink` of its height under CROWN_SEAT of the hair)
	Crown = { model = "gear_crown", height = 0.5, width = 0.95, sink = 0.1, onHair = true },
}
local HAIR_LIFT_MAX = 0.7   -- (head heights: a tall hairdo still gets its crown near the head)

-- the top of the head (Roblox's HatAttachment), and how far the avatar's hair reaches above it, in studs
local function headTop(character, head)
	-- Only the attachment's HEIGHT on the head is used: turned and centred like the head itself. (PR 33 round 1 took
	-- its whole frame; it is turned on some heads, and helms sat sideways with the visor at the ear, Lemp 2026-12-13)
	local att = head:FindFirstChild("HatAttachment")
	local y = att and head.CFrame:PointToObjectSpace(att.WorldPosition).Y or head.Size.Y / 2
	local top = head.CFrame * CFrame.new(0, y, 0)
	local lift = 0
	local hairs = {}
	for _, accessory in character:GetChildren() do
		local handle = accessory:IsA("Accessory") and accessory:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart")
			and (accessory.AccessoryType == Enum.AccessoryType.Hair or handle:FindFirstChild("HairAttachment")) then
			table.insert(hairs, handle)
			-- the highest point of the hair's box, measured along the head's up direction
			local rel = top:ToObjectSpace(handle.CFrame)
			local s = handle.Size
			if handle:IsA("Part") and handle:FindFirstChildOfClass("SpecialMesh") then
				s = s * handle:FindFirstChildOfClass("SpecialMesh").Scale
			end
			local reach = rel.Y + (math.abs(rel.RightVector.Y) * s.X + math.abs(rel.UpVector.Y) * s.Y
				+ math.abs(rel.LookVector.Y) * s.Z) / 2
			lift = math.max(lift, reach)
		end
	end
	-- (helm cycle 3, blind judge: crowns floated on full hair and sank into flat hair; the box's top is not where a
	-- crown rests) the hair's real surface where the crown's band sits: rays straight down onto the hair only, on a
	-- ring 0.4 head widths round the head's axis, the median hit. The box top stays the fallback if no ray hits.
	if #hairs > 0 then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = hairs
		local hits = {}
		local above = head.Size.Y * 3
		for i = 0, 11 do
			local a = i * math.pi / 6
			local from = top * CFrame.new(math.cos(a) * 0.4 * head.Size.X, above, math.sin(a) * 0.4 * head.Size.Z)
			local hit = workspace:Raycast(from.Position, -top.UpVector * above * 2, params)
			if hit then
				table.insert(hits, top:PointToObjectSpace(hit.Position).Y)
			end
		end
		if #hits >= 4 then
			table.sort(hits)
			lift = math.max(0, hits[math.ceil(#hits / 2)])
		end
	end
	return top, math.clamp(lift, 0, HAIR_LIFT_MAX * head.Size.Y)
end
-- (helm cycle 4, blind judge 5-7: crowns "perched high on full hair" and "hair clips through the band") A crown is
-- a ring: it rests where the hair is as wide as it is. This measures the hair (and head) across at a height above the
-- head's top: rays from outside in, 8 directions, onto the hair and the head only; the widest across.
local function hairAcross(character, head, top, y)
	-- (cycle 7: the hair is hidden under a crown now; the head alone)
	local list = { head }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = list
	local far = head.Size.X * 3
	local reach = {}
	for i = 0, 7 do
		local a = i * math.pi / 4
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local from = top * CFrame.new(dir * far + Vector3.new(0, y, 0))
		local hit = workspace:Raycast(from.Position, top:VectorToWorldSpace(-dir) * far, params)
		reach[i] = hit and far - (hit.Position - from.Position).Magnitude or 0
	end
	local across = 0
	for i = 0, 3 do
		across = math.max(across, reach[i] + reach[i + 4])
	end
	return across
end
-- (cycle 11, in-game judge 8: "the crown band sits low over the eyes", "overhangs narrower heads in profile": 0.18 ->
-- 0.12, higher where the head is narrower, so the crown measured there comes out smaller too)
local CROWN_DROP = 0.12    -- (a crown's lower edge: this share of the head's height under its top; the hair is hidden)
-- (0.8 -> 0.85, cycle 12 judge: "the crown band overhangs narrower heads"; the measured rings are 0.85-0.95)
local CROWN_INNER = 0.85   -- (a crown's inside: this share of its outer width)

local function giveArmor(player, character)
	local head = character:FindFirstChild("Head")
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	local helmSkin = GearLooks.Worn(player, "HelmSkins", "HelmSkin")
	local base, rarity = wornGear(player, "Helmet")
	base = helmSkin and helmSkin.Helm or base
	local helmet = HELMET_MODEL[base or ""]
	local worn = false
	if helmet and head then
		local top, hair = headTop(character, head)
		local h = head.Size.Y
		-- (a crown: as wide as the hair where it rests, its inside 3 % wider; at least the head's width; by its width
		-- only: the Suncrest crown is shallow, sized by its depth it grew twice too big, helm cycle 5)
		local seat = -CROWN_DROP * h
		-- (not by the measured inner ring's width: tried 2026-12-14, the preview judge saw the head cut through the
		-- band of a crown whose ring narrows at its bottom; CROWN_INNER scored better)
		local inner = CROWN_INNER_OF["gear_crown_" .. string.lower(helmSkin and helmSkin.Id or "")] or CROWN_INNER
		local crownWidth = helmet.onHair and math.clamp(hairAcross(character, head, top, seat) / inner * 1.03,
			head.Size.X * helmet.width, head.Size.X * 1.7)
		worn = attachGear(character, head, helmet.model, function(fitted)
			-- a crown: its bottom edge into the top of the hair; a helm or hood: over the head
			-- (a helm or hood made bigger, HelmScale or Might, grows about its middle as before, over the head)
			if helmet.onHair then
				return top * CFrame.new(0, seat - helmet.sink * fitted.Y + fitted.Y / 2, 0)
			end
			return top * CFrame.new(0, (helmet.height / 2 - helmet.bottom) * h, 0)
		end, helmet.height * h, "Y", rarity.Color, helmSkin,
			-- (helm, hood: fitted by their measured inside round this head; crown: at least this wide)
			-- (crown: Y carries the head's depth, for its band's depth; scale uses X and Z only)
			helmet.onHair and Vector3.new(crownWidth, head.Size.Z, 0) or { top = top, head = head.Size })
	end
	local armorSkin = GearLooks.Worn(player, "ArmorSkins", "ArmorSkin")
	base, rarity = wornGear(player, "Armor", armorSkin)
	local chest
	if base and torso then
		-- (body armour replaces the torso: shoulders on UpperTorso's top, down to LowerTorso's bottom, see attachGear)
		local lowerTorso = character:FindFirstChild("LowerTorso")
		local arm = character:FindFirstChild("RightUpperArm")
		-- (a set whose shoulder pads are their own models: the chest piece over the torso only, the pads on the arms)
		local padded = armorSkin and armorSkin.PaintTint and armorSkin.Id
			and ArtService.Model("gear_padl_" .. string.lower(armorSkin.Id)) ~= nil
		local body = lowerTorso and arm and {
			body = true,
			top = torso.CFrame * CFrame.new(0, torso.Size.Y / 2, 0),
			torso = torso.Size,
			span = torso.Size.Y / 2 - torso.CFrame:PointToObjectSpace(lowerTorso.Position).Y + lowerTorso.Size.Y / 2,
			hips = lowerTorso.Size.X,
			-- (shoulders over 3/8 of each arm, not its middle: cycle 7 judge, "shoulder plates sit wide on slimmer
			-- avatars", "the lower edge flares at the waist")
			reach = padded and torso.Size.X * ARMOUR_TORSO or torso.Size.X + ARMOUR_REACH * arm.Size.X,
		}
		local armourOn = attachGear(character, torso, "gear_" .. string.lower(base), torso.CFrame, torso.Size.X * 1.22, "X",
			rarity.Color, armorSkin, body)
		chest = armourOn and body and body.at and body
		if armourOn and body then
			for _, part in { torso, lowerTorso } do
				part:SetAttribute("ArmourHidden", part:GetAttribute("ArmourHidden") or part.Transparency)
				part.Transparency = 1
			end
		end
	end

	-- (2026-12-14) a faction set's armour brings its shoulder pads, one on each upper arm, moving with it
	if armorSkin and armorSkin.PaintTint and armorSkin.Id and rarity then
		for _, side in { "Left", "Right" } do
			local arm = character:FindFirstChild(side .. "UpperArm")
			if arm then
				local on = attachGear(character, arm, side == "Left" and "gear_padl" or "gear_padr", arm.CFrame, arm.Size.X, "X",
					rarity.Color, armorSkin, { pad = true, arm = arm, side = side })
				-- (2026-12-14, Lemp on the wrapped pads: "front looks good, on the back there is still a small gap on each
				-- armour": the avatar's own dark shirt on the back of the upper arm, between chest piece, pad and bracer)
				-- the upper arm hidden and a plain cloth sleeve in the chest piece's middle tone in its place
				-- (art/tripo/sleeve_colour.py), SLEEVE of the arm so the wrapped pad (its own margin off the arm) stays over
				-- it (pad cycle 4, before the wrap: an arm-sized sleeve hid the pads that lay inside the arm)
				-- (21:49, Lemp: "the front looks very nice but the back looks like just a square in the same colour") the set's
				-- own painted arm guard round the upper arm instead, as an upper-arm guard under the pad; the plain sleeve
				-- only for a set without a bracer model
				-- (2026-12-25, the 20 cycles: the forearm's guard worn twice read as two boxes, rims standing out) the set's own
				-- sleeve (art/blender/redo_gear.py sleeve): narrower at the elbow, so the forearm guard's rim closes over it
				local guard = on and (attachGear(character, arm, "gear_sleeve", arm.CFrame, arm.Size.Y, "Y", rarity.Color,
					armorSkin, { bracer = true, arm = arm, low = guardEnd(arm, nil, side .. "Elbow") })
					or attachGear(character, arm, "gear_bracer", arm.CFrame, arm.Size.Y, "Y", rarity.Color,
						armorSkin, { bracer = true, arm = arm }))
				local cloth = on and not guard and SleeveColours[string.lower(armorSkin.Id)]
				if guard then
					arm:SetAttribute("ArmourHidden", arm:GetAttribute("ArmourHidden") or arm.Transparency)
					arm.Transparency = 1
				elseif cloth then
					local sleeve = newPart({ Name = "HeroWeapon", Size = arm.Size * SLEEVE, CFrame = arm.CFrame, Color = cloth,
						Material = Enum.Material.SmoothPlastic })   -- (Fabric read near black from behind)
					sleeve:SetAttribute("Sleeve", true)
					weld(character, arm, sleeve)
					arm:SetAttribute("ArmourHidden", arm:GetAttribute("ArmourHidden") or arm.Transparency)
					arm.Transparency = 1
				end
			end
		end
	end

	-- (2026-12-14) a faction set's armour brings its bracers, one on each forearm (the same model, its gem forward)
	if armorSkin and armorSkin.PaintTint and armorSkin.Id and rarity then
		for _, side in { "Left", "Right" } do
			local arm = character:FindFirstChild(side .. "LowerArm")
			if arm then
				local on = attachGear(character, arm, "gear_bracer", arm.CFrame, arm.Size.Y, "Y", rarity.Color, armorSkin,
					{ bracer = true, arm = arm })
				if on then   -- (the bracer replaces the forearm, as the armour the torso)
					arm:SetAttribute("ArmourHidden", arm:GetAttribute("ArmourHidden") or arm.Transparency)
					arm.Transparency = 1
				end
			end
		end
	end

	-- (2026-12-15, Lemp: "do we also have leg plates?") a faction set's armour brings its leg guards: the thigh guard
	-- (cuisse) round each UpperLeg and the greave round each LowerLeg, fitted and hidden like the bracers
	-- (art/tripo/legguards.py; measured insides in BracerCentres)
	local shinGuard = {}   -- (the sides with a shin guard on: their boot is the low one)
	if armorSkin and armorSkin.PaintTint and armorSkin.Id and rarity then
		for _, side in { "Left", "Right" } do
			for _, piece in { { "UpperLeg", "gear_cuisse" }, { "LowerLeg", "gear_greave" } } do
				local leg = character:FindFirstChild(side .. piece[1])
				local low = piece[1] == "LowerLeg" and guardEnd(leg, character:FindFirstChild(side .. "Foot"), side .. "Ankle", true)
					or piece[1] == "UpperLeg" and guardEnd(leg, nil, side .. "Knee") or nil
				local function wear(model)
					return attachGear(character, leg, model, leg.CFrame, leg.Size.Y, "Y", rarity.Color, armorSkin,
						{ bracer = true, arm = leg, low = low, below = piece[1] == "LowerLeg" and SHIN_BELOW or THIGH_BELOW,
							outer = piece[1] == "LowerLeg" and SHIN_OUTER or THIGH_OUTER })
				end
				-- (a set without its own thigh guard yet wears its greave on the thigh too, as its bracer on the upper arm;
				-- 2026-12-15, Lemp: "can you do something similar within claude models" while Codex is out: a set without
				-- leg pieces wears its arm guard, already painted all round, on both leg parts)
				if leg and (wear(piece[2]) or piece[2] == "gear_cuisse" and wear("gear_greave") or wear("gear_bracer")) then
					shinGuard[side] = shinGuard[side] or piece[1] == "LowerLeg"
					leg:SetAttribute("ArmourHidden", leg:GetAttribute("ArmourHidden") or leg.Transparency)
					leg.Transparency = 1
				end
			end
		end
	end

	local bootSkin = GearLooks.Worn(player, "BootSkins", "BootSkin")
	if bootSkin then
		for _, side in { "Left", "Right" } do
			local foot = character:FindFirstChild(side .. "Foot")
			local limb = foot or character:FindFirstChild(side .. " Leg")
			if not limb then
				continue
			end
			-- (2026-12-17) the set's own Tripo boot over the foot, the foot hidden; the blocks below for a set without one
			-- (2026-12-25) under a shin guard its low version, so the shaft doesn't come through the guard
			if foot and (shinGuard[side] and attachGear(character, foot, "gear_shoe", nil, 1, "Y", bootSkin.Color, bootSkin,
					{ boot = true, foot = foot, name = "HeroBoot", high = SHOE_HIGH })
				or attachGear(character, foot, "gear_boot", nil, 1, "Y", bootSkin.Color, bootSkin,
					{ boot = true, foot = foot, name = "HeroBoot" })) then
				foot:SetAttribute("ArmourHidden", foot:GetAttribute("ArmourHidden") or foot.Transparency)
				foot.Transparency = 1
				continue
			end
			local width, depth = limb.Size.X, limb.Size.Z
			local height = foot and limb.Size.Y or limb.Size.Y * 0.35
			local ankle = limb.CFrame * CFrame.new(0, (height - limb.Size.Y) * 0.5, 0)
			weld(character, limb, newPart({ Name = "HeroBoot",
				Size = Vector3.new(width * 1.1, height * 0.92, depth * 1.12), CFrame = ankle,
				Material = Enum.Material.Leather, Color = bootSkin.Leather }))
			weld(character, limb, newPart({ Name = "HeroBoot",
				Size = Vector3.new(width * 1.12, height * bootSkin.BootCuff, depth * 1.14),
				CFrame = ankle * CFrame.new(0, height * 0.38, 0),
				Material = Enum.Material.Metal, Color = bootSkin.Metal }))
			weld(character, limb, newPart({ Name = "HeroBoot",
				Size = Vector3.new(width * 0.38, height * 0.2, depth * 0.08),
				CFrame = ankle * CFrame.new(0, height * 0.38, -depth * 0.57),
				Color = bootSkin.Color }))
		end
	end

	local amulet = GearLooks.Worn(player, "AmuletSkins", "AmuletSkin")
	if amulet and torso then
		local unit = torso.Size.X
		local cord = chest and AmuletCords[chest.key] or BARE_CORD
		local function at(p)
			return chest and AmuletCords[chest.key] and chest.at(p) or torso.CFrame * (p * torso.Size)
		end
		local mount = torso.CFrame.Rotation + at(cord.hang)
		if cord.foot and chest and AmuletCords[chest.key] then
			-- (2026-12-25) the pendant lies on the chest: it leans the way the armour falls back under it
			mount = CFrame.fromMatrix(at(cord.hang), torso.CFrame.RightVector, (at(cord.hang) - at(cord.foot)).Unit)
		end
		-- (2026-12-17) the set's own Tripo amulet on a short cord; the blocks below for a set without one
		local meshed = attachGear(character, torso, "gear_amulet", nil, 1, "Y", amulet.Color, amulet,
			{ amulet = true, name = "HeroAmulet", unit = unit, mount = mount })
		local thick = unit * 0.02
		for _, half in cord do
			if type(half) == "table" then
				for i = 1, #half - 1 do
					local from, to = at(half[i]), at(half[i + 1])
					weld(character, torso, newPart({ Name = "HeroAmulet", Shape = Enum.PartType.Cylinder, Color = amulet.Metal,
						Size = Vector3.new((to - from).Magnitude + thick * 0.6, thick, thick),
						CFrame = CFrame.lookAt((from + to) / 2, to, torso.CFrame.UpVector + torso.CFrame.LookVector * 0.01) * CFrame.Angles(0, math.pi / 2, 0) }))
				end
			end
		end
		if meshed then
			return worn
		end
		local clasp = mount * CFrame.new(0, -unit * 0.07, -unit * 0.02)
		if amulet.Jewel == Enum.PartType.Block then
			clasp *= CFrame.Angles(0, 0, math.rad(45))
		end
		weld(character, torso, newPart({ Name = "HeroAmulet", Shape = amulet.Jewel, Color = amulet.Metal,
			Size = Vector3.new(unit * 0.14, unit * 0.14, unit * 0.075), CFrame = clasp }))
		weld(character, torso, newPart({ Name = "HeroAmulet", Shape = amulet.Jewel, Color = amulet.Color,
			Size = Vector3.new(unit * 0.096, unit * 0.096, unit * 0.05),
			CFrame = clasp * CFrame.new(0, 0, -unit * 0.045) }))
	end
	return worn
end

-- (2026-12-25, the 20 cycles: every blade was held by the last half stud of its handle, the wrench by its very end) where the
-- guard starts on each sword, a share of its length from the pommel (art/blender/grip_find.py): the fist sits right under it
local GUARD = { gear_sword_long = 0.34, gear_sword_long_brambleguard = 0.30, gear_sword_long_cinderforge = 0.32, gear_sword_long_hearthwatch = 0.28,
	gear_sword_long_lanternwood = 0.32, gear_sword_long_moonstone = 0.22, gear_sword_long_riftkeeper = 0.28, gear_sword_long_rimewarden = 0.24,
	gear_sword_long_suncrest = 0.32,
	gear_sword_great = 0.34, gear_sword_great_brambleguard = 0.34, gear_sword_great_cinderforge = 0.30, gear_sword_great_hearthwatch = 0.22,
	gear_sword_great_lanternwood = 0.24, gear_sword_great_moonstone = 0.34, gear_sword_great_riftkeeper = 0.32, gear_sword_great_rimewarden = 0.32,
	gear_sword_great_suncrest = 0.32,
	gear_sword_twin = 0.26, gear_sword_twin_brambleguard = 0.22, gear_sword_twin_cinderforge = 0.26, gear_sword_twin_hearthwatch = 0.26,
	gear_sword_twin_lanternwood = 0.26, gear_sword_twin_moonstone = 0.26, gear_sword_twin_riftkeeper = 0.26, gear_sword_twin_rimewarden = 0.22,
	gear_sword_twin_suncrest = 0.30 }
local FIST = 0.5          -- (half the hand's depth: from the fist's middle to the guard, studs)
local WRENCH_HOLD = 0.95  -- (from the wrench's end to the fist's middle, studs)
local function swordHold(model, skin, length)
	local own = skin and skin.PaintTint and skin.Id and GUARD[model .. "_" .. string.lower(skin.Id)]
	return math.max(0.45, (own or GUARD[model] or 0.2) * length - FIST)
end
local BOW_HANDLE = { Brambleguard = 0.22, Cinderforge = 0.12, Hearthwatch = 0.20, Lanternwood = 0.08, Moonstone = 0.32,
	Riftkeeper = 0.18, Rimewarden = 0.26, Suncrest = 0.31 }
-- builds the hero's weapon: shape from the hero (and weapon type), colour from
-- the shop skin. The Classic skin glows in the weapon's rarity colour.
local function giveWeapon(player, character)
	for _, old in character:GetChildren() do
		if old.Name == "HeroWeapon" or old.Name == "HeroHat" or old.Name == "HeroBoot" or old.Name == "HeroAmulet" then
			rainbowParts[old] = nil
			old:Destroy()
		end
	end
	-- (a torso hidden under body armour shows again; giveArmor hides it again if armour is still worn)
	for _, name in { "UpperTorso", "LowerTorso", "LeftLowerArm", "RightLowerArm", "LeftUpperArm", "RightUpperArm",
		"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } do
		local part = character:FindFirstChild(name)
		if part and part:GetAttribute("ArmourHidden") then
			part.Transparency = part:GetAttribute("ArmourHidden")
			part:SetAttribute("ArmourHidden", nil)
		end
	end
	local helmetWorn = giveArmor(player, character)
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand then
		return
	end
	local skin = GearLooks.Find("Swords", player:GetAttribute("EquippedSword")) or Config.Swords[1]
	local color = skin.Color
	local rarity = Items.Rarities[player:GetAttribute("WeaponRarity") or 0]
	if skin.Id == "Classic" and rarity then
		color = rarity.Color
	end
	local accessoryColor = skin.PaintTint and (rarity and rarity.Color or Config.Swords[1].Color) or color
	local heroId = player:GetAttribute("HeroId") or "Swordmaster"
	local grip = hand.CFrame * CFrame.new(HeroMoves.Grip(hand))
	-- a hat or helmet replaces the avatar's own hair and hats (they poked through it), and they come back without one
	hideHair(character, hairHidden(player))

	local head = character:FindFirstChild("Head")
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	local up = grip * CFrame.Angles(-math.pi / 2, 0, 0) -- a model's "up" pointing forward out of the fist
	-- the bow is held in the LEFT hand (the right hand draws the string), across the fist so the arm can hold it upright
	-- towards the target; HeroMoves.Hold tips the wrist so it hangs upright at rest. Before, it was in the right hand,
	-- the hand the draw pulls back to the cheek (2026-12-13).
	local bowHand = character:FindFirstChild("LeftHand") or hand
	local bowGrip = bowHand.CFrame * CFrame.new(HeroMoves.Grip(bowHand)) * CFrame.Angles(-math.pi / 2, 0, 0)
	-- (Lemp 2026-12-24) the bow's wooden handle in the fist, not the middle of its box, which is the air between the wood
	-- and the string: how far the handle stands from the middle in studs, measured on each set's model
	-- (turned so the string is on the archer's side: it hung to the left, the bow flat to the enemy in every shot)
	bowGrip *= CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(-(skin.PaintTint and BOW_HANDLE[skin.Id] or 0.18), 0, 0)
	local headScale = head and head.Size.Y / 1.2 or 1
	local function hat(model, height, lift)
		if not helmetWorn and head then
			attachGear(character, head, model, head.CFrame * CFrame.new(0, lift * headScale, 0), height * headScale, "Y", accessoryColor)
		end
	end
	-- (the staff goes through the fist across it, like the sword, so it can point where the spell goes; HeroMoves.Hold
	-- tips the wrist so it stands upright at rest. Before, it ran along the forearm and pointed back at the mage in
	-- every cast, 2026-12-13)
	if heroId == "RuneMage" and attachGear(character, hand, "gear_staff", up * CFrame.new(0, 1.4, 0), 6.2, "Y", color, skin) then
		hat("gear_hat_wizard", 2.0, 1.22)
		return
	elseif heroId == "BeastHunter" and attachGear(character, bowHand, "gear_bow", bowGrip, 4.6, "Y", color, skin) then
		-- (no hood for now: the hood model sits badly on the head; it comes back when it is rebuilt)
		if torso then
			attachGear(character, torso, "gear_quiver", torso.CFrame * CFrame.new(0.35, 0.5, 0.75) * CFrame.Angles(0, 0, math.rad(-20)),
				2.6, "Y", accessoryColor)
		end
		return
	elseif heroId == "Engineer" and attachGear(character, hand, "gear_wrench", up * CFrame.new(0, 3.4 / 2 - WRENCH_HOLD, 0), 3.4, "Y", color, skin) then
		hat("gear_goggles", 0.55, 0.25)
		if torso then
			attachGear(character, torso, "gear_pack", torso.CFrame * CFrame.new(0, 0.2, 0.95), 2.4, "Y", accessoryColor)
		end
		return
	elseif heroId == "Swordmaster" and not skin.Baguette then
		local weaponType = player:GetAttribute("WeaponType") or "Longsword"
		local weaponLook = Items.WeaponLooks[weaponType] or "Long"
		local model, length = "gear_sword_long", 4.6
		if weaponLook == "Great" then
			model, length = "gear_sword_great", 6.6
		elseif weaponLook == "Twin" then
			model, length = "gear_sword_twin", 3.4
		end
		-- a boss weapon's own model (Items.WeaponTypes Model, made in Tripo: art/tripo/items.py), once it is uploaded;
		-- until then the plain sword of its look. Its own model is never swapped for a faction skin's sword.
		local ownModel = Items.WeaponTypes[weaponType] and Items.WeaponTypes[weaponType].Model
		local gearSkin = skin
		if ownModel and ArtService.Model(ownModel) then
			model, gearSkin = ownModel, {}
		end
		local reach = length / 2 - swordHold(model, gearSkin, length)
		if attachGear(character, hand, model, up * CFrame.new(0, reach, 0), length, "Y", color, gearSkin) then
			local left = character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")
			if weaponLook == "Twin" and left then
				local leftUp = left.CFrame * CFrame.new(HeroMoves.Grip(left)) * CFrame.Angles(-math.pi / 2, 0, 0)
				attachGear(character, left, model, leftUp * CFrame.new(0, reach, 0), length, "Y", color, gearSkin)
			end
			return
		end
	end

	if heroId == "RuneMage" then
		local staff = newPart({ Name = "HeroWeapon", Shape = Enum.PartType.Cylinder, Size = Vector3.new(6, 0.35, 0.35),
			Color = Color3.fromRGB(110, 75, 45), Material = Enum.Material.Wood,
			CFrame = grip * CFrame.new(0, 1.8, 0) * CFrame.Angles(0, 0, math.pi / 2) })
		weld(character, hand, staff)
		local orb = newPart({ Name = "HeroWeapon", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.1,
			Color = color, Material = Enum.Material.Neon, CFrame = grip * CFrame.new(0, 4.9, 0) })
		weld(character, hand, orb)
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 10
		light.Parent = orb
		if skin.Rainbow then
			rainbowParts[orb] = true
		end
		local head = character:FindFirstChild("Head")
		if head and not helmetWorn then
			local hat = newPart({ Name = "HeroHat", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 2.6, 2.6),
				Color = Color3.fromRGB(80, 50, 140), CFrame = head.CFrame * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0, math.pi / 2) })
			weld(character, head, hat)
			local tip = newPart({ Name = "HeroHat", Size = Vector3.new(1.2, 1.8, 1.2), Color = Color3.fromRGB(80, 50, 140),
				CFrame = head.CFrame * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, math.rad(45), 0) })
			weld(character, head, tip)
		end
	elseif heroId == "BeastHunter" then
		-- a bow: two bent limbs and a string
		for _, side in { 1, -1 } do
			local limb = newPart({ Name = "HeroWeapon", Size = Vector3.new(0.25, 2.2, 0.25), Color = Color3.fromRGB(110, 75, 40),
				Material = Enum.Material.Wood, CFrame = grip * CFrame.new(0, side * 1, -0.3) * CFrame.Angles(side * math.rad(20), 0, 0) })
			weld(character, hand, limb)
		end
		local bowString = newPart({ Name = "HeroWeapon", Size = Vector3.new(0.05, 3.6, 0.05), Color = color, Material = Enum.Material.Neon,
			CFrame = grip * CFrame.new(0, 0, 0.05) })
		weld(character, hand, bowString)
		if skin.Rainbow then
			rainbowParts[bowString] = true
		end
		local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
		if torso then
			local quiver = newPart({ Name = "HeroHat", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.2, 0.7, 0.7),
				Color = Color3.fromRGB(120, 80, 45), CFrame = torso.CFrame * CFrame.new(0.4, 0.3, 0.75) * CFrame.Angles(0, 0, math.rad(70)) })
			weld(character, torso, quiver)
		end
	elseif heroId == "Engineer" then
		local handle = newPart({ Name = "HeroWeapon", Size = Vector3.new(0.35, 0.35, 3.2), Color = Color3.fromRGB(90, 90, 100),
			Material = Enum.Material.Metal, CFrame = grip * CFrame.new(0, 0, -1.6) })
		weld(character, hand, handle)
		local head = newPart({ Name = "HeroWeapon", Size = Vector3.new(1.3, 0.4, 0.8), Color = color, Material = Enum.Material.Metal,
			CFrame = grip * CFrame.new(0, 0, -3.3) })
		weld(character, hand, head)
		if skin.Rainbow then
			rainbowParts[head] = true
		end
		local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
		if torso then
			local pack = newPart({ Name = "HeroHat", Size = Vector3.new(1.6, 1.8, 0.8), Color = Color3.fromRGB(150, 110, 50),
				Material = Enum.Material.Metal, CFrame = torso.CFrame * CFrame.new(0, 0, 0.9) })
			weld(character, torso, pack)
		end
	else
		local weaponLook = Items.WeaponLooks[player:GetAttribute("WeaponType") or "Longsword"] or "Long"
		if weaponLook == "Great" then
			makeBlade(character, hand, skin, color, 6.5, 1.8)
		elseif weaponLook == "Twin" then
			makeBlade(character, hand, skin, color, 3.2, 0.9)
			local left = character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")
			if left then
				makeBlade(character, left, skin, color, 3.2, 0.9)
			end
		else
			makeBlade(character, hand, skin, color, 4.5, 1)
		end
	end
end

-- The shop uses the same attachments and finishes on its display figure.
-- `owner` = whose looks to read (a player, or any Instance carrying the same attributes: the shop's try-on)
function HeroService.RenderAppearance(model, owner)
	giveWeapon(owner or model, model)
	for _, part in model:GetChildren() do
		rainbowParts[part] = nil
	end
end

-- name tag over the head: title from the shop, name, hero and level
local function giveNameTag(player, character)
	local head = character:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = head:FindFirstChild("HeroTag")
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.PlayerToHideFrom = player
		gui.Name = "HeroTag"
		gui.Size = UDim2.fromOffset(240, 44)
		gui.StudsOffset = Vector3.new(0, 3.4, 0)
		gui.MaxDistance = 120
		gui.Parent = head
		for i, name in { "Title", "Level" } do
			local l = Instance.new("TextLabel")
			l.Name = name
			l.Size = UDim2.new(1, 0, 0.48, 0)
			l.Position = UDim2.fromScale(0, (i - 1) * 0.5)
			l.BackgroundTransparency = 1
			l.Font = i == 1 and Enum.Font.GothamBold or Enum.Font.GothamBlack
			l.TextScaled = true
			l.TextColor3 = i == 1 and Color3.fromRGB(255, 200, 90) or Color3.new(1, 1, 1)
			l.TextStrokeTransparency = 0.3
			l.Parent = gui
		end
	end
	local titleItem = Config.FindById(Config.Titles, player:GetAttribute("EquippedTitle") or "None")
	-- the title from the shop, then the gear's Might in its rank colour (Config.MightRanks)
	local titleText = (titleItem and titleItem.Id ~= "None") and titleItem.Name or ""
	local might = player:GetAttribute("Might") or 0
	local titleLabel = gui:FindFirstChild("Title")
	if might > 0 then
		local rank = Config.MightRankOf(might)
		local r = Config.MightRanks[rank]
		local color = r.Color or (Items.Rarities[math.min(rank, #Items.Rarities)].Color)
		titleLabel.RichText = true
		titleLabel.Text = (titleText ~= "" and (titleText .. "  ") or "")
			.. string.format('<font color="#%s">Might %d</font>', color:ToHex(), might)
	else
		titleLabel.Text = titleText
	end
	local hero = Config.Heroes[player:GetAttribute("HeroId") or "Swordmaster"]
	local rebirths = player:GetAttribute("Rebirths") or 0
	gui:FindFirstChild("Level").Text = (player:GetAttribute("PassVIP") and "[VIP] " or "")
		.. (rebirths > 0 and ("[R" .. rebirths .. "] ") or "") .. player.DisplayName .. " · "
		.. hero.Name .. " " .. (player:GetAttribute("HeroLevel") or 1)
end

local function onCharacter(player, character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid then
		humanoid.WalkSpeed = Hero.WalkSpeed * Config.HeroWalkScale(Clock.scale)
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- we draw our own name tag
	end
	character:WaitForChild("RightHand", 5)
	character:WaitForChild("Head", 5)
	if humanoid then
		local maxHealth = player:GetAttribute("HeroMaxHealth") or Config.HeroBaseHealth
		humanoid.MaxHealth = maxHealth
		humanoid.Health = maxHealth
		-- the body stays in one piece and in place when knocked out: HeroAnim plays the fall (knees buckle, over backwards)
		humanoid.BreakJointsOnDeath = false
		humanoid.Died:Connect(function()
			local r = character:FindFirstChild("HumanoidRootPart")
			if r then
				r.Anchored = true
			end
			-- bodies with Roblox's upgraded joints go limp on death (a ragdoll that sank into the ground,
			-- 2026-11-25): keep every joint driven so HeroAnim's fall is what players see
			for _, joint in character:GetDescendants() do
				if joint:IsA("AnimationConstraint") then
					joint.IsKinematic = true
					joint.Enabled = true
				end
			end
			Remotes.Notify:FireAllClients(player.DisplayName .. " got bonked by goblins! Back in a few seconds",
				Color3.fromRGB(255, 140, 140))
		end)
	end
	giveWeapon(player, character)
	giveNameTag(player, character)
	-- the avatar's hair and hats can arrive a moment after the character: hide them again once they are there
	task.delay(2, function()
		if character.Parent then
			hideHair(character, hairHidden(player))
		end
	end)
end

-------------------------------------------------------------------------------
-- abilities: F (slot 1), E (slot 2), R (slot 3)
-------------------------------------------------------------------------------
-- cooldowns run on game time (2x speed: half as long in real seconds, Config.HeroSpeedUp) and the Quick Hands boon
-- shortens them. "<attr>Span" is the real length of this cooldown, for the buttons' shade (Hud).
local function ready(player, attr, cooldown)
	local now = workspace:GetServerTimeNow()
	if now < (player:GetAttribute(attr) or 0) then
		return false
	end
	local span = cooldown * (1 - boon(player, "Quick")) / math.max(1, Clock.scale)
	player:SetAttribute(attr .. "Span", span)
	player:SetAttribute(attr, now + span)
	QuestService.Add(player, "Abilities", 1)
	return true
end

-- where a shot leaves: the bow or the staff's head, held out towards `to` (Origin: studs forward towards the
-- target, to the right of that, and up from the root; matched to HeroAnim's aimed arm, see HeroPose GEAR lines)
local function gearOrigin(root, to, o)
	local flat = Vector3.new(to.X - root.Position.X, 0, to.Z - root.Position.Z)
	local forward = flat.Magnitude > 0.5 and flat.Unit or root.CFrame.LookVector
	local right = forward:Cross(Vector3.yAxis)
	return root.Position + forward * o.Forward + right * o.Right + Vector3.new(0, o.Up, 0)
end

-- melee hit in front of the hero (sword or wrench)
local function melee(player, root, damage, range, targets, color, knock)
	local front = root.Position + root.CFrame.LookVector * (range * 0.5)
	Effects.Arc(root.CFrame * CFrame.new(0, -0.5, 0), range * 0.55, color, targets >= 5)
	Sound.Play("Swing", root.Position)
	local hits = 0
	for _, e in EnemyService.InRange(front, range * 0.6, true) do
		Effects.Particles(EnemyService.Aim(e, 0.6), { Texture = "Sparks", Color = color, Count = 8,
			Size = 0.8, Speed = 14, Life = 0.35 })
		hit(player, e, damage, knock or (targets >= 5 and Config.Knockback.CrowdHit or Config.Knockback.Hit))
		hits += 1
		if hits >= targets then
			break
		end
	end
end

-- the goblin furthest along the path within range (the most dangerous one)
local function targetNear(position, range)
	return EnemyService.InRange(position, range)[1]
end

local ABILITIES = {
	Swordmaster = {
		F = function(player, root)
			local weapon = weaponOf(player)
			player:SetAttribute("AttackCooldown", weapon.Cooldown)
			if not ready(player, "AttackReadyAt", weapon.Cooldown) then
				return
			end
			melee(player, root, Hero.Attack.Damage * weapon.Damage, weapon.Range, weapon.Targets, Color3.fromRGB(200, 220, 255))
		end,
		E = function(player, root)
			if not ready(player, "WhirlwindReadyAt", Hero.Whirlwind.Cooldown) then
				return
			end
			local color = Color3.fromRGB(200, 220, 255)
			for i = 0, 2 do
				task.delay(i * 0.08, function()
					Effects.Arc(root.CFrame * CFrame.Angles(0, i * math.pi * 2 / 3, 0), Hero.Whirlwind.Radius * 0.7, color, true)
				end)
			end
			Effects.Ring(root.Position - Vector3.new(0, 2.5, 0), Hero.Whirlwind.Radius, color, 0.45)
			Effects.Particles(root.Position, { Texture = "Smoke", Color = Color3.fromRGB(230, 235, 255), Count = 18, Size = 3,
				EndSize = 2, Speed = 25, Life = 0.5, Spread = 90, LightEmission = 0.3 })
			Sound.Play("Swing", root.Position)
			for _, e in EnemyService.InRange(root.Position, Hero.Whirlwind.Radius) do
				hit(player, e, Hero.Whirlwind.Damage, 4)
			end
		end,
		-- the player's own computer makes the jump, the server waits for the landing
		R = function(player, root)
			if not ready(player, "LeapReadyAt", Hero.Leap.Cooldown) then
				return
			end
			Sound.Play("Swing", root.Position)
			task.delay(0.6, function()
				local r = rootOf(player)
				if not r then
					return
				end
				local ground = r.Position - Vector3.new(0, 2.8, 0)
				Effects.Shockwave(ground, Hero.Leap.Radius, Color3.fromRGB(255, 210, 140))
				Effects.Shards(ground, Hero.Leap.Radius * 0.7, Color3.fromRGB(120, 100, 80), 10, Enum.Material.Slate)
				Effects.Particles(ground + Vector3.new(0, 1, 0), { Texture = "Sparks", Color = Color3.fromRGB(255, 220, 160), Count = 25,
					Size = 1, Speed = 30, Life = 0.5 })
				Sound.Play("Land", ground)
				Sound.Play("Explosion", ground)
				for _, e in EnemyService.InRange(ground, Hero.Leap.Radius) do
					hit(player, e, Hero.Leap.Damage, 6)
					if not e.stats.Boss then
						EnemyService.Freeze(e, 0.6) -- stunned
					end
				end
			end)
		end,
	},
	RuneMage = {
		F = function(player, root)
			local info = Config.Heroes.RuneMage.Bolt
			player:SetAttribute("AttackCooldown", info.Cooldown)
			local target = targetNear(root.Position, info.Range)
			if not target then
				return
			end
			local to = EnemyService.Aim(target, 0.6)
			player:SetAttribute("AimAt", to) -- (the hero turns to it: HeroAnim)
			if not ready(player, "AttackReadyAt", info.Cooldown) then
				return
			end
			local from = gearOrigin(root, to, info.Origin)
			Effects.Particles(from, { Color = Color3.fromRGB(200, 150, 255), Count = 6, Size = 0.8, Speed = 5, Life = 0.3 })
			Sound.Play("Zap", root.Position)
			Effects.Projectile(from, to, Color3.fromRGB(190, 140, 255), 1.1, math.clamp((to - from).Magnitude / 90, 0.1, 0.35), function()
				hit(player, target, info.Damage, 1)
			end)
		end,
		E = function(player, root)
			local info = Config.Heroes.RuneMage.Nova
			if not ready(player, "WhirlwindReadyAt", info.Cooldown) then
				return
			end
			local ground = root.Position - Vector3.new(0, 2.5, 0)
			Effects.Ring(ground, info.Radius, Color3.fromRGB(150, 220, 255), 0.5)
			Effects.Shards(ground + Vector3.new(0, 1, 0), info.Radius, Color3.fromRGB(170, 230, 255), 16, Enum.Material.Ice)
			Effects.Particles(root.Position, { Texture = "Sparkle", Color = Color3.fromRGB(200, 240, 255), Count = 40, Size = 1.4,
				Speed = info.Radius * 2.5, Life = 0.6, Spread = 100, Drag = 3 })
			Effects.Burst(root.Position, info.Radius * 0.4, Color3.fromRGB(200, 240, 255), 0.3, 0.6)
			Sound.Play("Frost", root.Position)
			for _, e in EnemyService.InRange(root.Position, info.Radius) do
				hit(player, e, info.Damage, 2)
				EnemyService.Slow(e, info.Slow, info.SlowTime)
			end
		end,
		R = function(player, root)
			local info = Config.Heroes.RuneMage.Meteor
			-- aim at the goblin with the most friends around it
			local best, bestCount = nil, 0
			for _, e in EnemyService.InRange(root.Position, info.Range) do
				local count = #EnemyService.InRange(e.position, info.Radius)
				if count > bestCount then
					best, bestCount = e, count
				end
			end
			if not best or not ready(player, "LeapReadyAt", info.Cooldown) then
				return
			end
			local spot = best.position
			-- a warning circle on the ground first
			Effects.Ring(spot + Vector3.new(0, 0.3, 0), info.Radius, Color3.fromRGB(255, 80, 40), 0.9)
			local rock = Instance.new("Part")
			rock.Shape = Enum.PartType.Ball
			rock.Size = Vector3.one * 6
			rock.Material = Enum.Material.Basalt
			rock.Color = Color3.fromRGB(70, 40, 30)
			rock.Anchored = true
			rock.CanCollide = false
			rock.CanQuery = false
			rock.Position = spot + Vector3.new(25, 70, 10)
			rock.Parent = workspace:FindFirstChild("Effects") or workspace
			local core = Instance.new("PointLight")
			core.Color = Color3.fromRGB(255, 120, 40)
			core.Range = 30
			core.Brightness = 4
			core.Parent = rock
			local fire = Instance.new("ParticleEmitter")
			fire.Texture = Effects.Textures.Fire
			fire.Color = ColorSequence.new(Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 60, 20))
			fire.LightEmission = 1
			fire.Size = NumberSequence.new(5, 1)
			fire.Lifetime = NumberRange.new(0.4, 0.7)
			fire.Rate = 120
			fire.Speed = NumberRange.new(2, 6)
			fire.Parent = rock
			local smoke = Instance.new("ParticleEmitter")
			smoke.Texture = Effects.Textures.Smoke
			smoke.Color = ColorSequence.new(Color3.fromRGB(60, 50, 50))
			smoke.Size = NumberSequence.new(4, 8)
			smoke.Transparency = NumberSequence.new(0.3, 1)
			smoke.Lifetime = NumberRange.new(0.8, 1.2)
			smoke.Rate = 40
			smoke.Parent = rock
			TweenService:Create(rock, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = spot + Vector3.new(0, 2, 0) }):Play()
			task.delay(0.9, function()
				rock:Destroy()
				Effects.Burst(spot + Vector3.new(0, 2, 0), info.Radius, Color3.fromRGB(255, 120, 40), 0.5)
				Effects.Shockwave(spot, info.Radius * 1.2, Color3.fromRGB(255, 160, 60))
				Effects.Shards(spot + Vector3.new(0, 1, 0), info.Radius * 0.8, Color3.fromRGB(60, 40, 35), 12, Enum.Material.Basalt)
				Effects.Particles(spot + Vector3.new(0, 2, 0), { Texture = "Fire", Color = Color3.fromRGB(255, 180, 60),
					Color2 = Color3.fromRGB(255, 60, 20), Count = 40, Size = 4, EndSize = 0.5, Speed = 30, Life = 0.7 })
				-- burning ground for a moment
				local scorch = Instance.new("Part")
				scorch.Shape = Enum.PartType.Cylinder
				scorch.Size = Vector3.new(0.2, info.Radius * 1.6, info.Radius * 1.6)
				scorch.CFrame = CFrame.new(spot + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.pi / 2)
				scorch.Color = Color3.fromRGB(255, 90, 30)
				scorch.Material = Enum.Material.Neon
				scorch.Transparency = 0.3
				scorch.Anchored = true
				scorch.CanCollide = false
				scorch.CanQuery = false
				scorch.Parent = workspace:FindFirstChild("Effects") or workspace
				TweenService:Create(scorch, TweenInfo.new(2.5), { Transparency = 1 }):Play()
				game:GetService("Debris"):AddItem(scorch, 2.6)
				Sound.Play("Explosion", spot)
				for _, e in EnemyService.InRange(spot, info.Radius) do
					hit(player, e, info.Damage, 5)
					EnemyService.Burn(e, 6, 3, player)
				end
			end)
		end,
	},
	Engineer = {
		F = function(player, root)
			local info = Config.Heroes.Engineer.Wrench
			player:SetAttribute("AttackCooldown", info.Cooldown)
			if not ready(player, "AttackReadyAt", info.Cooldown) then
				return
			end
			melee(player, root, info.Damage, info.Range, info.Targets, Color3.fromRGB(255, 190, 90))
		end,
		E = function(player, root)
			local info = Config.Heroes.Engineer.Overclock
			if not ready(player, "WhirlwindReadyAt", info.Cooldown) then
				return
			end
			Effects.Ring(root.Position - Vector3.new(0, 2.5, 0), info.Radius, Color3.fromRGB(255, 170, 60), 0.6)
			Effects.Particles(root.Position, { Texture = "Sparks", Color = Color3.fromRGB(255, 190, 80), Count = 30, Size = 1,
				Speed = 30, Life = 0.6, Gravity = -20 })
			Sound.Play("Zap", root.Position)
			local count = TowerService.Overclock(root.Position, info.Radius, info.Speed, info.Time)
			Effects.Text(root.Position + Vector3.new(0, 5, 0), "OVERCLOCK x" .. count, Color3.fromRGB(255, 190, 90), 1.2)
		end,
		R = function(player, root)
			local info = Config.Heroes.Engineer.Turret
			if not ready(player, "LeapReadyAt", info.AbilityCooldown) then
				return
			end
			local spot = root.Position + root.CFrame.LookVector * 4
			TowerService.SpawnTurret(player, Vector3.new(spot.X, (Ground.At(spot.X, spot.Z)), spot.Z), info)
			Sound.Play("Build", spot)
		end,
	},
}

ABILITIES.BeastHunter = {
	F = function(player, root)
		local info = Config.Heroes.BeastHunter.Shot
		player:SetAttribute("AttackCooldown", info.Cooldown)
		local target = targetNear(root.Position, info.Range)
		if not target then
			return
		end
		local to = EnemyService.Aim(target, 0.6)
		player:SetAttribute("AimAt", to) -- (the hero turns to it: HeroAnim)
		if not ready(player, "AttackReadyAt", info.Cooldown) then
			return
		end
		local from = gearOrigin(root, to, info.Origin)
		Effects.Projectile(from, to, Color3.fromRGB(240, 230, 180), 0.45,
			math.clamp((to - from).Magnitude / 140, 0.08, 0.25), function()
				hit(player, target, info.Damage)
			end)
	end,
	E = function(player, root)
		local info = Config.Heroes.BeastHunter.Net
		-- throw it on the biggest group in range
		local best, bestCount = nil, 0
		for _, e in EnemyService.InRange(root.Position, info.Range) do
			local count = #EnemyService.InRange(e.position, info.Radius)
			if count > bestCount then
				best, bestCount = e, count
			end
		end
		if not best or not ready(player, "WhirlwindReadyAt", info.Cooldown) then
			return
		end
		local spot = best.position
		Effects.Projectile(root.Position + Vector3.new(0, 2, 0), spot + Vector3.new(0, 1, 0), Color3.fromRGB(200, 190, 150), 1.2, 0.25)
		task.delay(0.25, function()
			-- a rope grid that drops onto the goblins and stays while they're held
			local net = Instance.new("Model")
			net.Name = "Net"
			local size = info.Radius * 1.8
			for i = -3, 3 do
				for _, dirX in { true, false } do
					local rope = Instance.new("Part")
					rope.Anchored = true
					rope.CanCollide = false
					rope.CanQuery = false
					rope.Color = Color3.fromRGB(190, 170, 120)
					rope.Material = Enum.Material.Fabric
					rope.Size = dirX and Vector3.new(size, 0.2, 0.2) or Vector3.new(0.2, 0.2, size)
					rope.Position = spot + (dirX and Vector3.new(0, 1.5, i * size / 7) or Vector3.new(i * size / 7, 1.5, 0))
					rope.Parent = net
				end
			end
			net.Parent = workspace:FindFirstChild("Effects") or workspace
			game:GetService("Debris"):AddItem(net, info.Time)
			Effects.Ring(spot + Vector3.new(0, 0.5, 0), info.Radius, Color3.fromRGB(200, 190, 150), 0.6)
			for _, e in EnemyService.InRange(spot, info.Radius) do
				if e.stats.Boss then
					EnemyService.Slow(e, 0.4, info.Time)
				else
					EnemyService.Freeze(e, info.Time)
				end
			end
		end)
	end,
	R = function(player, root)
		local info = Config.Heroes.BeastHunter.Wolf
		if not ready(player, "LeapReadyAt", info.Cooldown) then
			return
		end
		-- a grey wolf that stays next to the hero and bites goblins nearby
		local wolf = Instance.new("Model")
		wolf.Name = "Wolf"
		local function wp(props)
			local p = Instance.new("Part")
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			for k, v in props do
				p[k] = v
			end
			p.Parent = wolf
			return p
		end
		local fur = Color3.fromRGB(120, 120, 130)
		local body = wp({ Name = "Body", Size = Vector3.new(1.4, 1.4, 3), Color = fur, Material = Enum.Material.SmoothPlastic })   -- (Fabric read near black from behind)
		local head = wp({ Name = "Head", Size = Vector3.new(1.1, 1.1, 1.3), Color = Color3.fromRGB(135, 135, 145),
			Material = Enum.Material.SmoothPlastic })   -- (Fabric read near black from behind)
		wolf.PrimaryPart = body
		-- legs, ears, snout, tail and glowing eyes (offsets from the body)
		local extras = {}
		local function extra(props, offset)
			extras[wp(props)] = offset
		end
		for _, x in { -0.45, 0.45 } do
			for _, z in { -1, 1 } do
				extra({ Size = Vector3.new(0.35, 1, 0.35), Color = fur }, CFrame.new(x, -1, z))
			end
			extra({ Size = Vector3.new(0.3, 0.5, 0.2), Color = fur }, CFrame.new(x * 0.8, 1.3, -1.5))
			extra({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.25, Color = Color3.fromRGB(120, 220, 255),
				Material = Enum.Material.Neon }, CFrame.new(x * 0.6, 0.65, -2.3))
		end
		extra({ Size = Vector3.new(0.6, 0.5, 0.7), Color = Color3.fromRGB(100, 100, 110) }, CFrame.new(0, 0.3, -2.6))
		extra({ Size = Vector3.new(0.3, 0.3, 1.4), Color = fur }, CFrame.new(0, 0.6, 2) * CFrame.Angles(math.rad(35), 0, 0))
		Effects.Particles(root.Position, { Texture = "Smoke", Color = Color3.fromRGB(200, 200, 210), Count = 12, Size = 2,
			Speed = 8, Life = 0.6, LightEmission = 0 })
		wolf.Parent = workspace:FindFirstChild("Effects") or workspace
		Sound.Play("Land", root.Position)
		local ends = Clock.now + info.Time
		local nextBite = 0
		task.spawn(function()
			while Clock.now < ends and wolf.Parent do
				local r = rootOf(player)
				if not r then
					break
				end
				local pos = r.Position + r.CFrame.RightVector * -3 + Vector3.new(0, -2.2, 0)
				local target = targetNear(r.Position, info.Range)
				if target then
					pos = target.position + Vector3.new(1.5, 0.7, 1.5)
					if Clock.now >= nextBite then
						nextBite = Clock.now + info.Every
						hit(player, target, info.Damage)
					end
				end
				local look = target and target.position or (pos + r.CFrame.LookVector)
				body.CFrame = CFrame.lookAt(pos, Vector3.new(look.X, pos.Y, look.Z))
				head.CFrame = body.CFrame * CFrame.new(0, 0.5, -1.8)
				for part, offset in extras do
					part.CFrame = body.CFrame * offset
				end
				task.wait()
			end
			Effects.Burst(body.Position, 3, Color3.fromRGB(150, 150, 160), 0.3)
			wolf:Destroy()
		end)
	end,
}

-- cooldowns of each hero's E and R, for the screen
local function abilityCooldowns(heroId)
	if heroId == "RuneMage" then
		local h = Config.Heroes.RuneMage
		return h.Nova.Cooldown, h.Meteor.Cooldown
	elseif heroId == "Engineer" then
		local h = Config.Heroes.Engineer
		return h.Overclock.Cooldown, h.Turret.AbilityCooldown
	elseif heroId == "BeastHunter" then
		local h = Config.Heroes.BeastHunter
		return h.Net.Cooldown, h.Wolf.Cooldown
	end
	return Hero.Whirlwind.Cooldown, Hero.Leap.Cooldown
end

-- slot "F", "E" or "R" (public for the autotest)
local function useAbility(player, slot)
	local root = rootOf(player)
	if not root then
		return
	end
	if State.Get("Mode") == "Pacifist" and State.Get("State") ~= "Lobby" then
		return -- challenge: hands off!
	end
	local heroId = selectedId(player)
	local ability = ABILITIES[heroId] and ABILITIES[heroId][slot]
	if ability then
		ability(player, root)
	end
end

-------------------------------------------------------------------------------
-- hero select and stat points
-------------------------------------------------------------------------------
local function selectHero(player, heroId)
	local profile = DataService.Get(player)
	if not profile or not Config.Heroes[heroId] then
		return false, "Unknown hero"
	end
	if State.Get("State") == "Wave" then
		return false, "Wait for the break between waves"
	end
	local info = Config.Heroes[heroId]
	if info.UnlockWins and (profile.Wins or 0) < info.UnlockWins then
		return false, info.UnlockText or "Locked"
	end
	profile.SelectedHero = heroId
	publish(player)
	local e, r = abilityCooldowns(heroId)
	player:SetAttribute("CooldownE", e)
	player:SetAttribute("CooldownR", r)
	HeroService.Reset(player)
	if player.Character then
		giveWeapon(player, player.Character)
		giveNameTag(player, player.Character)
	end
	return true
end

local function spendPoint(player, statId)
	local data = heroData(player)
	if not data then
		return false, "Still loading"
	end
	local valid = false
	for _, s in Config.StatPoints do
		valid = valid or s.Id == statId
	end
	if not valid then
		return false, "Unknown stat"
	end
	if (data.Level - 1) - pointsUsed(data) <= 0 then
		return false, "No free points. Level up to get more"
	end
	data.Points[statId] = (data.Points[statId] or 0) + 1
	publish(player)
	return true
end

-- Rebirth: a max-level hero goes back to level 1 for a permanent bonus
local function rebirth(player)
	local data = heroData(player)
	local profile = DataService.Get(player)
	if not data or not profile then
		return false, "Still loading"
	end
	if data.Level < Config.HeroMaxLevel then
		return false, "Reach level " .. Config.HeroMaxLevel .. " first"
	end
	if State.Get("State") == "Wave" then
		return false, "Wait for the break between waves"
	end
	data.Level, data.Xp, data.Points = 1, 0, {}
	profile.Rebirths = (profile.Rebirths or 0) + 1
	profile.Owned.Swords.Starforged = true
	DataService.Publish(player)
	publish(player)
	task.spawn(DataService.Save, player)
	Remotes.Notify:FireAllClients(player.DisplayName .. " was reborn! (Rebirth " .. profile.Rebirths .. ")", Color3.fromRGB(255, 240, 160))
	return true, profile.Rebirths
end

local function spendAscension(player, perkId)
	local profile = DataService.Get(player)
	if not profile or not Config.FindById(Config.AscensionPerks, perkId) then
		return false, "Unknown perk"
	end
	local asc = ascensionOf(profile)
	if asc.Points - ascensionSpent(asc) <= 0 then
		return false, "No Ascension Points"
	end
	asc.Spent[perkId] = (asc.Spent[perkId] or 0) + 1
	HeroService.RefreshStats(player)
	return true
end

local function resetPoints(player)
	local data = heroData(player)
	local profile = DataService.Get(player)
	if not data or not profile then
		return false, "Still loading"
	end
	if pointsUsed(data) == 0 then
		return false, "Nothing to reset"
	end
	local cost = data.Level < Config.FreeStatResetBelow and 0 or data.Level * Config.StatResetGoldPerLevel
	if profile.Gold < cost then
		return false, "Reset costs " .. cost .. " gold"
	end
	profile.Gold -= cost
	data.Points = {}
	DataService.Publish(player)
	publish(player)
	return true, cost
end

-------------------------------------------------------------------------------
-- start
-------------------------------------------------------------------------------
-- the speed button changed (GameService): heroes walk faster with the fight (Config.HeroSpeedUp)
HeroService.UseAbility = useAbility

function HeroService.ApplySpeed()
	local walk = Hero.WalkSpeed * Config.HeroWalkScale(Clock.scale)
	for _, player in Players:GetPlayers() do
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.WalkSpeed = walk
		end
	end
end

function HeroService.Start()
	Remotes.HeroAttack.OnServerEvent:Connect(function(player)
		useAbility(player, "F")
	end)
	Remotes.HeroWhirlwind.OnServerEvent:Connect(function(player)
		useAbility(player, "E")
	end)
	Remotes.HeroLeap.OnServerEvent:Connect(function(player)
		useAbility(player, "R")
	end)
	Remotes.SelectHero.OnServerInvoke = selectHero
	Remotes.SpendPoint.OnServerInvoke = spendPoint
	Remotes.ResetPoints.OnServerInvoke = resetPoints
	Remotes.Rebirth.OnServerInvoke = rebirth
	Remotes.SpendAscension.OnServerInvoke = spendAscension
	PetService.OnPetChanged = HeroService.RefreshStats

	ItemService.OnGearChanged = HeroService.RefreshStats
	local pendingLooks = {}
	local function refreshLook(player)
		if pendingLooks[player] then
			return
		end
		pendingLooks[player] = true
		task.defer(function()
			pendingLooks[player] = nil
			if player.Character then
				giveWeapon(player, player.Character)
			end
		end)
	end
	task.spawn(function()
		ServerStorage:WaitForChild("ArtModels").ChildAdded:Connect(function(model)
			if model.Name:match("^gear_") then
				for _, player in Players:GetPlayers() do
					refreshLook(player)
				end
			end
		end)
	end)

	local appearanceAttributes = { "WeaponType", "WeaponRarity", "WornHelmet", "WornArmor", "MightRank" }
	for _, slot in GearLooks.Slots do
		table.insert(appearanceAttributes, "Equipped" .. slot.Field)
	end
	table.insert(DataService.OnLoaded, function(player)
		publish(player)
		local e, r = abilityCooldowns(selectedId(player))
		player:SetAttribute("CooldownE", e)
		player:SetAttribute("CooldownR", r)
		if player.Character then
			giveWeapon(player, player.Character)
			giveNameTag(player, player.Character)
		end
	end)

	local function onPlayer(player)
		HeroService.Reset(player)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
		-- a new look picked in the shop or new gear: swap the weapon right away
		for _, attr in appearanceAttributes do
			player:GetAttributeChangedSignal(attr):Connect(function()
				refreshLook(player)
			end)
		end
		for _, attr in { "EquippedTitle", "HeroLevel", "Rebirths", "PassVIP", "Might" } do
			player:GetAttributeChangedSignal(attr):Connect(function()
				if player.Character then
					giveNameTag(player, player.Character)
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end

	RunService.Heartbeat:Connect(function(dt)
		-- rainbow weapons
		local hue = (os.clock() * 0.4) % 1
		for part in rainbowParts do
			if part.Parent then
				part.Color = Color3.fromHSV(hue, 1, 1)
			else
				rainbowParts[part] = nil
			end
		end
		-- goblins hurt heroes that stand in their way (and swing at them: Bashing, for MonsterAnim)
		local gameDt = dt * Clock.scale
		local bashing = {}
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if root then
				local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
				local flat = Vector3.new(root.Position.X, 0, root.Position.Z)
				local hurt = 0
				for _, e in EnemyService.GetActive() do
					-- (a boss winding up its charge or staggering from a broken one is the opening: it doesn't hurt by touch;
					-- the training knight never does)
					local opening = e.charging or (e.weakUntil and Clock.now < e.weakUntil) or e.stats.Dummy
					if not e.dead and not opening
						and (Vector3.new(e.position.X, 0, e.position.Z) - flat).Magnitude < 2.5 + e.stats.Size * 0.6 then
						hurt += (Config.ContactDamage[e.name] or 5) * gameDt
						bashing[e] = true
					end
				end
				if hurt > 0 then
					humanoid:TakeDamage(hurt)
				end
			end
		end
		for _, e in EnemyService.GetActive() do
			if e.rigged then
				-- (a hero in its way, or the wall it is stopped at: the barricade branch sets e.bashing)
				EnemyService.SetBashing(e, bashing[e] or e.bashing == true)
				EnemyService.SetPileRow(e, e.pileRow)
			end
		end
	end)
end

return HeroService
