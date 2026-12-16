-- Guilds (2026-12-16): make or join a guild of up to 20 players, 3 weekly guild quests, and one shared weekly
-- goal with 5 reward steps that every member opens for themself. The guild board in the Outpost shows the week's
-- top guilds. Numbers and word lists: Config.Guild. Screen: client/Guild.client.luau. Spec: docs/guilds.md.
--
-- Where things are saved (DataStore "Guilds_v1", shared by every server of the game and the Trading Plaza):
--   g_<code>  the guild: name, crest, leader, members, this week's points and last week's
--   n_<name>  the name is taken (-> code), so two guilds never share a name
--   m_<user>  which guild a player is in (-> code): the truth for membership, read on join
-- Ordered stores: GuildWeek_<week> (points this week, the board and the join list), GuildNew_v1 (newest guilds).
-- The player's own save keeps only profile.Guild = { Quests = this week's guild quests, Claimed = opened steps }.
--
-- Points are added on this server first and written once a minute (FlushSeconds) with UpdateAsync, which also
-- reads back what the other servers added. In Studio everything stays in memory (tests never make real guilds).
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local QuestService = require(script.Parent.QuestService)
local UnitService = require(script.Parent.UnitService)

local G = Config.Guild
local GuildService = {}

-------------------------------------------------------------------------------
-- storage: the DataStore, or memory in Studio / when DataStores are off
-------------------------------------------------------------------------------
local useMemory = RunService:IsStudio()
local store
if not useMemory then
	local ok = pcall(function()
		store = DataStoreService:GetDataStore("Guilds_v1")
	end)
	useMemory = not ok or store == nil
end
local memKeys = {}
local memOrdered = {}
GuildService.UsesMemory = useMemory

local function deepCopy(t)
	if type(t) ~= "table" then
		return t
	end
	local c = {}
	for k, v in t do
		c[k] = deepCopy(v)
	end
	return c
end

local function dsGet(key)
	if useMemory then
		return true, deepCopy(memKeys[key])
	end
	local ok, value = pcall(function()
		return store:GetAsync(key)
	end)
	return ok, value
end

-- fn(old) returns the new value, or nil to leave it as it is. Returns ok, the value now saved.
local function dsUpdate(key, fn)
	if useMemory then
		local new = fn(deepCopy(memKeys[key]))
		if new ~= nil then
			memKeys[key] = deepCopy(new)
		end
		return true, deepCopy(memKeys[key])
	end
	local kept
	local ok, value = pcall(function()
		return store:UpdateAsync(key, function(old)
			local new = fn(old)
			kept = new == nil and old or new
			return new
		end)
	end)
	if ok and value == nil then
		value = kept
	end
	return ok, value
end

local function dsRemove(key)
	if useMemory then
		memKeys[key] = nil
		return true
	end
	return (pcall(function()
		store:RemoveAsync(key)
	end))
end

local orderedStores = {}
local function ordered(name)
	if not orderedStores[name] then
		orderedStores[name] = DataStoreService:GetOrderedDataStore(name)
	end
	return orderedStores[name]
end

local function orderedSet(name, key, value)
	if useMemory then
		memOrdered[name] = memOrdered[name] or {}
		memOrdered[name][key] = value
		return
	end
	pcall(function()
		ordered(name):SetAsync(key, math.floor(value))
	end)
end

local function orderedRemove(name, key)
	if useMemory then
		if memOrdered[name] then
			memOrdered[name][key] = nil
		end
		return
	end
	pcall(function()
		ordered(name):RemoveAsync(key)
	end)
end

-- the n highest: { { key, value } }
local function orderedTop(name, n)
	local list = {}
	if useMemory then
		for key, value in memOrdered[name] or {} do
			table.insert(list, { key, value })
		end
		table.sort(list, function(a, b)
			return a[2] > b[2]
		end)
		while #list > n do
			table.remove(list)
		end
		return list
	end
	pcall(function()
		local page = ordered(name):GetSortedAsync(false, n):GetCurrentPage()
		for _, entry in page do
			table.insert(list, { entry.key, entry.value })
		end
	end)
	return list
end

-------------------------------------------------------------------------------
-- state on this server
-------------------------------------------------------------------------------
local guildOf = {} -- [player] = code
local records = {} -- [code] = the guild as last read or written
local readAt = {} -- [code] = os.clock() of that read
local pending = {} -- [code] = { Total = n, By = { [userId] = n } } not yet written
local lastAction = {} -- [player] = os.clock() of the last join/leave/make
local lastBrowse = {} -- [player] = os.clock()
local stepTold = {} -- [code] = the highest step this server already announced this week

local function week()
	return Config.GuildWeek()
end

local function uid(player)
	return tostring(player.UserId)
end

-- a new week: this week's points move to Last (so a step reached last week can still be opened)
local function rollWeek(rec)
	local now = week()
	if rec.Week ~= now then
		if rec.Week == now - 1 then
			rec.Last = { Week = rec.Week, Points = rec.Points or 0, Contrib = rec.Contrib or {} }
		elseif not (rec.Last and rec.Last.Week == now - 1) then
			rec.Last = nil
		end
		rec.Week = now
		rec.Points = 0
		rec.Contrib = {}
	end
	return rec
end

local function remember(code, rec)
	if rec then
		rollWeek(rec)
		records[code] = rec
		readAt[code] = os.clock()
	end
end

-- reads a guild (from this server's copy when it is younger than maxAge seconds)
local function getRecord(code, maxAge)
	if records[code] and readAt[code] and os.clock() - readAt[code] < (maxAge or 0) then
		return records[code]
	end
	local ok, rec = dsGet("g_" .. code)
	if ok and type(rec) == "table" and not rec.Disbanded then
		remember(code, rec)
		return records[code]
	end
	if ok then
		-- (the guild is gone)
		records[code] = nil
		return nil
	end
	return records[code] -- (no answer: the copy we have, if any)
end

local function profileGuild(player)
	local profile = DataService.Get(player)
	if not profile then
		return nil
	end
	if type(profile.Guild) ~= "table" then
		profile.Guild = {}
	end
	local pg = profile.Guild
	if type(pg.Claimed) ~= "table" then
		pg.Claimed = {}
	end
	-- only this week's and last week's opened steps are kept
	for key in pg.Claimed do
		local w = tonumber(key)
		if not w or w < week() - 1 then
			pg.Claimed[key] = nil
		end
	end
	if type(pg.Quests) ~= "table" or pg.Quests.Week ~= week() then
		-- the same 3 guild quests for everyone this week
		local rng = Random.new(week() * 7919 + 17)
		local pool = table.clone(G.Quests)
		local list = {}
		for _ = 1, math.min(G.QuestsPerWeek, #pool) do
			local info = table.remove(pool, rng:NextInteger(1, #pool))
			table.insert(list, { Id = info.Id, Progress = 0, Claimed = false })
		end
		pg.Quests = { Week = week(), List = list }
	end
	return pg
end

local function membersOnline(code)
	local list = {}
	for player, c in guildOf do
		if c == code and player.Parent == Players then
			table.insert(list, player)
		end
	end
	return list
end

-- a guildmate plays in this server: points x FriendBonus
local function friendBonus(player)
	local code = guildOf[player]
	if not code then
		return false
	end
	for other, c in guildOf do
		if other ~= player and c == code and other.Parent == Players then
			return true
		end
	end
	return false
end

-- the guild's points this week including what this server has not written yet
local function pointsNow(code, rec)
	local p = pending[code]
	return (rec and rec.Points or 0) + (p and p.Total or 0)
end

local function myPointsNow(code, rec, userId)
	local p = pending[code]
	return ((rec and rec.Contrib and rec.Contrib[userId]) or 0) + ((p and p.By[userId]) or 0)
end

-------------------------------------------------------------------------------
-- what the screen shows
-------------------------------------------------------------------------------
local function stepsView(points, myPoints, claimed)
	local list = {}
	for i, step in G.Steps do
		local state
		if claimed and claimed[tostring(i)] then
			state = "Claimed"
		elseif points < step.At then
			state = "Locked"
		elseif myPoints < G.ClaimMin then
			state = "NeedPoints"
		else
			state = "Ready"
		end
		list[i] = state
	end
	return list
end

local function view(player)
	local pg = profileGuild(player)
	if not pg then
		return nil
	end
	local code = guildOf[player]
	local rec = code and records[code]
	local quests = {}
	for i, q in pg.Quests.List do
		quests[i] = { Id = q.Id, Progress = q.Progress, Claimed = q.Claimed }
	end
	local v = { InGuild = rec ~= nil, Week = week(), Quests = quests, ClaimMin = G.ClaimMin,
		CreateGold = G.CreateGold, CreateWins = G.CreateWins, ResetIn = 7 * 86400 - (os.time() - 4 * 86400) % (7 * 86400) }
	if not rec then
		return v
	end
	local me = uid(player)
	local online = {}
	for _, p in Players:GetPlayers() do
		online[uid(p)] = true
	end
	local members = {}
	for id, m in rec.Members or {} do
		table.insert(members, { UserId = id, Name = m.Name, Points = myPointsNow(code, rec, id), Leader = id == rec.Leader,
			Online = online[id] == true, Joined = m.Joined or 0 })
	end
	table.sort(members, function(a, b)
		if a.Points ~= b.Points then
			return a.Points > b.Points
		end
		return a.Joined < b.Joined
	end)
	local points = pointsNow(code, rec)
	local mine = myPointsNow(code, rec, me)
	v.Guild = { Id = code, Name = rec.Name, Emblem = rec.Emblem, Colour = rec.Colour, Count = rec.Count or #members,
		Leader = rec.Leader == me, Members = members, Points = points }
	v.MyPoints = mine
	v.FriendBonus = friendBonus(player)
	v.Steps = stepsView(points, mine, pg.Claimed[tostring(week())])
	if rec.Last and rec.Last.Week == week() - 1 then
		local lastMine = (rec.Last.Contrib and rec.Last.Contrib[me]) or 0
		local lastSteps = stepsView(rec.Last.Points or 0, lastMine, pg.Claimed[tostring(week() - 1)])
		-- only shown while something from last week is still waiting
		for _, state in lastSteps do
			if state == "Ready" then
				v.Last = { Points = rec.Last.Points or 0, MyPoints = lastMine, Steps = lastSteps }
				break
			end
		end
	end
	return v
end

local function publish(player)
	local v = view(player)
	if not v then
		return
	end
	Remotes.Guild:FireClient(player, v)
	-- the red dot on the Guild button: steps to open and guild quests to claim
	local ready = 0
	for _, state in v.Steps or {} do
		if state == "Ready" then
			ready += 1
		end
	end
	for _, state in (v.Last and v.Last.Steps) or {} do
		if state == "Ready" then
			ready += 1
		end
	end
	if v.InGuild then
		for _, q in v.Quests do
			local info = Config.FindById(G.Quests, q.Id)
			if info and not q.Claimed and q.Progress >= info.Goal then
				ready += 1
			end
		end
	end
	player:SetAttribute("GuildReady", ready)
	player:SetAttribute("GuildName", v.Guild and v.Guild.Name or "")
end

-- for play events (a kill, a wave): the screen updates at most once a second, not once per kill
local dirty = {}
local function publishSoon(player)
	dirty[player] = true
end

local function publishGuild(code)
	for _, player in membersOnline(code) do
		publish(player)
	end
end

local function notify(player, text, good)
	Remotes.Notify:FireClient(player, text, good and Color3.fromRGB(255, 220, 90) or Color3.fromRGB(255, 140, 140))
end

-------------------------------------------------------------------------------
-- points
-------------------------------------------------------------------------------
local function announceSteps(code)
	local rec = records[code]
	if not rec then
		return
	end
	local points = pointsNow(code, rec)
	local reached = 0
	for i, step in G.Steps do
		if points >= step.At then
			reached = i
		end
	end
	local told = stepTold[code]
	if not told or told.Week ~= week() then
		-- first look this week on this server: don't announce steps reached before
		stepTold[code] = { Week = week(), Step = reached }
		return
	end
	if reached > told.Step then
		told.Step = reached
		for _, player in membersOnline(code) do
			notify(player, "Your guild reached goal step " .. reached .. "! Open it on the Guild screen", true)
		end
	end
end

function GuildService.AddPoints(player, amount)
	local code = guildOf[player]
	if not code or amount <= 0 then
		return
	end
	if friendBonus(player) then
		amount *= G.FriendBonus
	end
	amount = math.floor(amount + 0.5)
	local p = pending[code] or { Total = 0, By = {} }
	pending[code] = p
	p.Total += amount
	p.By[uid(player)] = (p.By[uid(player)] or 0) + amount
	announceSteps(code)
	publishSoon(player)
end

-- writes this server's points for one guild and reads back everyone else's
local function flush(code)
	local p = pending[code]
	pending[code] = nil
	local ok, rec = dsUpdate("g_" .. code, function(old)
		if type(old) ~= "table" or old.Disbanded then
			return nil
		end
		rollWeek(old)
		if p then
			old.Points = (old.Points or 0) + p.Total
			for id, n in p.By do
				if old.Members and old.Members[id] then
					old.Contrib[id] = (old.Contrib[id] or 0) + n
				end
			end
		end
		old.Active = os.time()
		return old
	end)
	if not ok then
		-- the write failed: keep the points for the next try
		if p then
			local now = pending[code] or { Total = 0, By = {} }
			now.Total += p.Total
			for id, n in p.By do
				now.By[id] = (now.By[id] or 0) + n
			end
			pending[code] = now
		end
		return
	end
	if type(rec) ~= "table" or rec.Disbanded then
		-- the guild is gone (its last member left from another server)
		records[code] = nil
		for _, player in membersOnline(code) do
			guildOf[player] = nil
			publish(player)
		end
		return
	end
	remember(code, rec)
	orderedSet("GuildWeek_" .. week(), code, rec.Points or 0)
	-- someone removed from another server finds out here
	for _, player in membersOnline(code) do
		if not (rec.Members and rec.Members[uid(player)]) then
			guildOf[player] = nil
			notify(player, "You are no longer in " .. tostring(rec.Name), false)
		end
	end
	announceSteps(code)
	publishGuild(code)
end

-------------------------------------------------------------------------------
-- quests: playing counts (QuestService.OnAdd gets every quest event)
-------------------------------------------------------------------------------
local function onQuestEvent(player, kind, amount)
	amount = amount or 1
	local pts = G.Points[kind]
	if pts and guildOf[player] then
		GuildService.AddPoints(player, pts * amount)
	end
	if not guildOf[player] then
		return
	end
	local pg = profileGuild(player)
	if not pg then
		return
	end
	local changed = false
	for _, q in pg.Quests.List do
		if q.Id == kind and not q.Claimed then
			local info = Config.FindById(G.Quests, q.Id)
			if info and q.Progress < info.Goal then
				q.Progress = math.min(info.Goal, q.Progress + amount)
				changed = true
				if q.Progress >= info.Goal then
					notify(player, "Guild quest done: " .. string.format(info.Text, info.Goal) .. "! Claim it", true)
				end
			end
		end
	end
	if changed then
		publishSoon(player)
	end
end

local function claimQuest(player, index)
	local pg = profileGuild(player)
	local code = guildOf[player]
	if not pg or not code then
		return false, "Join a guild first"
	end
	local q = pg.Quests.List[tonumber(index) or 0]
	local info = q and Config.FindById(G.Quests, q.Id)
	if not info then
		return false, "No such quest"
	end
	if q.Claimed then
		return false, "Already claimed"
	end
	if q.Progress < info.Goal then
		return false, "Not done yet"
	end
	q.Claimed = true
	DataService.AddGold(player, info.Gold)
	-- the quest's points go into the guild's weekly goal (no friend bonus on top: it is a fixed reward)
	local p = pending[code] or { Total = 0, By = {} }
	pending[code] = p
	p.Total += info.Points
	p.By[uid(player)] = (p.By[uid(player)] or 0) + info.Points
	announceSteps(code)
	publish(player)
	return true, info.Gold, info.Points
end

-- opens one step of the weekly goal ("Now" = this week, "Last" = last week)
local function claimStep(player, which, index)
	local pg = profileGuild(player)
	local code = guildOf[player]
	local rec = code and records[code]
	index = tonumber(index)
	local step = index and G.Steps[index]
	if not pg or not rec then
		return false, "Join a guild first"
	end
	if not step then
		return false, "No such step"
	end
	local me = uid(player)
	local w, points, mine
	if which == "Last" then
		if not (rec.Last and rec.Last.Week == week() - 1) then
			return false, "Nothing from last week"
		end
		w, points, mine = week() - 1, rec.Last.Points or 0, (rec.Last.Contrib and rec.Last.Contrib[me]) or 0
	else
		w, points, mine = week(), pointsNow(code, rec), myPointsNow(code, rec, me)
	end
	local key = tostring(w)
	pg.Claimed[key] = pg.Claimed[key] or {}
	if pg.Claimed[key][tostring(index)] then
		return false, "Already opened"
	end
	if points < step.At then
		return false, "Your guild needs " .. step.At .. " points for this step"
	end
	if mine < G.ClaimMin then
		return false, "Earn " .. G.ClaimMin .. " guild points yourself first (you have " .. mine .. ")"
	end
	pg.Claimed[key][tostring(index)] = true
	DataService.AddGold(player, step.Gold or 0)
	DataService.AddGems(player, step.Gems or 0)
	if step.Scrolls then
		UnitService.AddScrolls(player, step.Scrolls)
	end
	publish(player)
	return true, step
end

-------------------------------------------------------------------------------
-- join, make, leave
-------------------------------------------------------------------------------
local function busy(player)
	local t = lastAction[player]
	if t and os.clock() - t < G.ActionCooldown then
		return true
	end
	lastAction[player] = os.clock()
	return false
end

local function newCode()
	local letters = G.CodeLetters
	local out = {}
	for _ = 1, G.CodeLength do
		local i = math.random(1, #letters)
		table.insert(out, letters:sub(i, i))
	end
	return table.concat(out)
end

local function cleanCode(text)
	if type(text) ~= "string" then
		return nil
	end
	local code = string.upper((text:gsub("[^%w]", "")))
	if #code ~= G.CodeLength then
		return nil
	end
	for i = 1, #code do
		if not G.CodeLetters:find(code:sub(i, i), 1, true) then
			return nil
		end
	end
	return code
end

local function setMember(player, code)
	local ok = dsUpdate("m_" .. uid(player), function()
		return code
	end)
	return ok
end

local function join(player, text)
	if guildOf[player] then
		return false, "Leave your guild first"
	end
	local code = cleanCode(text)
	if not code then
		return false, "A guild code has " .. G.CodeLength .. " letters and numbers"
	end
	if busy(player) then
		return false, "One moment"
	end
	local why
	local ok, rec = dsUpdate("g_" .. code, function(old)
		why = nil -- (UpdateAsync can run this more than once)
		if type(old) ~= "table" or old.Disbanded then
			why = "No guild has that code"
			return nil
		end
		old.Members = old.Members or {}
		if old.Members[uid(player)] then
			return old
		end
		if (old.Count or 0) >= G.MaxMembers then
			why = "That guild is full (" .. G.MaxMembers .. " players)"
			return nil
		end
		rollWeek(old)
		old.Members[uid(player)] = { Name = player.DisplayName, Joined = os.time() }
		old.Count = (old.Count or 0) + 1
		return old
	end)
	if not ok then
		return false, "Guilds can't be reached right now. Try again in a minute"
	end
	if why then
		return false, why
	end
	setMember(player, code)
	guildOf[player] = code
	remember(code, rec)
	for _, other in membersOnline(code) do
		if other ~= player then
			notify(other, player.DisplayName .. " joined your guild!", true)
		end
	end
	publishGuild(code)
	return true, rec.Name
end

local function create(player, n1, n2, n3, emblem, colour)
	if guildOf[player] then
		return false, "Leave your guild first"
	end
	local profile = DataService.Get(player)
	if not profile then
		return false, "Still loading"
	end
	if (profile.Wins or 0) < G.CreateWins then
		return false, "Win a map first, then you can make a guild (anyone can join one)"
	end
	if (profile.Gold or 0) < G.CreateGold then
		return false, "Making a guild costs " .. G.CreateGold .. " gold"
	end
	local name = Config.GuildName(tonumber(n1), tonumber(n2), tonumber(n3))
	emblem, colour = tonumber(emblem), tonumber(colour)
	if not name or not (emblem and G.Emblems[emblem]) or not (colour and G.Colours[colour]) then
		return false, "Pick a name and a crest"
	end
	if busy(player) then
		return false, "One moment"
	end
	local code = newCode()
	local nameKey = "n_" .. string.lower((name:gsub("%s", "_")))
	local taken = false
	local ok = dsUpdate(nameKey, function(old)
		taken = false
		if old ~= nil then
			taken = true
			return nil
		end
		return code
	end)
	if not ok then
		return false, "Guilds can't be reached right now. Try again in a minute"
	end
	if taken then
		return false, "That name is taken. Change one word"
	end
	local rec
	for _ = 1, 5 do
		local clash = false
		local made
		ok, made = dsUpdate("g_" .. code, function(old)
			clash = false
			if old ~= nil then
				clash = true
				return nil
			end
			return { Id = code, Name = name, Words = { tonumber(n1), tonumber(n2), tonumber(n3) }, Emblem = emblem,
				Colour = colour, Leader = uid(player), Members = { [uid(player)] = { Name = player.DisplayName, Joined = os.time() } },
				Count = 1, Week = week(), Points = 0, Contrib = {}, Created = os.time(), Active = os.time() }
		end)
		if ok and not clash then
			rec = made
			break
		end
		code = newCode()
	end
	if not rec then
		dsRemove(nameKey)
		return false, "Guilds can't be reached right now. Try again in a minute"
	end
	-- (the name points at the code that was really used)
	dsUpdate(nameKey, function()
		return code
	end)
	profile.Gold -= G.CreateGold
	DataService.Publish(player)
	setMember(player, code)
	guildOf[player] = code
	remember(code, rec)
	orderedSet("GuildNew_v1", code, os.time())
	orderedSet("GuildWeek_" .. week(), code, 0)
	publish(player)
	return true, code
end

-- takes one member out of a guild (leave or remove). Returns ok, the guild after it, whether it is now empty
local function removeMember(code, userId)
	local empty = false
	local ok, rec = dsUpdate("g_" .. code, function(old)
		empty = false
		if type(old) ~= "table" or old.Disbanded or not (old.Members and old.Members[userId]) then
			return nil
		end
		rollWeek(old)
		old.Members[userId] = nil
		old.Contrib[userId] = nil
		old.Count = math.max(0, (old.Count or 1) - 1)
		if old.Count == 0 then
			old.Disbanded = true
			empty = true
		elseif old.Leader == userId then
			-- the longest-standing member leads now
			local best, bestAt
			for id, m in old.Members do
				if not bestAt or (m.Joined or 0) < bestAt then
					best, bestAt = id, m.Joined or 0
				end
			end
			old.Leader = best
		end
		return old
	end)
	if ok then
		dsRemove("m_" .. userId)
		if empty and type(rec) == "table" then
			dsRemove("n_" .. string.lower((tostring(rec.Name):gsub("%s", "_"))))
			orderedRemove("GuildNew_v1", code)
			orderedRemove("GuildWeek_" .. week(), code)
		end
	end
	return ok, rec, empty
end

local function leave(player)
	local code = guildOf[player]
	if not code then
		return false, "You are not in a guild"
	end
	if busy(player) then
		return false, "One moment"
	end
	-- this server's unwritten points for the guild go in first
	flush(code)
	local ok, rec, empty = removeMember(code, uid(player))
	if not ok then
		return false, "Guilds can't be reached right now. Try again in a minute"
	end
	guildOf[player] = nil
	if empty then
		records[code] = nil
	else
		remember(code, rec)
		for _, other in membersOnline(code) do
			notify(other, player.DisplayName .. " left your guild", false)
		end
		publishGuild(code)
	end
	publish(player)
	return true
end

local function leaderOnly(player)
	local code = guildOf[player]
	local rec = code and records[code]
	if not rec then
		return nil, "You are not in a guild"
	end
	if rec.Leader ~= uid(player) then
		return nil, "Only the guild leader can do that"
	end
	return code
end

local function kick(player, targetId)
	local code, why = leaderOnly(player)
	if not code then
		return false, why
	end
	targetId = tostring(targetId)
	if targetId == uid(player) then
		return false, "Use Leave to leave your guild"
	end
	if busy(player) then
		return false, "One moment"
	end
	local ok, rec = removeMember(code, targetId)
	if not ok then
		return false, "Guilds can't be reached right now. Try again in a minute"
	end
	remember(code, rec)
	for other, c in guildOf do
		if c == code and uid(other) == targetId then
			guildOf[other] = nil
			notify(other, "You are no longer in " .. tostring(rec and rec.Name), false)
			publish(other)
		end
	end
	publishGuild(code)
	return true
end

local function makeLeader(player, targetId)
	local code, why = leaderOnly(player)
	if not code then
		return false, why
	end
	targetId = tostring(targetId)
	if busy(player) then
		return false, "One moment"
	end
	local ok, rec = dsUpdate("g_" .. code, function(old)
		if type(old) ~= "table" or old.Disbanded or old.Leader ~= uid(player) or not (old.Members and old.Members[targetId]) then
			return nil
		end
		old.Leader = targetId
		return old
	end)
	if not ok then
		return false, "Guilds can't be reached right now. Try again in a minute"
	end
	remember(code, rec)
	publishGuild(code)
	return rec.Leader == targetId
end

-------------------------------------------------------------------------------
-- the list of guilds to join: guilds playing on this server first, then this week's busiest, then the newest
-------------------------------------------------------------------------------
local browseCache, browseAt = nil, 0
local function browse(player)
	local t = lastBrowse[player]
	if t and os.clock() - t < 3 and browseCache then
		return browseCache
	end
	lastBrowse[player] = os.clock()
	local here = {}
	for _, code in guildOf do
		here[code] = true
	end
	if browseCache and os.clock() - browseAt < 30 then
		-- (cached list, but which guilds play here changes: mark them fresh)
		for _, row in browseCache do
			row.Here = here[row.Id] == true
		end
		return browseCache
	end
	local codes, seen = {}, {}
	local function add(code)
		if code and not seen[code] and #codes < 20 then
			seen[code] = true
			table.insert(codes, code)
		end
	end
	for code in here do
		add(code)
	end
	for _, entry in orderedTop("GuildWeek_" .. week(), 12) do
		add(entry[1])
	end
	for _, entry in orderedTop("GuildNew_v1", 12) do
		add(entry[1])
	end
	local rows = {}
	for _, code in codes do
		local rec = getRecord(code, 120)
		if rec and not rec.Disbanded then
			table.insert(rows, { Id = code, Name = rec.Name, Emblem = rec.Emblem, Colour = rec.Colour, Count = rec.Count or 1,
				Points = pointsNow(code, rec), Here = here[code] == true })
		end
	end
	table.sort(rows, function(a, b)
		if a.Here ~= b.Here then
			return a.Here
		end
		local fullA, fullB = a.Count >= G.MaxMembers, b.Count >= G.MaxMembers
		if fullA ~= fullB then
			return fullB
		end
		return a.Points > b.Points
	end)
	browseCache, browseAt = rows, os.clock()
	return rows
end

-------------------------------------------------------------------------------
-- the guild board in the Outpost (OutpostKeep builds it: GuildBoard.Board.Text)
-------------------------------------------------------------------------------
local function updateBoard()
	local hub = workspace:FindFirstChild("Outpost")
	local board = hub and hub:FindFirstChild("GuildBoard")
	local text = board and board:FindFirstChild("Board") and board.Board:FindFirstChild("Text")
	if not text then
		return
	end
	local lines = { "GUILDS THIS WEEK" }
	for i, entry in orderedTop("GuildWeek_" .. week(), 5) do
		local rec = getRecord(entry[1], 600)
		if rec then
			table.insert(lines, string.format("%d. %s  %d", i, rec.Name, pointsNow(entry[1], rec)))
		end
	end
	if #lines == 1 then
		table.insert(lines, "No guild has points yet")
	end
	table.insert(lines, "Walk up: join or make a guild")
	text.Text = table.concat(lines, "\n")
end

-------------------------------------------------------------------------------
-- joining the game, leaving it
-------------------------------------------------------------------------------
local function onLoaded(player)
	task.spawn(function()
		profileGuild(player)
		local ok, code = dsGet("m_" .. uid(player))
		if ok and type(code) == "string" then
			local rec = getRecord(code, 0)
			if rec and rec.Members and rec.Members[uid(player)] then
				-- keep the shown name fresh (a player can change their display name)
				if rec.Members[uid(player)].Name ~= player.DisplayName then
					rec.Members[uid(player)].Name = player.DisplayName
					dsUpdate("g_" .. code, function(old)
						if type(old) == "table" and old.Members and old.Members[uid(player)] then
							old.Members[uid(player)].Name = player.DisplayName
							return old
						end
						return nil
					end)
				end
				guildOf[player] = code
				for _, other in membersOnline(code) do
					if other ~= player then
						notify(other, player.DisplayName .. " from your guild is here: +" ..
							math.floor((G.FriendBonus - 1) * 100 + 0.5) .. "% guild points while you play together", true)
						publish(other)
					end
				end
			elseif ok then
				-- removed while away, or the guild is gone
				dsRemove("m_" .. uid(player))
			end
		end
		if player.Parent == Players then
			publish(player)
		end
	end)
end

local function onLeaving(player)
	local code = guildOf[player]
	guildOf[player] = nil
	lastAction[player] = nil
	lastBrowse[player] = nil
	dirty[player] = nil
	if code then
		task.spawn(flush, code)
		for _, other in membersOnline(code) do
			publish(other) -- (the guildmate bonus may have ended)
		end
	end
end

-------------------------------------------------------------------------------
local ACTIONS = {
	Get = function(player)
		return true, view(player)
	end,
	Browse = function(player)
		return true, browse(player)
	end,
	Join = join,
	Create = create,
	Leave = leave,
	Kick = kick,
	Leader = makeLeader,
	ClaimStep = claimStep,
	ClaimQuest = claimQuest,
}

-- the autotest calls these directly
GuildService.Actions = ACTIONS
GuildService.Flush = flush
GuildService.GuildOf = function(player)
	return guildOf[player]
end
GuildService.Record = function(code)
	return records[code]
end
GuildService.UpdateBoard = updateBoard

function GuildService.Start()
	Remotes.GuildAction.OnServerInvoke = function(player, action, ...)
		local fn = type(action) == "string" and ACTIONS[action]
		if not fn then
			return false, "Unknown action"
		end
		if not DataService.Get(player) then
			return false, "Still loading"
		end
		return fn(player, ...)
	end
	table.insert(QuestService.OnAdd, onQuestEvent)
	table.insert(DataService.OnLoaded, onLoaded)
	Players.PlayerRemoving:Connect(onLeaving)
	task.spawn(function()
		while true do
			task.wait(G.FlushSeconds)
			local codes = {}
			for _, code in guildOf do
				codes[code] = true
			end
			for code in pending do
				codes[code] = true
			end
			for code in codes do
				flush(code)
			end
			updateBoard()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local list = dirty
			dirty = {}
			for player in list do
				if player.Parent == Players then
					publish(player)
				end
			end
		end
	end)
	task.delay(8, updateBoard)
	game:BindToClose(function()
		for code in pending do
			flush(code)
		end
	end)
end

return GuildService
