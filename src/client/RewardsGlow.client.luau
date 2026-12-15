-- The Rewards chest in the Outpost shows when there is something to get (Lemp 2026-12-15: "the rewards chest does
-- not show if it had something to get; this should motivate people"). While the daily calendar gift or a finished
-- daily quest (or the quest bonus chest) waits, the chest gets a soft gold outline that breathes slowly and a small
-- "Claim!" tag between the chest and its sign. Drawn on each player's own screen. Restraint: no flashes, no sparkles;
-- the outline breathes once every 2.4 s and the tag bobs 0.15 studs.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HubLayout = require(ReplicatedStorage.Shared.HubLayout)

local player = Players.LocalPlayer
local GOLD = Color3.fromRGB(255, 205, 80)

local STATION
for _, s in HubLayout.Stations do
	if s.Id == "Rewards" then
		STATION = s
	end
end
if not STATION then
	return
end

local chest, highlight, tag, tagBase

local function ready()
	local nextAt = player:GetAttribute("DailyNextAt")
	local daily = nextAt ~= nil and os.time() >= nextAt
	return daily or (player:GetAttribute("QuestsReady") or 0) > 0
end

local function find()
	local hub = workspace:FindFirstChild("Outpost")
	if not hub then
		return nil
	end
	-- the painted chest once it has loaded, else its stand-in block
	return hub:FindFirstChild(STATION.Model, true) or hub:FindFirstChild(STATION.Model .. "_standin", true)
end

local function attach(target)
	if highlight then
		highlight:Destroy()
	end
	if tag then
		tag:Destroy()
	end
	chest = target
	highlight = Instance.new("Highlight")
	highlight.Name = "RewardsReady"
	highlight.FillColor = GOLD
	highlight.OutlineColor = GOLD
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = target
	highlight.Parent = target

	local base = target:IsA("Model") and target:GetPivot().Position or target.Position
	if target:IsA("BasePart") then
		base -= Vector3.new(0, target.Size.Y / 2, 0)
	end
	-- (the chest is STATION.Height tall and its sign hangs 4 studs above that: the tag sits in the gap)
	tagBase = base + Vector3.new(0, STATION.Height + 1, 0)
	local anchor = Instance.new("Part")
	anchor.Name = "RewardsTagAnchor"
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(tagBase)
	anchor.Parent = target
	tag = Instance.new("BillboardGui")
	tag.Name = "ClaimTag"
	tag.Size = UDim2.fromScale(5, 1.7) -- (studs: grows and shrinks with distance like the sign)
	tag.MaxDistance = 140
	tag.Enabled = false
	tag.Adornee = anchor
	tag.Parent = anchor
	local pill = Instance.new("TextLabel")
	pill.Size = UDim2.fromScale(1, 1)
	pill.BackgroundColor3 = Color3.fromRGB(60, 140, 60)
	pill.Text = "Claim!"
	pill.Font = Enum.Font.GothamBlack
	pill.TextScaled = true
	pill.TextColor3 = Color3.new(1, 1, 1)
	pill.Parent = tag
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = pill
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = pill
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.14, 0), UDim.new(0.14, 0)
	pad.Parent = pill
end

local t, searchIn, glow = 0, 0, 0
RunService.RenderStepped:Connect(function(dt)
	t += dt
	searchIn -= dt
	if searchIn <= 0 then
		searchIn = 2
		local found = find()
		if found and found ~= chest then
			attach(found) -- (also when the painted chest replaces its stand-in)
		elseif not found and chest then
			chest = nil
		end
	end
	if not (chest and chest.Parent and highlight) then
		return
	end
	local inLobby = ReplicatedStorage:FindFirstChild("GameState") == nil
		or ReplicatedStorage.GameState:GetAttribute("State") == "Lobby"
	local on = ready() and inLobby
	-- eases in and out (1 - exp(-k dt)), about 400 ms
	glow += ((on and 1 or 0) - glow) * (1 - math.exp(-8 * dt))
	local breath = (1 + math.sin(t * math.pi * 2 / 2.4)) / 2
	highlight.OutlineTransparency = 1 - glow * (0.55 + 0.35 * breath)
	highlight.FillTransparency = 1 - glow * (0.1 + 0.12 * breath)
	highlight.Enabled = glow > 0.02
	if tag then
		tag.Enabled = on
		local anchor = tag.Adornee
		if anchor and tagBase then
			anchor.CFrame = CFrame.new(tagBase + Vector3.new(0, math.sin(t * math.pi * 2 / 2.4) * 0.15, 0))
		end
	end
end)
