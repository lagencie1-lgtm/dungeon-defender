-- Rainbow pets: the soft colour wash over the painted pet (PetService, Config.PetTiers) turns slowly through
-- Config.RainbowHues on this device. Golden pets keep their still gold wash. 6A restraint: one slow turn every
-- Config.RainbowSeconds, a faint fill, no outline, nothing that flashes.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local hues = Config.RainbowHues
local washes = {} -- [Highlight] = a phase offset, so two rainbow pets side by side are not in step

local function hueAt(t)
	-- smooth (cosine-eased) steps from one hue to the next, round and round
	local x = (t / Config.RainbowSeconds % 1) * #hues
	local i = math.floor(x)
	local f = x - i
	f = 0.5 - 0.5 * math.cos(f * math.pi)
	return hues[i + 1]:Lerp(hues[(i + 1) % #hues + 1], f)
end

-- Starlit pets (Collection Book ultra-rare, Config.StarlitChance): a few faint pale-blue motes drift up from the
-- pet, about two a second, each under a second long. Small enough that you notice it only next to a normal pet.
local function starlit(model)
	local body = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not body or body:FindFirstChild("StarlitMotes") then
		return
	end
	local motes = Instance.new("ParticleEmitter")
	motes.Name = "StarlitMotes"
	motes.Rate = 2
	motes.Lifetime = NumberRange.new(0.7, 1.1)
	motes.Speed = NumberRange.new(0.4, 0.8)
	motes.SpreadAngle = Vector2.new(60, 60)
	motes.EmissionDirection = Enum.NormalId.Top
	motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.14),
		NumberSequenceKeypoint.new(1, 0) })
	motes.Transparency = NumberSequence.new(0.25)
	motes.Color = ColorSequence.new(Color3.fromRGB(205, 225, 255), Color3.fromRGB(150, 180, 255))
	motes.LightEmission = 0.6
	motes.LockedToPart = false
	motes.Parent = body
end

local function watch(model)
	if model:GetAttribute("PetStarlit") == true then
		starlit(model)
	end
	if model:GetAttribute("PetTier") ~= 2 then
		return
	end
	local wash = model:WaitForChild("TierWash", 10)
	if wash and wash:IsA("Highlight") then
		washes[wash] = math.random() * Config.RainbowSeconds
		wash.Destroying:Connect(function()
			washes[wash] = nil
		end)
	end
end
CollectionService:GetInstanceAddedSignal("PetFollower"):Connect(function(model)
	task.spawn(watch, model)
end)
for _, model in CollectionService:GetTagged("PetFollower") do
	task.spawn(watch, model)
end

local since = 0
RunService.Heartbeat:Connect(function(dt)
	since += dt
	if since < 1 / 15 or next(washes) == nil then
		return -- (a slow colour turn needs no more than 15 updates a second)
	end
	since = 0
	local now = os.clock()
	for wash, offset in washes do
		if wash.Parent then
			wash.FillColor = hueAt(now + offset)
		end
	end
end)
