-- The season (battle pass): pass XP from waves, wins and quests fills levels.
-- Every level has a free reward and a paid reward (paid needs the Season Pass).
-- Also: tracking where new players stop (Creator Dashboard > Analytics > Funnels).
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Store = require(ReplicatedStorage.Shared.Store)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)

local SeasonService = {}
local S = Store.Season

local give -- (below)

-- The player's season. A new month (Store.SeasonNow) starts a new track: first every reward of the old season that
-- was reached but not claimed is handed over (free, and paid with the pass), so a month away never loses a reward.
local pendingNotes = {} -- [player] = text to show once the screens are up
local function seasonOf(profile, player)
	local now = Store.SeasonNow()
	local s = profile.Season
	if type(s) == "table" and s.Id ~= now.Id and type(s.Id) == "number" then
		local handed = 0
		for level = 1, math.min(s.Level or 0, S.Levels) do
			local free, paid = Store.SeasonReward(level, s.Id)
			if s.Free and not s.Free[tostring(level)] and free then
				give(player, profile, free, true)
				handed += 1
			end
			if s.Paid and s.PaidClaimed and not s.PaidClaimed[tostring(level)] and paid then
				give(player, profile, paid, true)
				handed += 1
			end
		end
		profile.Season = { Id = now.Id, Xp = 0, Level = 0, Paid = false, Free = {}, PaidClaimed = {} }
		if player then
			pendingNotes[player] = now.Name .. " has started!"
				.. (handed > 0 and (" Your " .. handed .. " unclaimed rewards from last season were added") or "")
		end
	end
	s = profile.Season
	if type(s) ~= "table" then
		s = { Id = now.Id, Xp = 0, Level = 0, Paid = false, Free = {}, PaidClaimed = {} }
		profile.Season = s
	end
	s.Free = s.Free or {}
	s.PaidClaimed = s.PaidClaimed or {}
	return s
end

local function publish(player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local s = seasonOf(profile, player)
	Remotes.Season:FireClient(player, s)
	-- a red dot when something can be claimed
	local ready = 0
	for level = 1, s.Level do
		if not s.Free[tostring(level)] then
			ready += 1
		end
		if s.Paid and not s.PaidClaimed[tostring(level)] then
			ready += 1
		end
	end
	player:SetAttribute("SeasonReady", ready)
	player:SetAttribute("SeasonLevel", s.Level)
	player:SetAttribute("SeasonPaid", s.Paid == true) -- (the shop greys out the pass while it is active)
	player:SetAttribute("SeasonId", s.Id)
end

function SeasonService.AddXp(player, amount)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local s = seasonOf(profile, player)
	if s.Level >= S.Levels then
		return
	end
	s.Xp += amount
	local before = s.Level
	while s.Xp >= S.XpPerLevel and s.Level < S.Levels do
		s.Xp -= S.XpPerLevel
		s.Level += 1
	end
	if s.Level > before then
		Remotes.Notify:FireClient(player, "Season level " .. s.Level .. "! Claim your reward (Season button)", Color3.fromRGB(120, 255, 160))
	end
	publish(player)
end

function SeasonService.AddXpAll(amount)
	for _, player in Players:GetPlayers() do
		SeasonService.AddXp(player, amount)
	end
end

-- the Season Pass was bought: it opens this month's paid track only (Lemp 2026-12-16: never the next month too).
-- Season xp gathers for everyone, pass or not, so every paid reward up to the level the player already stands on
-- is handed over right away; the rest come as the levels are reached.
function SeasonService.UnlockPaid(profile, player)
	local s = seasonOf(profile, player)
	s.Paid = true
	for level = 1, math.min(s.Level, S.Levels) do
		local _, paid = Store.SeasonReward(level, s.Id)
		if paid and not s.PaidClaimed[tostring(level)] then
			s.PaidClaimed[tostring(level)] = true
			give(player, profile, paid, true)
		end
	end
	if player then
		task.defer(publish, player)
	end
end

-- quiet = a handover at the season change (no save or screen update per reward; the caller does it once)
function give(player, profile, reward, quiet)
	if reward.Kind == "Gems" then
		profile.Gems += reward.Amount
	elseif reward.Kind == "Gold" then
		profile.Gold += reward.Amount
	elseif reward.Kind == "Skin" then
		profile.Owned.Skins = profile.Owned.Skins or {}
		profile.Owned.Skins[reward.Id] = true
	elseif reward.Kind == "Title" then
		profile.Owned.Titles[reward.Id] = true
	end
	if player and not quiet then
		DataService.Publish(player)
	end
end
SeasonService.Give = give -- (the Mastery Atlas and the ranked rewards hand out the same kinds)

local function claim(player, level, track)
	local profile = DataService.Get(player)
	if not profile or type(level) ~= "number" then
		return false, "Still loading"
	end
	local s = seasonOf(profile, player)
	level = math.floor(level)
	if level < 1 or level > s.Level then
		return false, "Reach season level " .. level .. " first"
	end
	local free, paid = Store.SeasonReward(level)
	local key = tostring(level)
	if track == "Paid" then
		if not s.Paid then
			return false, "Needs the Season Pass"
		end
		if s.PaidClaimed[key] then
			return false, "Already claimed"
		end
		s.PaidClaimed[key] = true
		give(player, profile, paid)
	else
		if s.Free[key] then
			return false, "Already claimed"
		end
		s.Free[key] = true
		give(player, profile, free)
	end
	publish(player)
	task.spawn(DataService.Save, player)
	return true
end

-------------------------------------------------------------------------------
-- where new players stop: steps 1..6 show up as a funnel in the dashboard
-------------------------------------------------------------------------------
local FUNNEL = { "Joined", "Started a run", "Built a defender", "Cleared wave 1", "Cleared wave 5", "Won a run" }
function SeasonService.Funnel(player, step)
	local profile = DataService.Get(player)
	if not profile or (profile.FunnelStep or 0) >= step then
		return
	end
	profile.FunnelStep = step
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, FUNNEL[step])
	end)
end

function SeasonService.FunnelAll(step)
	for _, player in Players:GetPlayers() do
		SeasonService.Funnel(player, step)
	end
end

function SeasonService.LogRunEnded(player, mapId, mode, wave, won)
	pcall(function()
		AnalyticsService:LogCustomEvent(player, won and "RunWon" or "RunLost", wave, {
			[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = mapId,
			[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = mode,
		})
	end)
end

function SeasonService.Start()
	Remotes.ClaimSeason.OnServerInvoke = claim
	Remotes.GetSeason.OnServerInvoke = function(player)
		local profile = DataService.Get(player)
		if not profile then
			return nil
		end
		local s = table.clone(seasonOf(profile, player))
		local now = Store.SeasonNow()
		s.Name, s.EndText = now.Name, now.EndText -- (for the screen's header)
		return s
	end
	table.insert(DataService.OnLoaded, function(player)
		publish(player)
		SeasonService.Funnel(player, 1)
		local note = pendingNotes[player]
		if note then
			pendingNotes[player] = nil
			DataService.Publish(player)
			task.spawn(DataService.Save, player)
			-- (after the welcome lines: one message at a time)
			task.delay(8, function()
				if player.Parent then
					Remotes.Notify:FireClient(player, note, Color3.fromRGB(255, 120, 200))
				end
			end)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		pendingNotes[player] = nil
	end)
	-- a server that runs across the 1st of the month: everyone in it moves to the new season within a minute
	task.spawn(function()
		local seen = Store.SeasonNow().Id
		while true do
			task.wait(60)
			local id = Store.SeasonNow().Id
			if id ~= seen then
				seen = id
				for _, player in Players:GetPlayers() do
					publish(player)
					local note = pendingNotes[player]
					if note then
						pendingNotes[player] = nil
						DataService.Publish(player)
						Remotes.Notify:FireClient(player, note, Color3.fromRGB(255, 120, 200))
					end
				end
			end
		end
	end)
end

return SeasonService
