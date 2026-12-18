-- The game's shared numbers (wave, portal health...) and each player's own run mana and Build Points.
-- Shared numbers live as attributes on ReplicatedStorage.GameState so every player's screen can show them.
--
-- Co-op (docs/coop.md, Config.Coop): every player has their OWN mana (player attribute "Mana") and their own
-- Build Points ("BuildUsed"/"BuildMax"), and owns the defenders they build. Kill and wave mana are a team payout:
-- the team earns more with more players (like monster health, Config.HealthPerExtraPlayer) and it is split evenly
-- between the players who are playing (a player who is away gets no share until they are back).
-- GameState "Gold", "BuildUsed" and "BuildMax" stay as the team's totals (the old names, so tools and tests that
-- read them keep working).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Config = require(ReplicatedStorage.Shared.Config)

local State = {}

local folder = ReplicatedStorage:FindFirstChild("GameState") or Instance.new("Folder")
folder.Name = "GameState"
folder.Parent = ReplicatedStorage

local COOP = Config.Coop
local carry = {} -- [player] = mana fraction not paid yet (so a split never loses mana to rounding)
local lastSeen = {} -- [player] = os.clock() of their last input (Remotes.Here, building, moving)
local usedBy = {} -- [player or false] = Build Points used (false = a defender with no player, from tools)

local function isPlayer(p)
	return typeof(p) == "Instance" and p:IsA("Player") and p.Parent == Players
end

local function players()
	return Players:GetPlayers()
end

-- the share of a solo run's mana and Build Points that EACH player gets with n players
-- (the team gets more, like the monsters' health; each one gets less than solo)
function State.Share(n)
	n = math.max(1, n or #players())
	return (1 + COOP.TeamExtra * (n - 1)) / n
end

local function syncTotals()
	local list = players()
	if #list == 0 then
		return
	end
	local mana, used, max = 0, 0, 0
	for _, p in list do
		mana += p:GetAttribute("Mana") or 0
		used += p:GetAttribute("BuildUsed") or 0
		max += p:GetAttribute("BuildMax") or 0
	end
	used += usedBy[false] or 0
	folder:SetAttribute("Gold", mana)
	folder:SetAttribute("BuildUsed", used)
	folder:SetAttribute("BuildMax", max)
end

function State.Get(key)
	return folder:GetAttribute(key)
end

-- (tools and tests set "Gold"/"BuildMax"/"BuildUsed" for the team: every player gets that value)
function State.Set(key, value)
	local list = players()
	if #list > 0 and (key == "Gold" or key == "BuildMax" or (key == "BuildUsed" and value == 0)) then
		for _, p in list do
			p:SetAttribute(key == "Gold" and "Mana" or key, value)
		end
		if key == "BuildUsed" then
			table.clear(usedBy)
		end
		syncTotals()
		return
	end
	if key == "BuildUsed" and value == 0 then
		table.clear(usedBy)
	end
	folder:SetAttribute(key, value)
end

-------------------------------------------------------------------------------
-- mana
-------------------------------------------------------------------------------
function State.ManaOf(player)
	if isPlayer(player) then
		return player:GetAttribute("Mana") or 0
	end
	return folder:GetAttribute("Gold") or 0
end

-- mana for one player (a refund, their pet's find)
function State.GiveMana(player, amount)
	if not isPlayer(player) then
		State.AddGold(amount)
		return
	end
	player:SetAttribute("Mana", (player:GetAttribute("Mana") or 0) + amount)
	syncTotals()
end

function State.IsAway(player)
	if #players() <= 1 then
		return false -- (solo: never away; the team is you)
	end
	return os.clock() - (lastSeen[player] or 0) > COOP.AwayAfter
end

-- the team payout (kills, wave bonus, a pet's find for the team): grows with the team, split evenly between the
-- players who are playing
function State.AddGold(amount)
	local list = players()
	if #list == 0 then
		folder:SetAttribute("Gold", (folder:GetAttribute("Gold") or 0) + amount)
		return
	end
	local here = {}
	for _, p in list do
		if not State.IsAway(p) then
			table.insert(here, p)
		end
	end
	if #here == 0 then
		here = list
	end
	local each = amount * State.Share(#list) * #list / #here
	for _, p in here do
		local exact = each + (carry[p] or 0)
		local whole = math.floor(exact)
		carry[p] = exact - whole
		if whole ~= 0 then
			p:SetAttribute("Mana", (p:GetAttribute("Mana") or 0) + whole)
		end
	end
	syncTotals()
end

-- pay from this player's own mana (a non-player, from tools: the richest player pays)
function State.TrySpend(amount, player)
	local list = players()
	if not isPlayer(player) then
		if #list == 0 then
			local gold = folder:GetAttribute("Gold") or 0
			if gold < amount then
				return false
			end
			folder:SetAttribute("Gold", gold - amount)
			return true
		end
		table.sort(list, function(a, b)
			return (a:GetAttribute("Mana") or 0) > (b:GetAttribute("Mana") or 0)
		end)
		player = list[1]
	end
	local mana = player:GetAttribute("Mana") or 0
	if mana < amount then
		return false
	end
	player:SetAttribute("Mana", mana - amount)
	State.Seen(player)
	syncTotals()
	return true
end

-------------------------------------------------------------------------------
-- Build Points: each player has their own share
-------------------------------------------------------------------------------
-- can `owner` build a defender of `points`? -> ok, used, limit
function State.BuildRoom(owner, points)
	if isPlayer(owner) then
		local used, limit = owner:GetAttribute("BuildUsed") or 0, owner:GetAttribute("BuildMax") or Config.BuildLimit
		return used + points <= limit, used, limit
	end
	local used, limit = folder:GetAttribute("BuildUsed") or 0, folder:GetAttribute("BuildMax") or Config.BuildLimit
	return used + points <= limit, used, limit
end

function State.AddBuild(owner, points)
	if isPlayer(owner) then
		owner:SetAttribute("BuildUsed", math.max(0, (owner:GetAttribute("BuildUsed") or 0) + points))
	else
		usedBy[false] = math.max(0, (usedBy[false] or 0) + points)
		if #players() == 0 then
			folder:SetAttribute("BuildUsed", usedBy[false])
		end
	end
	syncTotals()
end

local function buildShare(n)
	return math.ceil(Config.BuildLimit * State.Share(n) - 1e-6)
end

-- a player joined or left: everybody's Build Points share follows the team size
local function reshare()
	local list = players()
	for _, p in list do
		p:SetAttribute("BuildMax", buildShare(#list))
	end
	syncTotals()
end

-- a new run: everyone's start mana and Build Points (GameService.StartGame)
function State.ResetRun(startGold)
	local list = players()
	table.clear(usedBy)
	table.clear(carry)
	local each = math.floor(startGold * math.max(State.Share(#list), COOP.MinStartShare))
	for _, p in list do
		p:SetAttribute("Mana", each)
		p:SetAttribute("BuildUsed", 0)
		p:SetAttribute("BuildMax", buildShare(#list))
		State.Seen(p)
	end
	if #list == 0 then
		folder:SetAttribute("Gold", startGold)
		folder:SetAttribute("BuildUsed", 0)
		folder:SetAttribute("BuildMax", Config.BuildLimit)
	end
	syncTotals()
end

-------------------------------------------------------------------------------
-- who is playing
-------------------------------------------------------------------------------
function State.Seen(player)
	if isPlayer(player) then
		lastSeen[player] = os.clock()
		if player:GetAttribute("Away") then
			player:SetAttribute("Away", nil)
		end
	end
end

local leaveHooks = {}
-- fn(leaver, heir): the leaver's defenders go to `heir` (TowerService)
function State.OnLeave(fn)
	table.insert(leaveHooks, fn)
end

local function inRun()
	local s = folder:GetAttribute("State")
	return s == "Wave" or s == "Break"
end

function State.Start()
	local Remotes = require(ReplicatedStorage.Shared.Remotes)
	Remotes.Here.OnServerEvent:Connect(State.Seen)
	-- tap a teammate on the team strip: give them Config.Coop.Give of your mana
	Remotes.GiveMana.OnServerInvoke = function(player, target)
		if not inRun() then
			return false, "Only during a run"
		end
		if not isPlayer(target) or target == player then
			return false, "Pick a teammate"
		end
		if not State.TrySpend(COOP.Give, player) then
			return false, "Not enough mana"
		end
		State.GiveMana(target, COOP.Give)
		Remotes.Notify:FireClient(target, player.DisplayName .. " gave you " .. COOP.Give .. " mana", Color3.fromRGB(170, 150, 255))
		return true
	end
	Players.PlayerAdded:Connect(function(player)
		State.Seen(player)
		if inRun() then
			-- joining a run: the team's average mana, so they can build right away
			local list, total = players(), 0
			for _, p in list do
				if p ~= player then
					total += p:GetAttribute("Mana") or 0
				end
			end
			player:SetAttribute("Mana", math.floor(total / math.max(1, #list - 1)))
			player:SetAttribute("BuildUsed", 0)
		end
		reshare()
	end)
	Players.PlayerRemoving:Connect(function(player)
		local mana = player:GetAttribute("Mana") or 0
		local used = player:GetAttribute("BuildUsed") or 0
		player:SetAttribute("Mana", 0)
		player:SetAttribute("BuildUsed", 0)
		player:SetAttribute("BuildMax", 0)
		carry[player], lastSeen[player] = nil, nil
		task.defer(syncTotals)
		local rest = {}
		for _, p in players() do
			if p ~= player then
				table.insert(rest, p)
			end
		end
		if #rest == 0 or not inRun() then
			return
		end
		-- their defenders go to the player who is playing with the most free Build Points; their mana is split
		table.sort(rest, function(a, b)
			local awayA, awayB = State.IsAway(a), State.IsAway(b)
			if awayA ~= awayB then
				return not awayA
			end
			return (a:GetAttribute("BuildMax") or 0) - (a:GetAttribute("BuildUsed") or 0)
				> (b:GetAttribute("BuildMax") or 0) - (b:GetAttribute("BuildUsed") or 0)
		end)
		local heir = rest[1]
		heir:SetAttribute("BuildUsed", (heir:GetAttribute("BuildUsed") or 0) + used)
		for _, fn in leaveHooks do
			task.spawn(fn, player, heir)
		end
		local each = math.floor(mana / #rest)
		for _, p in rest do
			p:SetAttribute("Mana", (p:GetAttribute("Mana") or 0) + each)
		end
		-- (the bigger share leaves the team, so the rest get more Build Points; never below what they hold)
		local share = math.ceil(Config.BuildLimit * State.Share(#rest) - 1e-6)
		for _, p in rest do
			p:SetAttribute("BuildMax", math.max(share, p:GetAttribute("BuildUsed") or 0))
		end
		syncTotals()
	end)
	-- moving counts as playing too; mark who is away (their screen says so)
	task.spawn(function()
		local lastPos = {}
		while true do
			task.wait(5)
			for _, p in players() do
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if root then
					local was = lastPos[p]
					if was and (root.Position - was).Magnitude > 3 then
						State.Seen(p)
					end
					lastPos[p] = root.Position
				end
				local away = inRun() and State.IsAway(p) or nil
				if p:GetAttribute("Away") ~= away then
					p:SetAttribute("Away", away)
					if away then
						require(ReplicatedStorage.Shared.Remotes).Notify:FireClient(p,
							"You're away, so your team gets your mana share. Move or tap to get it back",
							Color3.fromRGB(255, 200, 120))
					end
				end
			end
			for p in lastPos do
				if p.Parent ~= Players then
					lastPos[p] = nil
				end
			end
		end
	end)
end

return State
