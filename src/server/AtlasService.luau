-- The Mastery Atlas (stars on every map and difficulty) and the ranked season ladder. Rules and numbers in
-- shared/Atlas.luau. Save data:
--   profile.Atlas  = { Stars = { ["CursedForest/Hard"] = star bits }, Claimed = { ["15"] = true } }
--   profile.Ranked = { Id = season id, Points = n }; the best bracket ever is kept as a title
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")

local Config = require(ReplicatedStorage.Shared.Config)
local Store = require(ReplicatedStorage.Shared.Store)
local Atlas = require(ReplicatedStorage.Shared.Atlas)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local SeasonService = require(script.Parent.SeasonService)

local AtlasService = {}

-------------------------------------------------------------------------------
-- the Atlas
-------------------------------------------------------------------------------
local function atlasOf(profile)
	local a = profile.Atlas
	if type(a) ~= "table" then
		a = { Stars = {}, Claimed = {} }
		profile.Atlas = a
		-- wins from before the Atlas count: every map and difficulty already won gets its first star
		-- (profile.Cleared[map][difficulty], GameService.RecordMapWin). Mythic: "won some tier" = its first star.
		for mapId, cleared in (type(profile.Cleared) == "table" and profile.Cleared or {}) do
			if Config.Maps[mapId] and type(cleared) == "table" then
				for _, column in Atlas.Columns do
					if cleared[column] then
						Atlas.Give(a.Stars, mapId, column, 1)
					end
				end
			end
		end
	end
	a.Stars = a.Stars or {}
	a.Claimed = a.Claimed or {}
	return a
end

local function publishAtlas(player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local a = atlasOf(profile)
	local nextStar = Atlas.Next(a.Stars, profile.Cleared)
	player:SetAttribute("AtlasStars", Atlas.Count(a.Stars))
	player:SetAttribute("AtlasReady", Atlas.ReadyCount(a.Stars, a.Claimed))
	player:SetAttribute("AtlasNext", nextStar and nextStar.Text or "")
	Remotes.Atlas:FireClient(player, { Stars = a.Stars, Claimed = a.Claimed, Cleared = profile.Cleared or {} })
end

local function claimAtlas(player)
	local profile = DataService.Get(player)
	if not profile then
		return false, "Still loading"
	end
	local a = atlasOf(profile)
	local have = Atlas.Count(a.Stars)
	for _, m in Atlas.Milestones do
		if not a.Claimed[tostring(m.At)] then
			if have < m.At then
				return false, "Collect " .. (m.At - have) .. " more stars first"
			end
			a.Claimed[tostring(m.At)] = true
			SeasonService.Give(player, profile, m)
			publishAtlas(player)
			task.spawn(DataService.Save, player)
			return true, m
		end
	end
	return false, "Every Atlas reward is yours"
end

-------------------------------------------------------------------------------
-- ranked season points
-------------------------------------------------------------------------------
local boards = {} -- [season id] = the month's OrderedDataStore (nil in Studio without API access)
local function boardFor(id)
	if boards[id] == nil then
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore("SeasonPoints_S" .. id)
		end)
		boards[id] = ok and store or false
	end
	return boards[id] or nil
end

local topCache = { Id = 0, At = 0, Lines = {} } -- the month's top 50: { { Name, Points, UserId } }
local function refreshTop()
	local id = Store.SeasonNow().Id
	local board = boardFor(id)
	if not board then
		return
	end
	pcall(function()
		local page = board:GetSortedAsync(false, 50):GetCurrentPage()
		local lines = {}
		for _, entry in page do
			local userId = tonumber(entry.key)
			local name = entry.key
			local online = userId and Players:GetPlayerByUserId(userId)
			if online then
				name = online.DisplayName
			else
				pcall(function()
					name = Players:GetNameFromUserIdAsync(userId)
				end)
			end
			table.insert(lines, { Name = name, Points = entry.value, UserId = userId })
		end
		topCache = { Id = id, At = os.clock(), Lines = lines }
	end)
end

-- whether a player finished season `id` in its top 100 (read when the season's rewards are handed over)
local function inTop(id, userId, count)
	local board = boardFor(id)
	if not board then
		return false
	end
	local found = false
	pcall(function()
		for _, entry in board:GetSortedAsync(false, count):GetCurrentPage() do
			if tonumber(entry.key) == userId then
				found = true
			end
		end
	end)
	return found
end

local pendingRankNotes = {}
local function rankedOf(profile, player)
	local now = Store.SeasonNow().Id
	local r = profile.Ranked
	if type(r) == "table" and r.Id ~= now and type(r.Id) == "number" then
		-- the month ended: hand over its reward once, by where the player finished
		local bracket = Atlas.BracketOf(r.Points or 0)
		if player and (r.Points or 0) > 0 and inTop(r.Id, player.UserId, Atlas.Champion.Top) then
			bracket = Atlas.Champion
		end
		if bracket then
			profile.Gems += bracket.Gems
			if bracket.Title then
				profile.Owned.Titles[bracket.Title] = true
			end
			profile.RankedPast = profile.RankedPast or {}
			profile.RankedPast[tostring(r.Id)] = { Bracket = bracket.Id, Points = r.Points }
			if player then
				pendingRankNotes[player] = "Last season you finished " .. bracket.Name .. " with " .. r.Points
					.. " points: +" .. bracket.Gems .. " gems" .. (bracket.Title and " and a new title" or "")
			end
		end
		r = nil
	end
	if type(r) ~= "table" then
		r = { Id = now, Points = 0 }
		profile.Ranked = r
	end
	return r
end

local function publishRanked(player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local r = rankedOf(profile, player)
	player:SetAttribute("SeasonPoints", r.Points)
	local bracket = Atlas.BracketOf(r.Points)
	player:SetAttribute("SeasonBracket", bracket and bracket.Id or "")
end

local writeQueue = {} -- [userId] = { Id, Points } waiting to be written (one write per player at most every 30 s)
function AtlasService.AddPoints(player, points)
	local profile = DataService.Get(player)
	if not profile or points <= 0 then
		return
	end
	local r = rankedOf(profile, player)
	r.Points += points
	publishRanked(player)
	writeQueue[player.UserId] = { Id = r.Id, Points = r.Points }
end

local function flushWrites()
	for userId, entry in writeQueue do
		writeQueue[userId] = nil
		local board = boardFor(entry.Id)
		if board then
			pcall(function()
				board:UpdateAsync(tostring(userId), function(old)
					return math.max(old or 0, entry.Points)
				end)
			end)
		end
	end
end

local function getRanked(player)
	local profile = DataService.Get(player)
	if not profile then
		return nil
	end
	local r = rankedOf(profile, player)
	local now = Store.SeasonNow()
	if topCache.Id ~= now.Id or os.clock() - topCache.At > 120 then
		refreshTop()
	end
	local rank = nil
	for i, line in topCache.Lines do
		if line.UserId == player.UserId then
			rank = i
		end
	end
	local bracket, nextUp = Atlas.BracketOf(r.Points)
	return {
		Season = now.Name,
		EndText = now.EndText,
		Points = r.Points,
		Bracket = bracket and bracket.Id or nil,
		Next = nextUp and nextUp.Id or nil,
		Rank = rank,
		Top = topCache.Id == now.Id and topCache.Lines or {},
		Online = boardFor(now.Id) ~= nil, -- false in Studio without API access: the board says so
		Past = profile.RankedPast,
	}
end

-------------------------------------------------------------------------------
-- a finished run (GameService.EndGame): stars and points for everyone in the server
-- run = { Map, Difficulty, Tier, Mode, Won, Cleared, PortalFull, Challenge }
-------------------------------------------------------------------------------
function AtlasService.RunEnded(player, run)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local mapInfo = Config.Maps[run.Map]
	if not mapInfo then
		return
	end
	-- ranked points
	local points = Atlas.RunPoints(run, mapInfo.Gems)
	AtlasService.AddPoints(player, points)
	player:SetAttribute("LastSeasonPoints", points)
	-- Atlas stars
	local a = atlasOf(profile)
	local newStars = 0
	for _, star in Atlas.StarsForRun(run) do
		if Atlas.Give(a.Stars, run.Map, star.Column, star.Star) then
			newStars += 1
		end
	end
	publishAtlas(player)
	if newStars > 0 then
		local total = Atlas.Count(a.Stars)
		-- one line, after the run's own messages (the loot lines come 3 s after the end)
		task.delay(6, function()
			if player.Parent then
				Remotes.Notify:FireClient(player, "Mastery Atlas: +" .. newStars .. (newStars == 1 and " star" or " stars")
					.. " (" .. total .. "/" .. Atlas.MaxStars() .. ")", Color3.fromRGB(226, 196, 120))
			end
		end)
	end
end

-- the Outpost trophy wall: the month's top 3
function AtlasService.TrophyLines()
	local now = Store.SeasonNow()
	if topCache.Id ~= now.Id or #topCache.Lines == 0 then
		return {}
	end
	local lines = { string.upper(now.Name) .. " · TOP POINTS" }
	for i = 1, math.min(3, #topCache.Lines) do
		local line = topCache.Lines[i]
		table.insert(lines, i .. ". " .. line.Name .. "  ·  " .. line.Points)
	end
	return lines
end

-- dev panel: the next open star (to test the board and its rewards)
function AtlasService.DevStar(player)
	local profile = DataService.Get(player)
	if not profile then
		return false, "Still loading"
	end
	local a = atlasOf(profile)
	local nextStar = Atlas.Next(a.Stars, profile.Cleared)
	if not nextStar then
		return false, "Every open star is yours"
	end
	Atlas.Give(a.Stars, nextStar.Map, nextStar.Column, nextStar.Star)
	AtlasService.AddPoints(player, 100)
	publishAtlas(player)
	return true
end

function AtlasService.Start()
	Remotes.ClaimAtlas.OnServerInvoke = claimAtlas
	Remotes.GetAtlas.OnServerInvoke = function(player)
		local profile = DataService.Get(player)
		if not profile then
			return nil
		end
		local a = atlasOf(profile)
		return { Stars = a.Stars, Claimed = a.Claimed, Cleared = profile.Cleared or {} }
	end
	Remotes.GetRanked.OnServerInvoke = getRanked
	table.insert(DataService.OnLoaded, function(player)
		publishAtlas(player)
		publishRanked(player)
		local note = pendingRankNotes[player]
		if note then
			pendingRankNotes[player] = nil
			DataService.Publish(player)
			task.spawn(DataService.Save, player)
			task.delay(12, function() -- (after the season's own line)
				if player.Parent then
					Remotes.Notify:FireClient(player, note, Color3.fromRGB(255, 205, 70))
				end
			end)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		pendingRankNotes[player] = nil
		flushWrites()
	end)
	game:BindToClose(flushWrites)
	task.spawn(function()
		local seen = Store.SeasonNow().Id
		while true do
			task.wait(30)
			flushWrites()
			local id = Store.SeasonNow().Id
			if id ~= seen then
				-- the month changed while this server ran: rewards for everyone here, then the new board
				seen = id
				for _, player in Players:GetPlayers() do
					publishRanked(player)
					local note = pendingRankNotes[player]
					if note then
						pendingRankNotes[player] = nil
						DataService.Publish(player)
						Remotes.Notify:FireClient(player, note, Color3.fromRGB(255, 205, 70))
					end
				end
			end
			if os.clock() - topCache.At > 120 then
				refreshTop()
			end
		end
	end)
end

return AtlasService
