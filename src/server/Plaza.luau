-- The Trading Plaza place (Lemp 2026-12-10, card: "Plaza place plus trade anywhere"). It runs this same game code;
-- when the server finds itself in Config.PlazaPlaceId it is the Plaza: the hub, trading and the book work as
-- everywhere, but no run starts here. A map pad or the Start button sends the player back to the game instead.
-- ReplicatedStorage attribute "IsPlaza" tells the screens (the Trade screen shows "Back to the game").
local AssetService = game:GetService("AssetService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)

local Plaza = {}

function Plaza.IsPlaza()
	return Config.PlazaPlaceId ~= 0 and game.PlaceId == Config.PlazaPlaceId
end

-- the game's start place (Config.MainPlaceId, or the first place of this game)
local mainPlace = nil
local function mainPlaceId()
	if Config.MainPlaceId ~= 0 then
		return Config.MainPlaceId
	end
	if mainPlace then
		return mainPlace
	end
	local ok, pages = pcall(AssetService.GetGamePlacesAsync, AssetService)
	if ok and pages then
		for _, place in pages:GetCurrentPage() do
			if place.PlaceId ~= Config.PlazaPlaceId then
				mainPlace = place.PlaceId
				break
			end
		end
	end
	return mainPlace
end

local busy = setmetatable({}, { __mode = "k" })

local function go(player, placeId, where)
	if busy[player] then
		return false, "On the way..."
	end
	if not placeId or placeId == 0 then
		return false, "The Trading Plaza isn't open yet"
	end
	busy[player] = true
	-- save first: the next server waits for this one to let go of the save (DataService session lock)
	DataService.SaveNow(player)
	Remotes.Notify:FireClient(player, "Off to " .. where .. "...", Color3.fromRGB(235, 215, 160))
	local ok, err = pcall(function()
		local options = Instance.new("TeleportOptions")
		TeleportService:TeleportAsync(placeId, { player }, options)
	end)
	if not ok then
		busy[player] = nil
		warn("[Plaza] teleport failed:", err)
		return false, "Couldn't travel right now. Try again in a moment"
	end
	task.delay(20, function()
		busy[player] = nil
	end)
	return true
end

function Plaza.ToPlaza(player)
	if Plaza.IsPlaza() then
		return false, "You're in the Trading Plaza"
	end
	return go(player, Config.PlazaPlaceId, "the Trading Plaza")
end

function Plaza.ToGame(player)
	if not Plaza.IsPlaza() then
		return false, "You're in the game"
	end
	return go(player, mainPlaceId(), "the Outpost")
end

-- How many players are in the Trading Plaza right now (Lemp 2026-12-16: never send a kid into an empty Plaza by
-- surprise). Each Plaza server writes its own count every COUNT_EVERY seconds into a MemoryStore map (an entry lives
-- COUNT_TTL seconds, so a closed server drops out by itself); game servers add them up and put the total on
-- ReplicatedStorage "PlazaPlayers", which the Trade screen shows on its Plaza button. Not in Studio (no attribute:
-- the button shows no count).
local COUNT_EVERY = 30
local COUNT_TTL = 90
local function countLoop()
	if RunService:IsStudio() or Config.PlazaPlaceId == 0 then
		return
	end
	local ok, map = pcall(function()
		return MemoryStoreService:GetSortedMap("PlazaServers_v1")
	end)
	if not ok or not map then
		return
	end
	while true do
		if Plaza.IsPlaza() then
			pcall(function()
				map:SetAsync(game.JobId, #Players:GetPlayers(), COUNT_TTL)
			end)
			ReplicatedStorage:SetAttribute("PlazaPlayers", #Players:GetPlayers())
		else
			local okRead, entries = pcall(function()
				return map:GetRangeAsync(Enum.SortDirection.Ascending, 100)
			end)
			if okRead and entries then
				local total = 0
				for _, entry in entries do
					total += tonumber(entry.value) or 0
				end
				ReplicatedStorage:SetAttribute("PlazaPlayers", total)
			end
		end
		task.wait(COUNT_EVERY)
	end
end

function Plaza.Start()
	task.spawn(countLoop)
	-- (a Studio preview of the plaza, test/plazatour, shows the Plaza's screens too)
	ReplicatedStorage:SetAttribute("IsPlaza", Plaza.IsPlaza() or ReplicatedStorage:FindFirstChild("PlazaPreview") ~= nil)
	ReplicatedStorage:SetAttribute("PlazaOpen", Config.PlazaPlaceId ~= 0)
	TeleportService.TeleportInitFailed:Connect(function(player, _result, message)
		busy[player] = nil
		Remotes.Notify:FireClient(player, "Couldn't travel: " .. tostring(message), Color3.fromRGB(255, 120, 120))
	end)
end

return Plaza
