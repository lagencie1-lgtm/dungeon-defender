-- Trade stalls in the Trading Plaza (shared/PlazaLayout.luau). Like the big trading games: walk up to a free stall
-- and claim it, put up to 3 things on show, and anyone who walks past taps "Ask to trade". The stall's sign shows
-- the owner's name and what they show. A player holds one stall; it frees up when they leave the server or walk
-- away from it for PlazaLayout.BoothAwaySeconds.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)
local PlazaLayout = require(ReplicatedStorage.Shared.PlazaLayout)
local Trade = require(ReplicatedStorage.Shared.Trade)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)

local BoothService = {}

local booths = {} -- [index] = { Anchor, Prompt, Sign, Owner = player?, Show = { asset }, AwaySince = clock? }
local held = {} -- [player] = booth index

-- the sign above a stall: the owner's name and what they show, in rarity colours (phone-sized text)
local function drawSign(booth)
	local sign = booth.Sign
	for _, child in sign.Frame:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	local lines = {}
	if booth.Owner then
		table.insert(lines, { booth.Owner.DisplayName .. "'s stall", Color3.fromRGB(255, 225, 150) })
		local profile = DataService.Get(booth.Owner)
		for _, asset in booth.Show do
			if profile then
				local d = Trade.Describe(Trade.Snapshot(profile, asset))
				table.insert(lines, { d.Name, d.Starlit and Color3.fromRGB(170, 200, 255) or Items.Rarities[d.Rarity].Color })
			end
		end
		if #booth.Show == 0 then
			table.insert(lines, { "Ask what I have", Color3.fromRGB(225, 205, 175) })
		end
	else
		table.insert(lines, { "Free stall", Color3.fromRGB(225, 205, 175) })
	end
	for i, line in lines do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, 0, 1 / 4, 0)
		label.Position = UDim2.fromScale(0, (i - 1) / 4)
		label.Font = i == 1 and Enum.Font.GothamBold or Enum.Font.Gotham
		label.TextScaled = true
		label.Text = line[1]
		label.TextColor3 = line[2]
		label.TextStrokeTransparency = 0.4
		label.Parent = sign.Frame
	end
	booth.Anchor:SetAttribute("Owned", booth.Owner ~= nil) -- (PlazaBuilder steps its trader out of an owned stall)
	booth.Prompt.ActionText = booth.Owner and "Ask to trade" or "Claim stall"
	booth.Prompt.ObjectText = booth.Owner and booth.Owner.DisplayName or "Free stall"
	if booth.Owner then
		booth.Owner:SetAttribute("PlazaBooth", booth.Index)
		booth.Owner:SetAttribute("PlazaBoothShow", HttpService:JSONEncode(booth.Show))
	end
end

local function release(player)
	local index = held[player]
	held[player] = nil
	if player.Parent then
		player:SetAttribute("PlazaBooth", nil)
		player:SetAttribute("PlazaBoothShow", nil)
	end
	local booth = index and booths[index]
	if booth and booth.Owner == player then
		booth.Owner, booth.Show, booth.AwaySince = nil, {}, nil
		drawSign(booth)
	end
end

local function triggered(booth, player)
	if booth.Owner == player then
		Remotes.OpenPanel:FireClient(player, "Stall") -- (the Trade screen opens on "your stall")
		return
	end
	if booth.Owner then
		local TradeService = require(script.Parent.TradeService)
		local ok, why = TradeService.Request(player, booth.Owner.UserId)
		Remotes.Notify:FireClient(player, why or (ok and "Asked") or "Can't ask right now",
			ok and Color3.fromRGB(110, 210, 120) or Color3.fromRGB(255, 140, 140))
		return
	end
	if held[player] then
		Remotes.Notify:FireClient(player, "You already have a stall", Color3.fromRGB(255, 140, 140))
		return
	end
	booth.Owner, booth.Show, booth.AwaySince = player, {}, nil
	held[player] = booth.Index
	drawSign(booth)
	Remotes.OpenPanel:FireClient(player, "Stall")
end

local function setup(anchor)
	local index = anchor:GetAttribute("Booth")
	if not index or booths[index] then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.MaxActivationDistance = PlazaLayout.BoothPromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
	local sign = Instance.new("BillboardGui")
	sign.Name = "StallSign"
	-- one readable sign near the stall, none far off (in studs it shrank to specks across the plaza: 2026-12-11)
	sign.Size = UDim2.fromOffset(170, 86)
	sign.StudsOffset = Vector3.new(0, 7.5, 0)
	sign.MaxDistance = 22
	sign.LightInfluence = 0
	sign.Parent = anchor
	local frame = Instance.new("Frame")
	frame.Name = "Frame"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.Parent = sign
	local booth = { Index = index, Anchor = anchor, Prompt = prompt, Sign = sign, Owner = nil, Show = {} }
	booths[index] = booth
	prompt.Triggered:Connect(function(player)
		triggered(booth, player)
	end)
	drawSign(booth)
end

-- the stall owner picks what to show (from the Trade screen): up to PlazaLayout.BoothShowMax things they could offer
function BoothService.SetShow(player, list)
	local booth = held[player] and booths[held[player]]
	if not booth then
		return false, "Claim a free stall first"
	end
	local profile = DataService.Get(player)
	local show, seen = {}, {}
	for _, raw in type(list) == "table" and list or {} do
		local asset = Trade.Clean(raw)
		if asset and profile and not seen[Trade.Key(asset)] and Trade.CanOffer(profile, asset) then
			seen[Trade.Key(asset)] = true
			table.insert(show, asset)
			if #show >= PlazaLayout.BoothShowMax then
				break
			end
		end
	end
	booth.Show = show
	drawSign(booth)
	return true
end

function BoothService.Leave(player)
	if not held[player] then
		return false, "You have no stall"
	end
	release(player)
	return true
end

function BoothService.Start()
	CollectionService:GetInstanceAddedSignal("PlazaBooth"):Connect(setup)
	for _, anchor in CollectionService:GetTagged("PlazaBooth") do
		setup(anchor)
	end
	Players.PlayerRemoving:Connect(release)
	-- a stall frees up when its owner walks away for a while
	task.spawn(function()
		while true do
			task.wait(5)
			for _, booth in booths do
				local owner = booth.Owner
				if owner then
					local root = owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
					local far = not root or (root.Position - booth.Anchor.Position).Magnitude > PlazaLayout.BoothAwayRadius
					if far then
						booth.AwaySince = booth.AwaySince or os.clock()
						if os.clock() - booth.AwaySince > PlazaLayout.BoothAwaySeconds then
							release(owner)
							Remotes.Notify:FireClient(owner, "You walked away, so your stall is free again",
								Color3.fromRGB(225, 205, 175))
						end
					else
						booth.AwaySince = nil
					end
				end
			end
		end
	end)
end

return BoothService
