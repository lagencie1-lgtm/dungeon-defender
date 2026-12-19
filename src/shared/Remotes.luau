-- The messages the players' computers and the server send each other.
-- The server makes them, players' computers wait for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVENTS = {
	"StartWave", "HeroAttack", "HeroWhirlwind", "HeroLeap", "PlayAgain", "Notify",
	"SetSpeed", "PickDifficulty",
	"LootDrop", "LootPicked", "PickupLoot", "VictoryChest", "Inventory", "SeenGear",
	"OpenPanel", "PickMap", "StartRun", "Quests", "PickMode", "Pets", "FinishTutorial", "Season", "Atlas", "Ping",
	"SoundReport", "FreeFromTower", "Trade", "Guild",
}
local FUNCTIONS = { "GearSet", "AutoSalvage", "PlaceTower", "UpgradeTower", "SellTower", "SetTowerTarget", "BuyItem", "EquipItem", "ClaimDaily",
	"EquipGear", "UpgradeGear", "SalvageGear", "GetInventory", "SelectHero", "SpendPoint", "ResetPoints",
	"ClaimQuest", "GetQuests", "Rebirth", "SpendAscension", "RedeemCode", "BuySkin", "EquipSkin", "ClaimSeason", "GetSeason", "ClaimAtlas", "GetAtlas", "GetRanked",
	"HatchEgg", "EquipPet", "EvolvePet", "ReleasePet", "GetPets", "GetLookPreview", "FusePet", "FuseAllPets", "BuyPetWithDust",
	"TradeAction", "ClaimBook", "ClaimQuestBonus", "RerollGear", "PickReroll", "SummonUnits", "BuyUnit", "SetSquad", "SetLoadout", "GetUnits", "GuildAction" }

-- (added on their own lines, so the lists above stay as other branches edit them)
table.insert(FUNCTIONS, "GetRaid") -- the Raid of the Week screen (RaidService)
table.insert(EVENTS, "PickBoon") -- a hero takes one of the two boons on offer (BoonService)
table.insert(EVENTS, "Here") -- co-op: "I am playing" (State: away players get no mana share)
table.insert(FUNCTIONS, "GiveMana") -- co-op: give some of your run mana to a teammate (State)

local Remotes = {}

local folder
if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in EVENTS do
		if not folder:FindFirstChild(name) then
			Instance.new("RemoteEvent", folder).Name = name
		end
	end
	for _, name in FUNCTIONS do
		if not folder:FindFirstChild(name) then
			Instance.new("RemoteFunction", folder).Name = name
		end
	end
	if not folder:FindFirstChild("CombatFx") then
		Instance.new("UnreliableRemoteEvent", folder).Name = "CombatFx"
	end
	-- (a sound at a spot: the server's Sound.Play, each player's device plays it; a lost one is only a missed sound)
	if not folder:FindFirstChild("Sfx") then
		Instance.new("UnreliableRemoteEvent", folder).Name = "Sfx"
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("Remotes")
end

for _, name in EVENTS do
	Remotes[name] = folder:WaitForChild(name)
end
for _, name in FUNCTIONS do
	Remotes[name] = folder:WaitForChild(name)
end
Remotes.CombatFx = folder:WaitForChild("CombatFx")
Remotes.Sfx = folder:WaitForChild("Sfx")

return Remotes
