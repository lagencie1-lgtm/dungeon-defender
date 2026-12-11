-- Trading Plaza tour (test/plazatour.project.json, ReplicatedStorage.PlazaPreview builds the plaza in this place).
-- Checks the Harbour Bazaar's promises with numbers, then the client holds phone camera views for the stills
-- (scripts/map_tour.py --tour plazatour). Prints "[MAPTOUR] <unix ms> <text>".
-- Checks: 12 stalls and 4 counters built; the middle of the boardwalk stays open (no solid within 20 studs of the
-- line from the spawn to the gangplank); the player walks from the spawn up the gangplank onto the ship's deck; the
-- deck and the boardwalk are walkable ground (a ray finds them); the gate prompt exists.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Config = require(ReplicatedStorage.Shared.Config)
local PlazaLayout = require(ReplicatedStorage.Shared.PlazaLayout)
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local State = require(Server.State)
local cue = ReplicatedStorage:WaitForChild("TourCue")

local function log(...)
	print("[MAPTOUR]", DateTime.now().UnixTimestampMillis, ...)
end
local failures = 0
local function check(ok, ...)
	if not ok then
		failures += 1
		log("FAIL", ...)
	else
		log("OK", ...)
	end
end

local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
local deadline = os.clock() + 60
repeat
	task.wait(0.2)
until (State.Get("State") == "Lobby" and player.Character) or os.clock() > deadline
task.wait(3)
local c = Config.OutpostCenter
local hub = workspace:FindFirstChild("Outpost")
check(hub and hub:GetAttribute("HubVersion") == "Plaza", "the plaza was built", hub and hub:GetAttribute("HubVersion"))

check(#CollectionService:GetTagged("PlazaBooth") == 12, "stalls", #CollectionService:GetTagged("PlazaBooth"))
local counters = 0
for _, p in hub:GetDescendants() do
	if p:IsA("BasePart") and string.match(p.Name, "^Counter%d") then
		counters += 1
	end
end
check(counters == 4, "trade counters", counters)
check(hub:FindFirstChild("PlazaGate") and hub.PlazaGate:FindFirstChildOfClass("ProximityPrompt") ~= nil, "gate home prompt")

-- the open middle: nothing solid near the walk from the spawn to the gangplank
local params = OverlapParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { player.Character }
local from, to = c + PlazaLayout.Spawn, c + PlazaLayout.Gangplank.From + Vector3.new(0, 0, 8) -- (stops short of the gangplank itself)
local blockers = {}
for t = 0, 1, 0.1 do
	local at = from:Lerp(to, t) + Vector3.new(0, 3, 0)
	for _, p in workspace:GetPartBoundsInRadius(at, 6, params) do
		if p.CanCollide and p.Name ~= "Boardwalk" and p.Name ~= "Ground" and not p:IsA("Terrain") then
			blockers[p.Name] = true
		end
	end
end
local names = {}
for n in blockers do
	table.insert(names, n)
end
check(#names == 0, "open walk from the spawn to the gangplank", table.concat(names, ", "))

-- walkable ground: the boardwalk and the deck
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
rp.FilterDescendantsInstances = { player.Character }
rp.RespectCanCollide = true -- the ground you stand on, not the ship's sails
local function groundAt(p)
	local hit = workspace:Raycast(p + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), rp)
	return hit and hit.Position.Y - c.Y, hit and hit.Instance.Name
end
local y, what = groundAt(c + Vector3.new(0, 0, 0))
check(y and math.abs(y) < 0.6, "boardwalk middle at y 0", y, what)
local s = PlazaLayout.Ship
y, what = groundAt(c + s.At + Vector3.new(0, 0, s.DeckZ or 0))
check(y and math.abs(y - s.DeckY) < 1.5, "ship deck at y " .. s.DeckY, y, what)

-- the walk: spawn -> gangplank foot -> up onto the deck
local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
local root = player.Character:FindFirstChild("HumanoidRootPart")
root.CFrame = CFrame.new(from + Vector3.new(0, 3, 0))
task.wait(0.5)
local function walk(target, seconds)
	humanoid:MoveTo(target)
	local stop = os.clock() + seconds
	while os.clock() < stop and (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(target.X, 0, target.Z)).Magnitude > 2 do
		task.wait(0.1)
	end
	return (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(target.X, 0, target.Z)).Magnitude
end
local foot = c + PlazaLayout.Gangplank.From + Vector3.new(0, 0, 3)
check(walk(foot, 12) <= 2.5, "walked from the spawn to the gangplank")
local onDeck = Vector3.new(c.X + PlazaLayout.Gangplank.From.X, c.Y + s.DeckY, c.Z + s.At.Z + (s.DeckZ or 0))
local left = walk(onDeck, 10)
check(left <= 2.5 and root.Position.Y - c.Y > s.DeckY + 1.5, "walked up the gangplank onto the deck", left, root.Position.Y - c.Y)
root.CFrame = CFrame.new(from + Vector3.new(0, 3, 0))
task.wait(0.5)

log("checks done", failures, "failures")
cue:FireClient(player, "Plaza")
local done = false
cue.OnServerEvent:Connect(function(sender)
	if sender == player then
		done = true
	end
end)
local stop = os.clock() + 120
while not done and os.clock() < stop do
	task.wait(0.5)
end
-- every uploaded model is in: no grey stand-in box left (the weakest visible part sets the grade)
local left = {}
for _, d in workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Name:match("_standin$") then
		table.insert(left, d.Name .. "@" .. tostring(Vector3.new(math.round(d.Position.X - c.X), 0, math.round(d.Position.Z - c.Z))))
	end
end
check(#left == 0, "no grey stand-ins left", table.concat(left, ", "))
-- no fighting in the Plaza: no enemy (the Outpost's training knight stood on a trade counter)
check(#workspace:FindFirstChild("Enemies"):GetChildren() == 0, "no enemies in the Plaza",
	#workspace:FindFirstChild("Enemies"):GetChildren())
log("DONE", failures == 0 and "PASS" or "FAIL", failures, "failures")
pcall(function()
	game:GetService("StudioTestService"):EndTest(failures)
end)
