-- Asset gallery, client side (see Gallery.server.luau): holds each view, hides the game's own screens and draws the
-- view's number as a bar code strip along the bottom edge (cut off again by scripts/asset_gallery.py).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local cue = ReplicatedStorage:WaitForChild("GalleryCue")
local images = ReplicatedStorage:WaitForChild("ArtImages")
local gui = Instance.new("ScreenGui")
gui.Name = "GalleryBar"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100000
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local BITS, CELL = 12, 16
-- magenta corners: top-left, and the strip's own two ends (the script finds the 3D view by them)
local function box(x, xo, y, yo, w, h, color)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Position = UDim2.new(x, xo, y, yo)
	f.Size = UDim2.fromOffset(w, h)
	f.ZIndex = 50
	f.Parent = gui
	return f
end
local MAGENTA = Color3.fromRGB(255, 0, 255)
box(0, 0, 0, 0, CELL, CELL, MAGENTA)
box(1, -CELL, 1, -CELL, CELL, CELL, MAGENTA)
box(0, 0, 1, -CELL, CELL, CELL, MAGENTA)
local cells = {}
for i = 1, BITS do
	cells[i] = box(0, i * CELL, 1, -CELL, CELL, CELL, Color3.new(0, 0, 0))
end
local function show(code)
	for i = 1, BITS do
		cells[i].BackgroundColor3 = bit32.btest(code, bit32.lshift(1, i - 1)) and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)
	end
end
show(0)
task.spawn(function()
	while true do
		pcall(function()
			game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
		end)
		for _, g in gui.Parent:GetChildren() do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
				g.Enabled = false
			end
		end
		for _, b in workspace:FindFirstChild("Gallery") and Players.LocalPlayer.Character and Players.LocalPlayer.Character:GetDescendants() or {} do
			if b:IsA("BillboardGui") then
				b.Enabled = false
			end
		end
		task.wait(0.25)
	end
end)
-- (paints stream in by how big they are drawn: a picture taken half a second after the camera arrived showed smeared
-- faces that are sharp two seconds later, 2026-12-24)
local SETTLE = ReplicatedStorage:GetAttribute("GallerySettle") or 3
local HOLD = SETTLE + 0.45
local camera = workspace.CurrentCamera
local page
cue.OnClientEvent:Connect(function(what, code, a, b, c)
	if what == "shop" then
		local Remotes = require(ReplicatedStorage.Shared.Remotes)
		for id, skin in require(ReplicatedStorage.Shared.Store).Skins do
			if skin.Outfit == code then
				Remotes.GetLookPreview:InvokeServer("Skins", id, false)
			end
		end
	elseif what == "load" then
		local folder = workspace:WaitForChild("Gallery", 5)
		local list = {}
		for _, d in folder and folder:GetDescendants() or {} do
			if d:IsA("MeshPart") or d:IsA("SpecialMesh") then
				table.insert(list, d)
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
		cue:FireServer("loaded")
	elseif what == "view" then
		local stop = os.clock() + HOLD
		local shown = false
		while os.clock() < stop do
			camera.CameraType = Enum.CameraType.Scriptable
			local view = camera.ViewportSize
			local fov = b
			if c then
				-- (the whole row in the view, seen from 18 degrees above)
				local tall = math.tan(math.rad(b) / 2)
				local wide = tall * view.X / view.Y
				local d = math.max(c.width / 2 / wide, c.height / 2 / tall) * 1.08 + c.depth
				local up = math.rad(18)
				a = CFrame.lookAt(c.target + Vector3.new(0, math.sin(up), -math.cos(up)) * d, c.target)
			else
				-- (cut to a phone's 19.5:9 afterwards: opened up so the cut picture shows the game's own field of view)
				local cut = view.X * 9 / 19.5 / view.Y
				if b == 70 and cut < 1 then
					fov = math.deg(2 * math.atan(math.tan(math.rad(35)) / cut))
				end
			end
			camera.FieldOfView = fov
			camera.CFrame = a
			camera.Focus = a * CFrame.new(0, 0, -20)
			if not shown and os.clock() > stop - HOLD + SETTLE then
				shown = true
				show(code)
			end
			RunService.RenderStepped:Wait()
		end
		show(0)
		cue:FireServer(code)
	elseif what == "icons" then
		if page then
			page:Destroy()
		end
		page = Instance.new("Frame")
		page.Size = UDim2.fromScale(1, 1)
		page.BackgroundColor3 = Color3.fromRGB(58, 42, 32)
		page.BorderSizePixel = 0
		page.Parent = gui
		local list = {}
		for i, name in a do
			local col, row = (i - 1) % 4, (i - 1) // 4
			for _, px in { 0, 48 } do
				local im = Instance.new("ImageLabel")
				im.BackgroundTransparency = 1
				im.ScaleType = Enum.ScaleType.Fit
				im.Image = images:GetAttribute(name) or ""
				im.AnchorPoint = Vector2.new(0.5, 0.5)
				im.Position = px == 0 and UDim2.fromScale(0.118 + col * 0.25, 0.27 + row * 0.47) or UDim2.fromScale(0.23 + col * 0.25, 0.27 + row * 0.47)
				im.Size = px == 0 and UDim2.fromScale(0.42, 0.42) or UDim2.fromOffset(px, px)
				im.SizeConstraint = px == 0 and Enum.SizeConstraint.RelativeYY or Enum.SizeConstraint.RelativeXY
				im.Parent = page
				table.insert(list, im)
			end
			local n = Instance.new("TextLabel")
			n.BackgroundTransparency = 1
			n.Text = tostring(i)
			n.TextColor3 = Color3.new(1, 1, 1)
			n.TextSize = 24
			n.Font = Enum.Font.GothamBold
			n.Position = UDim2.new(0.2 + col * 0.25, 0, 0.36 + row * 0.47, 0)
			n.Size = UDim2.fromOffset(30, 30)
			n.Parent = page
		end
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
		task.wait(1.5)
		show(code)
		task.wait(0.7)
		show(0)
		cue:FireServer(code)
	end
end)
