-- Boons: the hero grows during a run (blind check 2026-12-18, point 7). Each Goblin Captain a hero helped beat gives
-- that hero one pick of two boons (Config.Boons). The pick shows in the next break (Boons.client.luau) and waits
-- there until it is taken; a run's boons are gone when the run ends.
--
-- Everything lives in player attributes, so the other services only read them:
--   "Boon_<Id>"  stacks owned this run (HeroService: Edge, Quick, Hunter; TowerService: Rally; GameService: Bounty)
--   "BoonOffer"  the two ids on offer now ("Edge,Rally"), nil when there is nothing to pick
--   "BoonPicks"  picks still owed after this one
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local BoonService = {}

local function stacks(player, id)
	return player:GetAttribute("Boon_" .. id) or 0
end
BoonService.Stacks = stacks

-- two different boons this hero can still take (fewer when nearly everything is maxed)
local function roll(player)
	local open = {}
	for _, boon in Config.Boons do
		if stacks(player, boon.Id) < boon.Max then
			table.insert(open, boon.Id)
		end
	end
	local offer = {}
	for _ = 1, math.min(2, #open) do
		table.insert(offer, table.remove(open, math.random(1, #open)))
	end
	return offer
end

local function showNext(player)
	local owed = player:GetAttribute("BoonPicks") or 0
	if owed <= 0 then
		player:SetAttribute("BoonOffer", nil)
		player:SetAttribute("BoonPicks", nil)
		return
	end
	local offer = roll(player)
	if #offer == 0 then
		-- everything maxed: nothing left to pick
		player:SetAttribute("BoonOffer", nil)
		player:SetAttribute("BoonPicks", nil)
		return
	end
	player:SetAttribute("BoonPicks", owed - 1)
	player:SetAttribute("BoonOffer", table.concat(offer, ","))
end

-- one more pick for this hero (a Captain they hit fell)
function BoonService.Grant(player)
	player:SetAttribute("BoonPicks", (player:GetAttribute("BoonPicks") or 0) + 1)
	if not player:GetAttribute("BoonOffer") then
		showNext(player)
	end
end

function BoonService.Pick(player, id)
	local offer = player:GetAttribute("BoonOffer")
	if type(id) ~= "string" or type(offer) ~= "string" or not table.find(string.split(tostring(offer), ","), id) then
		return false
	end
	local boon = Config.FindById(Config.Boons, id)
	if not boon or stacks(player, id) >= boon.Max then
		return false
	end
	player:SetAttribute("Boon_" .. id, stacks(player, id) + 1)
	player:SetAttribute("BoonOffer", nil)
	showNext(player)
	return true
end

-- a run ends or starts: every hero starts plain again
function BoonService.Reset(player)
	for _, boon in Config.Boons do
		player:SetAttribute("Boon_" .. boon.Id, nil)
	end
	player:SetAttribute("BoonOffer", nil)
	player:SetAttribute("BoonPicks", nil)
end

function BoonService.ResetAll()
	for _, player in Players:GetPlayers() do
		BoonService.Reset(player)
	end
end

function BoonService.Start()
	Remotes.PickBoon.OnServerEvent:Connect(function(player, id)
		BoonService.Pick(player, id)
	end)
end

return BoonService
