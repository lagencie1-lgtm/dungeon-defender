-- The Trading Plaza's ships out on the water (models tagged "PlazaBob" by server/PlazaBuilder): a slow, small bob and
-- roll on each client, so the harbour feels alive without any server traffic. Sine motion, 0.25 studs and under 1.2
-- degrees, periods of 5-8 seconds (6A: small, calm, never on the player's path).
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local boats = {}

local function add(model)
	if model:IsA("Model") and not boats[model] then
		boats[model] = { base = model:GetPivot(), phase = (#model:GetFullName() * 1.7) % 6.28 }
	end
end

CollectionService:GetInstanceAddedSignal("PlazaBob"):Connect(add)
CollectionService:GetInstanceRemovedSignal("PlazaBob"):Connect(function(model)
	boats[model] = nil
end)
for _, model in CollectionService:GetTagged("PlazaBob") do
	add(model)
end

RunService.RenderStepped:Connect(function()
	if next(boats) == nil then
		return
	end
	local t = os.clock()
	for model, b in boats do
		if model.Parent then
			local bob = math.sin(t * 0.9 + b.phase) * 0.25
			local roll = math.sin(t * 0.75 + b.phase * 1.3) * math.rad(1.2)
			model:PivotTo(b.base * CFrame.new(0, bob, 0) * CFrame.Angles(0, 0, roll))
		else
			boats[model] = nil
		end
	end
end)
