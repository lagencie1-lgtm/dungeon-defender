-- Simple flat icons drawn from UI shapes, all in one style (no emoji).
-- Icons.Draw(parent, name, color) fills the parent with the icon.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Art = require(ReplicatedStorage.Shared.Art)

local Icons = {}

local function frame(parent, props, radius)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		f[k] = v
	end
	if radius then
		local c = Instance.new("UICorner")
		c.CornerRadius = radius
		c.Parent = f
	end
	f.Parent = parent
	return f
end

local ROUND = UDim.new(0.5, 0)
local SOFT = UDim.new(0.18, 0)

-- an outlined ring (circle with a stroke and no fill)
local function ring(parent, pos, size, color, thickness)
	local r = frame(parent, { Position = pos, Size = size, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1 }, ROUND)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 3
	s.Parent = r
	return r
end

local DRAW = {}

DRAW.Shop = function(box, c) -- a shopping bag
	frame(box, { Position = UDim2.fromScale(0.2, 0.38), Size = UDim2.fromScale(0.6, 0.52), BackgroundColor3 = c }, SOFT)
	local clip = frame(box, { Position = UDim2.fromScale(0.3, 0.12), Size = UDim2.fromScale(0.4, 0.28), BackgroundTransparency = 1,
		ClipsDescendants = true })
	ring(clip, UDim2.fromScale(0.5, 1), UDim2.fromScale(0.85, 1.6), c, 3)
end

DRAW.Daily = function(box, c) -- a gift box
	frame(box, { Position = UDim2.fromScale(0.18, 0.38), Size = UDim2.fromScale(0.64, 0.5), BackgroundColor3 = c }, SOFT)
	frame(box, { Position = UDim2.fromScale(0.13, 0.26), Size = UDim2.fromScale(0.74, 0.16), BackgroundColor3 = c }, SOFT)
	local dark = c:Lerp(Color3.new(0, 0, 0), 0.45)
	frame(box, { Position = UDim2.fromScale(0.45, 0.26), Size = UDim2.fromScale(0.1, 0.62), BackgroundColor3 = dark })
	ring(box, UDim2.fromScale(0.4, 0.2), UDim2.fromScale(0.16, 0.14), c, 3)
	ring(box, UDim2.fromScale(0.6, 0.2), UDim2.fromScale(0.16, 0.14), c, 3)
end

DRAW.Backpack = function(box, c) -- a bag with a flap and a strap
	frame(box, { Position = UDim2.fromScale(0.22, 0.2), Size = UDim2.fromScale(0.56, 0.68), BackgroundColor3 = c }, UDim.new(0.25, 0))
	frame(box, { Position = UDim2.fromScale(0.22, 0.2), Size = UDim2.fromScale(0.56, 0.26), BackgroundColor3 = c:Lerp(Color3.new(0, 0, 0), 0.3) },
		UDim.new(0.25, 0))
	frame(box, { Position = UDim2.fromScale(0.34, 0.6), Size = UDim2.fromScale(0.32, 0.16), BackgroundColor3 = c:Lerp(Color3.new(0, 0, 0), 0.3) },
		SOFT)
end

DRAW.Heroes = function(box, c) -- two crossed swords
	for _, angle in { 45, -45 } do
		local blade = frame(box, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.12, 0.8), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = c, Rotation = angle }, UDim.new(0.4, 0))
		frame(blade, { Position = UDim2.fromScale(-1.2, 0.72), Size = UDim2.fromScale(3.4, 0.07), BackgroundColor3 = c })
	end
end

DRAW.Quests = function(box, c) -- a scroll
	frame(box, { Position = UDim2.fromScale(0.24, 0.2), Size = UDim2.fromScale(0.52, 0.62), BackgroundColor3 = c }, UDim.new(0.08, 0))
	for _, y in { 0.16, 0.78 } do
		frame(box, { Position = UDim2.fromScale(0.16, y), Size = UDim2.fromScale(0.68, 0.1), BackgroundColor3 = c:Lerp(Color3.new(0, 0, 0), 0.3) },
			ROUND)
	end
	local ink = c:Lerp(Color3.new(0, 0, 0), 0.55)
	for i = 0, 2 do
		frame(box, { Position = UDim2.fromScale(0.32, 0.36 + i * 0.12), Size = UDim2.fromScale(i == 2 and 0.22 or 0.36, 0.05), BackgroundColor3 = ink },
			ROUND)
	end
end

DRAW.Pets = function(box, c) -- a paw print
	frame(box, { Position = UDim2.fromScale(0.5, 0.64), Size = UDim2.fromScale(0.42, 0.34), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = c }, ROUND)
	for _, p in { { 0.24, 0.4 }, { 0.4, 0.24 }, { 0.6, 0.24 }, { 0.76, 0.4 } } do
		frame(box, { Position = UDim2.fromScale(p[1], p[2]), Size = UDim2.fromScale(0.17, 0.2), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = c }, ROUND)
	end
end

DRAW.Summon = function(box, c) -- a hanging banner on a pole, its tail cut in two points
	frame(box, { Position = UDim2.fromScale(0.16, 0.12), Size = UDim2.fromScale(0.68, 0.08), BackgroundColor3 = c }, SOFT)
	frame(box, { Position = UDim2.fromScale(0.26, 0.2), Size = UDim2.fromScale(0.48, 0.5), BackgroundColor3 = c })
	for _, x in { 0.26, 0.5 } do
		local tail = frame(box, { Position = UDim2.fromScale(x + 0.12, 0.7), Size = UDim2.fromScale(0.17, 0.17),
			AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, BackgroundColor3 = c })
		tail.ZIndex = box.ZIndex
	end
	frame(box, { Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.16, 0.16), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = c:Lerp(Color3.new(0, 0, 0), 0.55) }, ROUND)
end

DRAW.Season = function(box, c) -- a trophy cup
	frame(box, { Position = UDim2.fromScale(0.26, 0.14), Size = UDim2.fromScale(0.48, 0.42), BackgroundColor3 = c }, UDim.new(0.45, 0))
	frame(box, { Position = UDim2.fromScale(0.26, 0.14), Size = UDim2.fromScale(0.48, 0.18), BackgroundColor3 = c })
	frame(box, { Position = UDim2.fromScale(0.45, 0.52), Size = UDim2.fromScale(0.1, 0.2), BackgroundColor3 = c })
	frame(box, { Position = UDim2.fromScale(0.3, 0.72), Size = UDim2.fromScale(0.4, 0.12), BackgroundColor3 = c }, SOFT)
	ring(box, UDim2.fromScale(0.24, 0.3), UDim2.fromScale(0.18, 0.2), c, 3)
	ring(box, UDim2.fromScale(0.76, 0.3), UDim2.fromScale(0.18, 0.2), c, 3)
end

DRAW.Looks = function(box, c) -- a tunic: body, two sleeves, a darker collar and belt
	local dark = c:Lerp(Color3.new(0, 0, 0), 0.4)
	for _, side in { -1, 1 } do
		frame(box, { Position = UDim2.fromScale(0.5 + side * 0.27, 0.34), Size = UDim2.fromScale(0.2, 0.36),
			AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = c, Rotation = side * 32 }, SOFT)
	end
	frame(box, { Position = UDim2.fromScale(0.29, 0.18), Size = UDim2.fromScale(0.42, 0.7), BackgroundColor3 = c }, SOFT)
	frame(box, { Position = UDim2.fromScale(0.5, 0.17), Size = UDim2.fromScale(0.18, 0.12), AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = dark }, ROUND)
	frame(box, { Position = UDim2.fromScale(0.29, 0.56), Size = UDim2.fromScale(0.42, 0.08), BackgroundColor3 = dark })
end

DRAW.Gem = function(box, c) -- a diamond
	frame(box, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.56, 0.56), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = c, Rotation = 45 }, UDim.new(0.12, 0))
	frame(box, { Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.2, 0.2), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.4, Rotation = 45 }, UDim.new(0.2, 0))
end

DRAW.Gold = function(box, c) -- a coin
	frame(box, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.72), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = c }, ROUND)
	ring(box, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.46, 0.46), c:Lerp(Color3.new(0, 0, 0), 0.35), 2)
end

DRAW.Check = function(box, c) -- a tick: a short and a long bar
	frame(box, { Position = UDim2.fromScale(0.3, 0.62), Size = UDim2.fromScale(0.34, 0.14), AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = 45, BackgroundColor3 = c }, ROUND)
	frame(box, { Position = UDim2.fromScale(0.58, 0.48), Size = UDim2.fromScale(0.62, 0.14), AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = -50, BackgroundColor3 = c }, ROUND)
end

DRAW.HexLantern = function(box, c) -- a hanging lantern: hook ring, cap, glowing glass, base (until its painting, Dec 20+)
	local dark = Color3.fromRGB(60, 58, 56)
	ring(box, UDim2.fromScale(0.5, 0.12), UDim2.fromScale(0.2, 0.16), dark, 3)
	frame(box, { Position = UDim2.fromScale(0.27, 0.2), Size = UDim2.fromScale(0.46, 0.1), BackgroundColor3 = dark }, SOFT)
	-- (no bar down the glass: at card size two dark bars read as a pause sign)
	ring(box, UDim2.fromScale(0.5, 0.52), UDim2.fromScale(0.84, 0.84), c:Lerp(Color3.new(1, 1, 1), 0.2), 2)
	frame(box, { Position = UDim2.fromScale(0.29, 0.3), Size = UDim2.fromScale(0.42, 0.44), BackgroundColor3 = c }, SOFT)
	frame(box, { Position = UDim2.fromScale(0.4, 0.38), Size = UDim2.fromScale(0.2, 0.28), BackgroundColor3 = c:Lerp(Color3.new(1, 1, 0.85), 0.65) }, ROUND)
	frame(box, { Position = UDim2.fromScale(0.25, 0.74), Size = UDim2.fromScale(0.5, 0.1), BackgroundColor3 = dark }, SOFT)
end

-- The new defenders' cards (2026-12-18): drawn stand-ins until their paintings are made. Each reads by one shape.
DRAW.tower_manawell = function(box, c) -- a round well with a little roof
	local stone = Color3.fromRGB(150, 144, 136)
	frame(box, { Position = UDim2.fromScale(0.16, 0.1), Size = UDim2.fromScale(0.68, 0.12), BackgroundColor3 = c:Lerp(Color3.new(0, 0, 0), 0.35) }, SOFT)
	frame(box, { Position = UDim2.fromScale(0.24, 0.2), Size = UDim2.fromScale(0.07, 0.34), BackgroundColor3 = Color3.fromRGB(120, 85, 50) })
	frame(box, { Position = UDim2.fromScale(0.69, 0.2), Size = UDim2.fromScale(0.07, 0.34), BackgroundColor3 = Color3.fromRGB(120, 85, 50) })
	frame(box, { Position = UDim2.fromScale(0.14, 0.52), Size = UDim2.fromScale(0.72, 0.36), BackgroundColor3 = stone }, SOFT)
	frame(box, { Position = UDim2.fromScale(0.24, 0.48), Size = UDim2.fromScale(0.52, 0.16), BackgroundColor3 = c }, ROUND)
end
DRAW.tower_wardrum = function(box, c) -- a drum seen from the side, two sticks crossed over it
	frame(box, { Position = UDim2.fromScale(0.18, 0.4), Size = UDim2.fromScale(0.64, 0.46), BackgroundColor3 = c }, SOFT)
	frame(box, { Position = UDim2.fromScale(0.14, 0.32), Size = UDim2.fromScale(0.72, 0.16), BackgroundColor3 = Color3.fromRGB(235, 220, 185) }, ROUND)
	for _, turn in { -35, 35 } do
		frame(box, { Position = UDim2.fromScale(0.5, 0.24), Size = UDim2.fromScale(0.5, 0.07), AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = turn, BackgroundColor3 = Color3.fromRGB(120, 85, 50) }, ROUND)
	end
end
DRAW.tower_catapult = function(box, c) -- a throwing arm on a frame, a boulder at its tip
	local wood = Color3.fromRGB(120, 85, 50)
	frame(box, { Position = UDim2.fromScale(0.12, 0.76), Size = UDim2.fromScale(0.76, 0.12), BackgroundColor3 = wood }, SOFT)
	frame(box, { Position = UDim2.fromScale(0.44, 0.44), Size = UDim2.fromScale(0.1, 0.36), BackgroundColor3 = wood })
	frame(box, { Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromScale(0.74, 0.09), AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = -32, BackgroundColor3 = wood:Lerp(Color3.new(1, 1, 1), 0.15) }, ROUND)
	frame(box, { Position = UDim2.fromScale(0.62, 0.08), Size = UDim2.fromScale(0.28, 0.28), BackgroundColor3 = c }, ROUND)
end
DRAW.tower_venom = function(box, c) -- a flower: four petals round a bulb, on a stalk
	frame(box, { Position = UDim2.fromScale(0.46, 0.5), Size = UDim2.fromScale(0.08, 0.42), BackgroundColor3 = Color3.fromRGB(70, 130, 55) })
	for _, turn in { 0, 90, 45, 135 } do
		frame(box, { Position = UDim2.fromScale(0.5, 0.34), Size = UDim2.fromScale(0.62, 0.2), AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = turn, BackgroundColor3 = Color3.fromRGB(150, 70, 160) }, ROUND)
	end
	frame(box, { Position = UDim2.fromScale(0.36, 0.2), Size = UDim2.fromScale(0.28, 0.28), BackgroundColor3 = c }, ROUND)
end
DRAW.tower_thorn = function(box, c) -- three thorns fanned out of a low mound
	for _, turn in { -28, 0, 28 } do
		frame(box, { Position = UDim2.fromScale(0.5 + turn * 0.006, 0.42), Size = UDim2.fromScale(0.1, 0.56), AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = turn, BackgroundColor3 = c }, ROUND)
	end
	frame(box, { Position = UDim2.fromScale(0.16, 0.66), Size = UDim2.fromScale(0.68, 0.22), BackgroundColor3 = Color3.fromRGB(110, 80, 50) }, ROUND)
end
DRAW.tower_prism = function(box, c) -- a diamond on a tripod, a ray out of it
	frame(box, { Position = UDim2.fromScale(0.5, 0.34), Size = UDim2.fromScale(0.34, 0.34), AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = 45, BackgroundColor3 = c })
	for _, turn in { -18, 18 } do
		frame(box, { Position = UDim2.fromScale(0.5 + turn * 0.008, 0.72), Size = UDim2.fromScale(0.08, 0.4), AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = turn, BackgroundColor3 = Color3.fromRGB(190, 150, 70) }, ROUND)
	end
	frame(box, { Position = UDim2.fromScale(0.62, 0.14), Size = UDim2.fromScale(0.3, 0.07), Rotation = -30, BackgroundColor3 = Color3.fromRGB(255, 240, 170) }, ROUND)
end
DRAW.tower_gale = function(box, c) -- a post with two wings
	frame(box, { Position = UDim2.fromScale(0.42, 0.2), Size = UDim2.fromScale(0.16, 0.68), BackgroundColor3 = Color3.fromRGB(120, 85, 55) }, ROUND)
	for _, side in { -1, 1 } do
		frame(box, { Position = UDim2.fromScale(0.5 + side * 0.24, 0.3), Size = UDim2.fromScale(0.34, 0.14), AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = -22 * side, BackgroundColor3 = c }, ROUND)
	end
end
DRAW.tower_hive = function(box, c) -- three stacked rounds, a dark door
	for i, w in { 0.62, 0.5, 0.36 } do
		frame(box, { Position = UDim2.fromScale(0.5, 0.74 - (i - 1) * 0.2), Size = UDim2.fromScale(w, 0.26), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = c }, ROUND)
	end
	frame(box, { Position = UDim2.fromScale(0.43, 0.66), Size = UDim2.fromScale(0.14, 0.14), BackgroundColor3 = Color3.fromRGB(40, 28, 16) }, ROUND)
end
DRAW.tower_guard = function(box, c) -- a shield with a spear behind it
	frame(box, { Position = UDim2.fromScale(0.64, 0.08), Size = UDim2.fromScale(0.07, 0.84), Rotation = 14, BackgroundColor3 = Color3.fromRGB(110, 80, 50) }, ROUND)
	frame(box, { Position = UDim2.fromScale(0.2, 0.24), Size = UDim2.fromScale(0.48, 0.56), BackgroundColor3 = c }, SOFT)
	frame(box, { Position = UDim2.fromScale(0.4, 0.3), Size = UDim2.fromScale(0.08, 0.44), BackgroundColor3 = Color3.fromRGB(235, 225, 200) }, ROUND)
end

DRAW.Lock = function(box, c) -- a padlock
	frame(box, { Position = UDim2.fromScale(0.25, 0.44), Size = UDim2.fromScale(0.5, 0.42), BackgroundColor3 = c }, SOFT)
	local clip = frame(box, { Position = UDim2.fromScale(0.3, 0.12), Size = UDim2.fromScale(0.4, 0.34), BackgroundTransparency = 1,
		ClipsDescendants = true })
	ring(clip, UDim2.fromScale(0.5, 1), UDim2.fromScale(0.8, 1.6), c, 4)
	frame(box, { Position = UDim2.fromScale(0.46, 0.56), Size = UDim2.fromScale(0.08, 0.16), BackgroundColor3 = c:Lerp(Color3.new(0, 0, 0), 0.6) },
		ROUND)
end

DRAW.Trade = function(box, c) -- two arrows passing each other (stand-in until the painted icon "trade" is uploaded)
	local dark = c:Lerp(Color3.new(0, 0, 0), 0.35)
	for _, a in { { 0.34, 0.5, 0, c }, { 0.66, 0.5, 180, dark } } do
		local y, shaft = a[1], a[4]
		frame(box, { Position = UDim2.fromScale(0.16, y - 0.07), Size = UDim2.fromScale(0.56, 0.14), BackgroundColor3 = shaft,
			Rotation = a[3] }, SOFT)
	end
	frame(box, { Position = UDim2.fromScale(0.74, 0.34), Size = UDim2.fromScale(0.22, 0.22), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = c, Rotation = 45 }, UDim.new(0.1, 0))
	frame(box, { Position = UDim2.fromScale(0.26, 0.66), Size = UDim2.fromScale(0.22, 0.22), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = dark, Rotation = 45 }, UDim.new(0.1, 0))
end

DRAW.Book = function(box, c) -- an open book (stand-in until the painted icon "book" is uploaded)
	local dark = c:Lerp(Color3.new(0, 0, 0), 0.4)
	for _, side in { -1, 1 } do
		frame(box, { Position = UDim2.fromScale(0.5 + side * 0.19, 0.5), Size = UDim2.fromScale(0.36, 0.56),
			AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = c, Rotation = side * 6 }, SOFT)
		for line = 0, 2 do
			frame(box, { Position = UDim2.fromScale(0.5 + side * 0.19, 0.38 + line * 0.12), Size = UDim2.fromScale(0.22, 0.04),
				AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = dark, Rotation = side * 6 })
		end
	end
	frame(box, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.05, 0.6), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = dark })
end

-- draws an icon into a square box inside `parent`, keeping it square
DRAW.Guild = function(box, c) -- a shield: square top, rounded point below, a darker band across (stand-in until a painted "guild" icon)
	frame(box, { Position = UDim2.fromScale(0.2, 0.14), Size = UDim2.fromScale(0.6, 0.42), BackgroundColor3 = c }, UDim.new(0.08, 0))
	local point = frame(box, { Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.43, 0.43), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = c, Rotation = 45 }, UDim.new(0.12, 0))
	point.ZIndex = box.ZIndex
	frame(box, { Position = UDim2.fromScale(0.2, 0.3), Size = UDim2.fromScale(0.6, 0.1), BackgroundColor3 = c:Lerp(Color3.new(0, 0, 0), 0.4) })
end

function Icons.Draw(parent, name, color, props)
	local box = Instance.new("Frame")
	box.Name = "Icon"
	box.BackgroundTransparency = 1
	box.Size = UDim2.fromScale(1, 1)
	for k, v in props or {} do
		box[k] = v
	end
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = box
	box.Parent = parent
	-- painted icon when it's uploaded, otherwise the simple drawn shape
	local function showImage(image)
		for _, child in box:GetChildren() do
			if not child:IsA("UIAspectRatioConstraint") then
				child:Destroy()
			end
		end
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = image
		img.ScaleType = Enum.ScaleType.Fit
		img.Parent = box
	end
	local image = Art.Image(name)
	if image then
		showImage(image)
		return box
	end
	local draw = DRAW[name]
	if draw then
		draw(box, color or Color3.fromRGB(230, 190, 110))
	end
	if Art.Has(name) then
		-- the painting is still loading: swap it in when it arrives
		task.spawn(function()
			local folder = ReplicatedStorage:WaitForChild("ArtImages", 30)
			if not folder then
				return
			end
			local key = string.lower(name)
			if not folder:GetAttribute(key) then
				folder:GetAttributeChangedSignal(key):Wait()
			end
			if box.Parent then
				showImage(folder:GetAttribute(key))
			end
		end)
	end
	return box
end

return Icons
