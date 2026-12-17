-- Film rig (test/film.project.json only): drives one fixed route so every take films the same shots.
-- The client asks for each step with FilmCue; marks are printed as "[FILM] <unix ms> <name>" to cut the clip.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local GameService = require(Server.GameService)
local TowerService = require(Server.TowerService)
local DataService = require(Server.DataService)
local State = require(Server.State)
local EnemyService = require(Server.EnemyService)
local Config = require(ReplicatedStorage.Shared.Config)
local cue = ReplicatedStorage.FilmCue

local function mark(name)
	print("[FILM]", DateTime.now().UnixTimestampMillis, name)
end

local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
local function profile()
	local deadline = os.clock() + 20
	while not DataService.Get(player) and os.clock() < deadline do
		task.wait(0.2)
	end
	local p = DataService.Get(player)
	-- a newcomer's save: the film shows what a first-time player sees
	return p
end
profile()

local filmTargets = {}
local filmAvatar = nil   -- (the player's own avatar, kept for the sets film's avatar changes)
cue.OnServerEvent:Connect(function(sender, step, arg)
	if sender ~= player then
		return
	end
	mark(step)
	if step == "StartRun" then
		State.Set("Map", arg or "CursedForest")
		GameService.StartRun()
		cue:FireClient(player, "RunReady")
	elseif step == "Mana" then
		State.AddGold(2000)
	elseif step == "Own" then
		-- the film shows every defender's levels: unlock them for this test save only
		local p = DataService.Get(player)
		if p then
			p.Owned.Towers = p.Owned.Towers or {}
			for _, kind in Config.TowerOrder do
				p.Owned.Towers[kind] = true
			end
			-- (2026-12-08) a themed tower skin on every defender (film.ps1 -Skin frostfall): ReplicatedStorage.FilmSkin
			local theme = ReplicatedStorage:FindFirstChild("FilmSkin") and ReplicatedStorage.FilmSkin.Value or ""
			if theme ~= "" then
				local Store = require(ReplicatedStorage.Shared.Store)
				p.Owned.Skins = p.Owned.Skins or {}
				p.Equipped.Skins = p.Equipped.Skins or {}
				for id, skin in Store.Skins do
					if skin.Theme == theme then
						p.Owned.Skins[id] = true
						p.Equipped.Skins[skin.Target] = id
					end
				end
				mark("skin " .. theme)
			end
		end
	elseif step == "Avatar" then
		-- (2026-12-13, helm fit) the hero's avatar changed for the sets film: own, bighead (head 1.4x), longhair, bald
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			filmAvatar = filmAvatar or humanoid:GetAppliedDescription()
			local d = filmAvatar:Clone()
			if arg == "longhair" then
				d.HairAccessory = "16630147"   -- (Beautiful Hair for Beautiful People: long hair past the shoulders)
			elseif arg == "puffyhair" then
				d.HairAccessory = "376548738"   -- (a tall, full hairdo)
			elseif arg == "bald" then
				d.HairAccessory = ""
				d.HatAccessory = ""
			end
			local ok, err = pcall(function()
				humanoid:ApplyDescription(d)
			end)
			local scale = humanoid:FindFirstChild("HeadScale")
			if scale then
				scale.Value = arg == "bighead" and 1.4 or 1
			end
			-- (widebody: a broad, tall body, for the armor fit)
			for name, v in { BodyWidthScale = 1.3, BodyDepthScale = 1.2, BodyHeightScale = 1.15 } do
				local s = humanoid:FindFirstChild(name)
				if s then
					s.Value = arg == "widebody" and v or 1
				end
			end
			task.wait(1.5)
			local names = {}
			for _, a in character:GetChildren() do
				if a:IsA("Accessory") then
					table.insert(names, a.Name)
				end
			end
			local head = character:FindFirstChild("Head")
			mark(string.format("avatar %s applied %s %s head %s accessories [%s]", tostring(arg), tostring(ok), tostring(err or ""),
				head and tostring(head.Size) or "?", table.concat(names, ", ")))
		end
		cue:FireClient(player, "AvatarReady")
	elseif step == "Targets" then
		-- (2026-11-27, shot clips) standing targets beside the tower so every level's clip has shots: two training
		-- knights at arg (a list of positions), cleared by "ClearTargets"
		filmTargets = filmTargets or {}
		for _, pos in arg do
			table.insert(filmTargets, EnemyService.SpawnDummy(pos, Vector3.new(0, 0, 1)))
		end
	elseif step == "ClearTargets" then
		-- (training knights don't die from damage (they stand back up): marked dead, so the enemy loop removes them;
		-- left standing they crept into the next towers' outline shots, film ar1b)
		for _, e in filmTargets or {} do
			e.health = 0
			e.dead = true
		end
		filmTargets = {}
	elseif step == "Defenders" then
		-- a few defenders along the path, near the hero, for the wave shot
		local pts = Config.Path
		local placed = 0
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local dir = (b - a).Unit
			local side = Vector3.new(-dir.Z, 0, dir.X)
			for _, k in { -10, 10 } do
				if placed < 6 then
					local kind = Config.TowerOrder[placed % #Config.TowerOrder + 1]
					if TowerService.Place(player, kind, a:Lerp(b, 0.5) + side * k) then
						placed += 1
					end
				end
			end
		end
		cue:FireClient(player, "DefendersReady")
	elseif step == "OpenArcher" then
		-- one archer standing on open ground in plain daylight (2026-11-23: his colours are checked against the painting
		-- in open light, not under a tower roof)
		local art = game:GetService("ServerStorage"):FindFirstChild("ArtModels")
		local src = art and art:FindFirstChild("ranger_archer")
		if src then
			local m = src:Clone()
			m.Name = "OpenArcher"
			local _, size = m:GetBoundingBox()
			m:ScaleTo(m:GetScale() * 3.2 / size.Y)
			local hit = workspace:Raycast(arg + Vector3.new(0, 50, 0), Vector3.new(0, -200, 0))
			local ground = hit and hit.Position.Y or arg.Y
			local _, s2 = m:GetBoundingBox()
			m:PivotTo(CFrame.new(arg.X, ground, arg.Z))
			local cf, s3 = m:GetBoundingBox()
			m:PivotTo(m:GetPivot() + Vector3.new(0, ground - (cf.Position.Y - s3.Y / 2), 0))
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
				end
			end
			m.Parent = workspace
		end
		-- the Baby Dragon beside him (2026-11-24 brightness check: is the game's light the same for every painted
		-- asset?), facing the same way
		local dragon = art and art:FindFirstChild("pet_babydragon")
		if dragon then
			local d = dragon:Clone()
			d.Name = "OpenDragon"
			local _, sz = d:GetBoundingBox()
			d:ScaleTo(d:GetScale() * 2.2 / sz.Y)
			local hit2 = workspace:Raycast(arg + Vector3.new(3, 50, 0), Vector3.new(0, -200, 0))
			local g2 = hit2 and hit2.Position.Y or arg.Y
			d:PivotTo(CFrame.new(arg.X + 3, g2, arg.Z))
			local cf2, s4 = d:GetBoundingBox()
			d:PivotTo(d:GetPivot() + Vector3.new(0, g2 - (cf2.Position.Y - s4.Y / 2), 0))
			for _, x in d:GetDescendants() do
				if x:IsA("BasePart") then
					x.Anchored = true
				end
			end
			d.Parent = workspace
		end
		cue:FireClient(player, "OpenArcherReady")
	elseif step == "Showcase" then
		-- (2026-12-08, the Tripo upload) three pets on the team, then the hero in a faction set (arg: the set id)
		local Remotes = require(ReplicatedStorage.Shared.Remotes)
		local PetService = require(Server.PetService)
		if arg == "pets" then
			for _, kind in { "BabyDragon", "EmberFox", "Slimey" } do
				PetService.Give(player, kind, 1)
			end
			local p = DataService.Get(player)
			local pets = p and p.Pets or {}
			for i = math.max(1, #pets - 2), #pets do
				pcall(Remotes.EquipPet.OnServerInvoke, player, pets[i].id or pets[i].Id)
			end
		elseif arg == "calibration" then
			-- (gear fit judge calibration, coordinator 2026-12-14) known-perfect gear: the set's helm and armour taken
			-- off and a helm and armour built from parts round THIS avatar's own head and torso boxes (a great helm of
			-- blocks 5 % off the head with a face opening; a breastplate and a belt over the torso). The judge's scores for
			-- these set the bar the real gear is held to. The weapon stays.
			local character = player.Character
			local head = character and character:FindFirstChild("Head")
			local torso = character and character:FindFirstChild("UpperTorso")
			local lower = character and character:FindFirstChild("LowerTorso")
			if head and torso and lower then
				for _, part in character:GetChildren() do
					local w = part:IsA("BasePart") and part.Name == "HeroWeapon" and part:FindFirstChildOfClass("WeldConstraint")
					local arm = w and (w.Part0.Name:match("LowerArm$") or w.Part0.Name:match("UpperArm$")
						or w.Part0.Name:match("UpperLeg$") or w.Part0.Name:match("LowerLeg$"))
					if w and (w.Part0 == head or w.Part0 == torso or w.Part0 == lower or arm) then
						part:Destroy()
					end
				end
				for _, part in { torso, lower, character:FindFirstChild("LeftLowerArm"), character:FindFirstChild("RightLowerArm"),
					character:FindFirstChild("LeftUpperArm"), character:FindFirstChild("RightUpperArm"),
					character:FindFirstChild("LeftUpperLeg"), character:FindFirstChild("RightUpperLeg"),
					character:FindFirstChild("LeftLowerLeg"), character:FindFirstChild("RightLowerLeg") } do
					if part and part:GetAttribute("ArmourHidden") then
						part.Transparency = part:GetAttribute("ArmourHidden")
						part:SetAttribute("ArmourHidden", nil)
					end
				end
				for _, acc in character:GetChildren() do
					local handle = acc:IsA("Accessory") and acc:FindFirstChild("Handle")
					if handle and (handle:FindFirstChild("HairAttachment") or handle:FindFirstChild("HatAttachment")) then
						handle.Transparency = 1
					end
				end
				local function piece(size, cf, shape, color)
					local p = Instance.new("Part")
					p.Shape = shape or Enum.PartType.Block
					p.Size = size
					p.CFrame = cf
					p.Material = Enum.Material.Metal
					p.Color = color or Color3.fromRGB(150, 155, 165)
					p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.Anchored = false, false, false, true, true
					p.Parent = workspace
					return p
				end
				local function attach(p, limb)
					p.Anchored = false
					p.Name = "CalibrationGear"
					local w = Instance.new("WeldConstraint")
					w.Part0, w.Part1, w.Parent = limb, p, p
					p.Parent = character
				end
				-- the helm: a great helm of blocks round the head's box, 5 % off it: a top plate a hair above the head,
				-- side and back walls down to the jaw, a brow band and cheek guards round a face opening (fit15: a CSG
				-- cylinder came out twice the head's height; blocks are exact)
				local hs, hc = head.Size, head.CFrame
				local g, t = 0.05 * hs.X, 0.08 * hs.X
				local W, D = hs.X + 2 * g, hs.Z + 2 * g     -- the inside
				local top = hs.Y / 2 + g
				local bottom = -hs.Y / 2 + 0.02 * hs.Y
				local wall = top - bottom
				local metal = Color3.fromRGB(150, 155, 165)
				local function plate(size, x, y, z)
					attach(piece(size, hc * CFrame.new(x, y, z), nil, metal), head)
				end
				plate(Vector3.new(W + 2 * t, t, D + 2 * t), 0, top + t / 2, 0)
				for _, side in { -1, 1 } do
					plate(Vector3.new(t, wall, D + 2 * t), side * (W + t) / 2, (top + bottom) / 2, 0)
				end
				plate(Vector3.new(W, wall, t), 0, (top + bottom) / 2, (D + t) / 2)
				local brow = 0.2 * hs.Y   -- (fit16 judge: "the face opening crowds the eyes" at 0.3)
				plate(Vector3.new(W, brow, t), 0, top - brow / 2, -(D + t) / 2)
				local cheek = 0.12 * W
				for _, side in { -1, 1 } do
					plate(Vector3.new(cheek, wall - brow, t), side * (W - cheek) / 2, (bottom + top - brow) / 2, -(D + t) / 2)
				end
				-- the armour: a breastplate over the upper torso and a belt over the lower, a little bigger all round
				local ts = torso.Size
				-- (fit16 judge: "the chest plate projects past the torso at the sides" at 1.08 x 1.25: now a skin's breadth over it,
				-- and a darker steel than the helm, so the two read as two pieces)
				attach(piece(Vector3.new(ts.X * 1.03, ts.Y * 1.0, ts.Z * 1.12), torso.CFrame, nil, Color3.fromRGB(120, 125, 135)), torso)
				local ls = lower.Size
				attach(piece(Vector3.new(ls.X * 1.04, ls.Y * 0.9, ls.Z * 1.14), lower.CFrame, nil, Color3.fromRGB(110, 80, 55)), lower)
				-- (2026-12-14, shoulder pads) a cap of 2 plates on each upper arm: a plate on its top a little wider and
				-- deeper than the arm, and one down its outer side (as HeroService PAD_WIDTH, PAD_DEPTH, PAD_LIFT)
				for _, side in { "Left", "Right" } do
					local arm = character:FindFirstChild(side .. "UpperArm")
					if arm then
						local a = arm.Size
						local out = side == "Left" and -1 or 1
						local t = 0.12 * a.X
						local w, dz = a.X * 1.3, a.Z * 1.2
						local cx = out * (w - a.X) / 2
						attach(piece(Vector3.new(w, t, dz), arm.CFrame * CFrame.new(cx, a.Y / 2 + t / 2, 0), nil,
							Color3.fromRGB(140, 145, 155)), arm)
						local drop = a.Y * 0.55
						attach(piece(Vector3.new(t, drop, dz), arm.CFrame * CFrame.new(cx + out * (w / 2 - t / 2), a.Y / 2 - drop / 2 + t, 0),
							nil, Color3.fromRGB(140, 145, 155)), arm)
					end
				end
				-- (2026-12-14, bracers) a sleeve of 4 plates round each forearm, its inside 1.08 x the arm, 0.72 of its
				-- length, ending a hair above the wrist (as HeroService BRACER_ROOM, BRACER_LENGTH)
				for _, name in { "LeftLowerArm", "RightLowerArm" } do
					local arm = character:FindFirstChild(name)
					if arm then
						local a = arm.Size
						local bw, bd, bt, len = a.X * 1.08, a.Z * 1.08, 0.12 * a.X, a.Y * 0.72
						local cy = -a.Y / 2 + len / 2 + 0.03 * a.Y
						local function sleeve(size, x, z)
							attach(piece(size, arm.CFrame * CFrame.new(x, cy, z), nil, Color3.fromRGB(135, 140, 150)), arm)
						end
						for _, side in { -1, 1 } do
							sleeve(Vector3.new(bt, len, bd + 2 * bt), side * (bw + bt) / 2, 0)
							sleeve(Vector3.new(bw, len, bt), 0, side * (bd + bt) / 2)
						end
					end
				end
				-- (2026-12-15, leg guards) a sleeve of 4 plates round each thigh and shin, its inside 1.04 x the leg,
				-- 0.9 of its length (the leg guards' box)
				for _, name in { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } do
					local leg = character:FindFirstChild(name)
					if leg then
						local a = leg.Size
						local bw, bd, bt, len = a.X * 1.04, a.Z * 1.04, 0.1 * a.X, a.Y * 0.9
						local function sleeve(size, x, z)
							attach(piece(size, leg.CFrame * CFrame.new(x, 0, z), nil, Color3.fromRGB(130, 135, 145)), leg)
						end
						for _, side in { -1, 1 } do
							sleeve(Vector3.new(bt, len, bd + 2 * bt), side * (bw + bt) / 2, 0)
							sleeve(Vector3.new(bw, len, bt), 0, side * (bd + bt) / 2)
						end
					end
				end
			end
		else
			-- (the calibration gear off again: an avatar change keeps the character, fit16 filmed the next avatars'
			-- sets under the calibration blocks)
			if player.Character then
				for _, part in player.Character:GetChildren() do
					if part.Name == "CalibrationGear" then
						part:Destroy()
					end
				end
			end
			-- (2026-12-15: a film of one set showed it again after the calibration: the same value changed nothing, the
			-- calibration had taken the gear off; cleared first, so the gear is put on again)
			for _, field in { "Sword", "ArmorSkin", "HelmSkin", "BootSkin", "AmuletSkin" } do
				if player:GetAttribute("Equipped" .. field) == arg then
					player:SetAttribute("Equipped" .. field, nil)
				end
			end
			task.wait(0.3)
			for _, field in { "Sword", "ArmorSkin", "HelmSkin", "BootSkin", "AmuletSkin" } do
				player:SetAttribute("Equipped" .. field, arg)
			end
		end
		task.wait(2)
		cue:FireClient(player, "ShowcaseReady")
	elseif step == "Done" then
		pcall(function()
			game:GetService("StudioTestService"):EndTest("film done")
		end)
	end
end)
mark("server ready")
