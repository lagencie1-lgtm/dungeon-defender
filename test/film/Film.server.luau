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
		else
			for _, field in { "Sword", "ArmorSkin", "HelmSkin" } do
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
