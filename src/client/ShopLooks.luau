local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local GearLooks = require(ReplicatedStorage.Shared.GearLooks)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Store = require(ReplicatedStorage.Shared.Store)
local Ui = require(script.Parent.Ui)
local Gamepad = require(script.Parent.Gamepad)

local ShopLooks = {}
local player = Players.LocalPlayer
local make, label, button = Ui.make, Ui.label, Ui.button
local selectedColor = Color3.fromRGB(104, 76, 48)
local buyColor = Color3.fromRGB(40, 120, 150)
local wearColor = Color3.fromRGB(59, 113, 71)
local inactiveColor = Color3.fromRGB(69, 64, 65)

local function attributeTable(name)
	local ok, data = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute(name) or "{}")
	return ok and type(data) == "table" and data or {}
end

local function catalog(kind, category)
	local entries = {}
	if kind == "Skins" then
		local owned = attributeTable("OwnedSkins")
		local equipped = attributeTable("EquippedSkins")
		for _, id in Store.SkinOrder do
			local skin = Store.Skins[id]
			local group = Config.Towers[skin.Target] and "Defenders" or skin.Target
			local isOwned = owned[id] == true
			-- (pet looks are a colour wash, and Roblox doesn't tint a painted model: every one looked like the player's
			-- own pet, Lemp 2026-12-15 "all the pets show the same dragon". Out of the shop until they are repainted.)
			if group ~= category or (skin.NotForSale and not isOwned) or skin.Target == "Pet" then
				continue
			end
			local wearing = skin.Outfit and GearLooks.IsOutfitWorn(player, skin.Outfit) or equipped[skin.Target] == id
			local detail = skin.Description or (Config.Towers[skin.Target] and Config.Towers[skin.Target].DisplayName)
			if skin.Outfit and skin.Outfit ~= "Original" then
				detail = detail .. " · 5-piece outfit"
			end
			-- themed skins: the free path (theme tokens from map wins), shown with the player's count as the next goal
			local tokens = player:GetAttribute("ThemeTokens") or 0
			if skin.TokenPrice and not isOwned then
				detail = detail .. " · or " .. skin.TokenPrice .. " theme tokens from map wins (you have " .. tokens .. ")"
			end
			table.insert(entries, { Id = id, Name = skin.Name, Color = skin.Primary, Detail = detail,
				Price = Store.PriceOf(id), Owned = isOwned, Wearing = wearing, Outfit = skin.Outfit, Target = skin.Target,
				UseTokens = skin.TokenPrice ~= nil and tokens >= skin.TokenPrice, TokenPrice = skin.TokenPrice,
				Robux = skin.Robux, ProductId = skin.Product and Store.Products[skin.Product].Id or nil,
				Wearable = skin.Target == "Cape" or skin.Outfit ~= nil, Stages = Store.SkinStages(skin) })
		end
	else
		local slot = GearLooks.BySlot[kind]
		local owned = attributeTable("Owned")[kind] or {}
		local equipped = player:GetAttribute("Equipped" .. slot.Field)
		for _, item in GearLooks.Items[kind] do
			if item.Found and owned[item.Id] ~= true then
				continue -- the wardrobe shows only the drop looks you have found (the codex lists the rest)
			end
			local detail = item.Finish
			local isOwned = owned[item.Id] == true
			if item.SetPiece and not isOwned then
				-- a set piece: gems (the free path) or Robux; boots and amulets come only with the full set for now
				detail = item.ComingSoon and "Comes with the full set (Shop > Skins > Outfits)"
					or ("Or R$ " .. item.Robux .. " · looks only, your stats stay")
			elseif item.Found then
				detail = "Found in a drop · looks only, your stats stay"
			elseif item.RebirthOnly then
				detail = "Unlocked by your first Rebirth"
			elseif item.Id == slot.Default then
				detail = "Shows the gear you have on"
			elseif item.Baguette then
				detail = "A baguette for the Swordmaster"
			end
			table.insert(entries, { Id = item.Id, Name = item.Name, Color = item.PaintTint or item.Color, Detail = detail,
				Price = item.Price, Owned = isOwned, Wearing = equipped == item.Id, Reward = item.RebirthOnly,
				SoonPiece = item.ComingSoon, GemsOrRobux = item.SetPiece and not item.ComingSoon and item.Robux or nil,
				PieceProductId = item.Product and Store.Products[item.Product] and Store.Products[item.Product].Id or nil,
				Wearable = true })
		end
	end
	return entries
end

local function actionText(entry)
	if entry.Wearing then
		return entry.Target and not entry.Outfit and "Take off" or "Equipped"
	elseif entry.Owned then
		return entry.Outfit and "Equip outfit" or "Equip"
	elseif entry.Reward then
		return "Reward only"
	elseif entry.SoonPiece then
		return "With the full set"
	elseif entry.UseTokens then
		return "Unlock: " .. entry.TokenPrice .. " tokens"
	elseif entry.Robux then
		return entry.ProductId ~= 0 and ("Buy R$ " .. entry.Robux) or "Robux: soon"
	elseif entry.GemsOrRobux then
		return entry.Price .. " gems" -- (half a button: the Robux price sits on the button beside it)
	end
	return entry.Price == 0 and "Claim free" or "Buy " .. entry.Price .. " gems"
end

-- `top` = where the row of category buttons starts, `tap` = their height (the list and preview go under them)
function ShopLooks.new(shop, list, notify, top, tap)
	top, tap = top or 104, tap or 44
	local contentTop = top + tap + 8
	-- the preview on the left, the list on the right: on a phone the bottom-left corner is where the thumb rests on
	-- Roblox's thumbstick, so no button of this screen sits there (device pass "Thumbs"). Equip and Turn go on top.
	local panel = make("Frame", { Name = "LookDisplay", Size = UDim2.new(0.42, -8, 1, -contentTop - 12),
		Position = UDim2.fromOffset(16, contentTop), ZIndex = 22, Parent = shop,
		BackgroundColor3 = Color3.fromRGB(47, 33, 27), Visible = false },
		{ Ui.corner(12), Ui.stroke(Color3.fromRGB(144, 105, 56), 2) })
	local action = button({ Size = UDim2.new(1, -28 - tap, 0, tap), Position = UDim2.fromOffset(10, 10),
		Text = "", ZIndex = 24, Parent = panel })
	-- a set piece not owned yet: gems on the left button (action), Robux on this one beside it
	local robux = button({ Name = "BuyRobux", Size = UDim2.new(0.5, -18 - tap / 2, 0, tap), Position = UDim2.new(0.5, -tap / 2, 0, 10),
		Text = "", BackgroundColor3 = Color3.fromRGB(40, 150, 80), ZIndex = 24, Visible = false, Parent = panel })
	local turn = button({ Size = UDim2.fromOffset(tap, tap), Position = UDim2.new(1, -10, 0, 10),
		AnchorPoint = Vector2.new(1, 0), Text = "Turn", ZIndex = 24, Visible = false, Parent = panel })
	local name = label({ Size = UDim2.new(1, -20, 0, 23), Position = UDim2.fromOffset(10, tap + 16),
		TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 24, Parent = panel })
	local detail = label({ Size = UDim2.new(1, -20, 0, 19), Position = UDim2.fromOffset(10, tap + 41),
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Ui.TEXT_DIM, Text = "", ZIndex = 24, Parent = panel })
	-- (a lighter, warmer back wall and more fill light: dark armour on the near-black wall read as "empty" or "a dark
	-- muddy figure" on every device, full check 2026-12-21)
	local viewport = make("ViewportFrame", { Name = "SkinPreview", Size = UDim2.new(1, -20, 1, -tap - 76),
		Position = UDim2.fromOffset(10, tap + 66), BackgroundColor3 = Color3.fromRGB(92, 78, 66), ZIndex = 23,
		Ambient = Color3.fromRGB(214, 202, 194), LightColor = Color3.fromRGB(255, 240, 214),
		LightDirection = Vector3.new(-1, -2, -2), Parent = panel }, { Ui.corner(7) })
	local camera = make("Camera", { FieldOfView = 36, Parent = viewport })
	viewport.CurrentCamera = camera
	-- the small preview is too small to judge a look on a phone (Lemp 2026-12-15): this opens it full screen, and a
	-- piece of gear, an outfit or a cape is shown on the player's own hero ("Try on")
	local bigView = button({ Name = "FullView", Size = UDim2.fromOffset(tap * 2.6, tap), Position = UDim2.new(1, -16, 1, -16),
		AnchorPoint = Vector2.new(1, 1), Text = "Full view", ZIndex = 25, Visible = false, Parent = panel })
	if Ui.isTouch then
		-- Phones (full check 2026-12-21: the R$ 399 outfit's preview was 56 px high on the smallest phone, with Try on
		-- lying over it, so the shop sold a look nobody could see). The picture gets all the room under the buttons:
		-- the name goes (the picked row in the list says it), the detail is one block at a fixed size, and Try on is a
		-- small button in the corner, beside a figure that stands in the middle.
		name.Visible = false
		detail.Position = UDim2.fromOffset(10, tap + 14)
		detail.Size = UDim2.new(1, -20, 0, 40)
		detail.TextScaled = false
		detail.TextSize = 19 -- (11 px at the smallest phone's scale, 0.58)
		detail.TextWrapped = true
		detail.TextTruncate = Enum.TextTruncate.AtEnd
		detail.TextYAlignment = Enum.TextYAlignment.Top
		viewport.Position = UDim2.fromOffset(6, tap + 58)
		viewport.Size = UDim2.new(1, -12, 1, -tap - 64)
		bigView.Size = UDim2.fromOffset(tap * 1.9, tap)
		bigView.Position = UDim2.new(1, -10, 1, -10)
	end
	local status = label({ Size = UDim2.new(1, -30, 0, 34), Position = UDim2.new(0.5, 0, 0.5, (tap + 56) / 2),
		AnchorPoint = Vector2.new(0.5, 0.5), TextColor3 = Ui.TEXT_DIM, Text = "", ZIndex = 24, Parent = panel })
	local filters = make("Frame", { Name = "SkinCategories", Size = UDim2.new(1, -32, 0, tap),
		Position = UDim2.fromOffset(16, top), BackgroundTransparency = 1, Visible = false, ZIndex = 21, Parent = shop },
		{ make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder }) })

	local kind, category = nil, "Outfit"
	local entries, rows, selectedByGroup = {}, {}, {}
	local selected, model, request = nil, nil, 0
	local ready, busy, angle = false, false, 0
	local filterButtons = {}
	local rebuild, updateAction

	-- the box round what can be seen of a look: its whole bounding box also holds unseen parts (the root part, hit
	-- boxes), and framed on that the outfit stood a third of the preview high (full check 2026-12-21)
	local function seenBox(look)
		local box, size = look:GetBoundingBox()
		local low, high = nil, nil
		for _, part in look:GetDescendants() do
			if part:IsA("BasePart") and part.Transparency < 0.98 then
				local half = part.Size / 2
				for x = -1, 1, 2 do
					for y = -1, 1, 2 do
						for z = -1, 1, 2 do
							local corner = box:PointToObjectSpace(part.CFrame * Vector3.new(half.X * x, half.Y * y, half.Z * z))
							low = low and low:Min(corner) or corner
							high = high and high:Max(corner) or corner
						end
					end
				end
			end
		end
		if not low then
			return box, size
		end
		return box * CFrame.new((low + high) / 2), high - low
	end

	-- The camera stands as near as every corner of every seen part allows. (Framed on the box round the whole look, a
	-- figure holding a sword up stood 60% of the preview high: the box's far corners are empty air.)
	local function frameModel()
		if not model or viewport.AbsoluteSize.Y == 0 then
			return
		end
		local box = seenBox(model)
		local direction = Vector3.new(math.sin(angle), 0.16, -math.cos(angle)).Unit
		-- x across the picture, y up it, z towards the camera
		local facing = CFrame.lookAt(box.Position, box.Position - direction)
		local aspect = math.max(0.1, viewport.AbsoluteSize.X / viewport.AbsoluteSize.Y)
		local slope = math.tan(math.rad(camera.FieldOfView / 2))
		local distance = 1
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part.Transparency < 0.98 then
				local half = part.Size / 2
				for x = -1, 1, 2 do
					for y = -1, 1, 2 do
						for z = -1, 1, 2 do
							local p = facing:PointToObjectSpace(part.CFrame * Vector3.new(half.X * x, half.Y * y, half.Z * z))
							distance = math.max(distance, p.Z + math.abs(p.Y) / slope, p.Z + math.abs(p.X) / (slope * aspect))
						end
					end
				end
			end
		end
		camera.CFrame = CFrame.lookAt(box.Position + direction * distance * 1.08, box.Position)
	end

	turn.Activated:Connect(function()
		angle += math.pi / 3
		frameModel()
	end)
	viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(frameModel)

	---------------------------------------------------------------------------------------------------------------
	-- Full view / Try on: the selected look over the whole screen. Drag (or the right stick) turns it, pinch or the
	-- mouse wheel zooms. Buttons sit along the top: on a phone the bottom corners are the thumbs' (device pass).
	---------------------------------------------------------------------------------------------------------------
	-- (its own screen, drawn over every other panel and the hero's bars, edge to edge)
	local screen = make("ScreenGui", { Name = "LookViewer" .. shop.Name, ResetOnSpawn = false, DisplayOrder = 5,
		IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
	local big = Ui.isTouch and 56 or 50
	local viewer = make("Frame", { Name = "LookViewer", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(28, 22, 20),
		BackgroundTransparency = 0.04, ZIndex = 60, Visible = false, Active = true, Parent = screen })
	local viewerScale = make("UIScale", { Parent = viewer })
	local bigPort = make("ViewportFrame", { Name = "BigPreview", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(185, 171, 163), LightColor = Color3.fromRGB(255, 237, 204),
		LightDirection = Vector3.new(-1, -2, -2), ZIndex = 61, Active = true, Parent = viewer })
	local bigCamera = make("Camera", { FieldOfView = 34, Parent = bigPort })
	bigPort.CurrentCamera = bigCamera
	local back = button({ Name = "Back", Size = UDim2.fromOffset(big * 2.2, big), Position = UDim2.new(1, -14, 0, 62),
		AnchorPoint = Vector2.new(1, 0), Text = "Back", BackgroundColor3 = Color3.fromRGB(150, 50, 45), ZIndex = 63, Parent = viewer })
	local viewerAction = button({ Name = "ViewerAction", Size = UDim2.fromOffset(big * 4, big), Position = UDim2.new(1, -28 - big * 2.2, 0, 62),
		AnchorPoint = Vector2.new(1, 0), Text = "", ZIndex = 63, Parent = viewer })
	local viewerRobux = button({ Name = "ViewerRobux", Size = UDim2.fromOffset(big * 2.6, big),
		Position = UDim2.new(1, -42 - big * 6.2, 0, 62), AnchorPoint = Vector2.new(1, 0), Text = "",
		BackgroundColor3 = Color3.fromRGB(40, 150, 80), ZIndex = 63, Visible = false, Parent = viewer })
	-- (the name sits below the buttons, clear of Roblox's own buttons in the top-left corner)
	local viewerName = label({ Size = UDim2.new(0.7, 0, 0, 34), Position = UDim2.new(0.5, 0, 0, big + 74),
		AnchorPoint = Vector2.new(0.5, 0), Text = "", ZIndex = 63, Parent = viewer })
	local viewerHint = label({ Size = UDim2.new(0.6, 0, 0, 24), Position = UDim2.new(0.5, 0, 1, -14),
		AnchorPoint = Vector2.new(0.5, 1), TextColor3 = Ui.TEXT_DIM, ZIndex = 63, Parent = viewer,
		Text = Ui.isTouch and "Drag to turn · pinch to zoom" or "Drag to turn · scroll to zoom" })
	local viewerStatus = label({ Size = UDim2.new(0.6, 0, 0, 30), Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5), TextColor3 = Ui.TEXT_DIM, Text = "", ZIndex = 63, Parent = viewer })
	-- a themed tower skin: one button per level (bottom middle, clear of the thumb corners)
	local stageRow = make("Frame", { Name = "Levels", Size = UDim2.new(0, 0, 0, big), AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.new(0.5, 0, 1, -48), AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 1,
		ZIndex = 63, Visible = false, Parent = viewer },
		{ make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder }) })
	Ui.hideTouchControlsWhileOpen(viewer)

	local bigModel, bigRequest = nil, 0
	local spin, spinShown, zoom, zoomShown = 0, 0, 1, 1
	local dragging, lastDrag = nil, nil
	local openAmount = 0

	local function frameBig()
		if not bigModel or bigPort.AbsoluteSize.Y == 0 then
			return
		end
		local box, size = bigModel:GetBoundingBox()
		local direction = Vector3.new(math.sin(spinShown), 0.12, -math.cos(spinShown)).Unit
		local aspect = math.max(0.1, bigPort.AbsoluteSize.X / bigPort.AbsoluteSize.Y)
		local slope = math.tan(math.rad(bigCamera.FieldOfView / 2))
		local radius = size.Magnitude / 2
		-- the whole look in the middle 80 % of the screen's height (narrow screens: of its width)
		local distance = radius / (slope * math.min(1, aspect)) / 0.8 * zoomShown
		bigCamera.CFrame = CFrame.lookAt(box.Position + direction * distance, box.Position)
	end

	local function setBigModel(source)
		if bigModel then
			bigModel:Destroy()
		end
		bigModel = source and source:Clone() or nil
		if bigModel then
			bigModel.Parent = bigPort
			viewerStatus.Text = ""
			frameBig()
		end
	end

	local function closeViewer()
		bigRequest += 1
		viewer.Visible = false
		dragging = nil
		if bigModel then
			bigModel:Destroy()
			bigModel = nil
		end
	end

	local stageButtons = {}
	-- fetch a model from the server for the full view: the player's hero wearing the look, or a tower skin's level
	local function loadBig(entry, tryOn, stage)
		bigRequest += 1
		local token = bigRequest
		task.spawn(function()
			for attempt = 1, 3 do
				local ok, key = pcall(Remotes.GetLookPreview.InvokeServer, Remotes.GetLookPreview, kind, entry.Id, tryOn, stage)
				if token ~= bigRequest or not viewer.Visible then
					return
				end
				local transport = ok and key and player.PlayerGui:WaitForChild("ShopPreviewModels", 4)
				local source = transport and transport:WaitForChild(key, 4)
				if token ~= bigRequest or not viewer.Visible then
					return
				end
				if source then
					setBigModel(source)
					if source:GetAttribute("RearView") then
						spin = math.pi - 0.28
						spinShown = spin
						frameBig()
					end
					return
				end
				task.wait(0.4 * attempt)
			end
			if token == bigRequest then
				viewerStatus.Text = "Couldn't load it. Tap Back and try again"
			end
		end)
	end

	local function showStage(entry, stage)
		for id, b in stageButtons do
			b.BackgroundColor3 = id == stage and selectedColor or Ui.PANEL
		end
		viewerStatus.Text = "Loading…"
		loadBig(entry, false, stage)
	end

	local function openViewer()
		local entry = selected
		if not entry or not shop.Visible then
			return
		end
		viewerName.Text = entry.Name
		viewerHint.Text = Gamepad.active and "Right stick turns and zooms"
			or (Ui.isTouch and "Drag to turn · pinch to zoom" or "Drag to turn · scroll to zoom")
		spin = model and angle or 0.34
		spinShown, zoom, zoomShown = spin, 1, 1
		openAmount = 0
		viewerScale.Scale = 0.94
		viewer.Visible = true
		updateAction()
		-- the level buttons of a themed tower skin
		for _, b in stageButtons do
			b:Destroy()
		end
		table.clear(stageButtons)
		stageRow.Visible = entry.Stages ~= nil
		viewerHint.Position = UDim2.new(0.5, 0, 1, entry.Stages and (-big - 58) or -14)
		for i, stage in entry.Stages or {} do
			local b = button({ Name = stage.Id, Size = UDim2.fromOffset(big * 2.6, big), Text = stage.Text, LayoutOrder = i,
				ZIndex = 64, Parent = stageRow })
			b.Activated:Connect(function()
				showStage(entry, stage.Id)
			end)
			make("BindableEvent", { Name = "Press", Parent = b }).Event:Connect(function()
				showStage(entry, stage.Id)
			end)
			stageButtons[stage.Id] = b
		end
		for id, b in stageButtons do
			b.BackgroundColor3 = id == "l1" and selectedColor or Ui.PANEL
		end
		-- the small preview's model (level 1) shows at once; a try-on swaps in the player's own hero when it arrives
		bigRequest += 1
		setBigModel(not entry.Wearable and model or nil)
		viewerStatus.Text = bigModel and "" or "Putting it on…"
		if entry.Wearable or not model then
			loadBig(entry, entry.Wearable == true, nil)
		end
	end

	shop:GetPropertyChangedSignal("Visible"):Connect(function()
		if not shop.Visible and viewer.Visible then
			closeViewer()
		end
	end)
	bigView.Activated:Connect(openViewer)
	back.Activated:Connect(closeViewer)
	-- (the test build presses these through Press)
	make("BindableEvent", { Name = "Press", Parent = bigView }).Event:Connect(openViewer)
	make("BindableEvent", { Name = "Press", Parent = back }).Event:Connect(closeViewer)
	Gamepad.Panel(viewer, { default = viewerAction, closeButton = back, close = closeViewer })

	bigPort.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if not dragging then
				dragging, lastDrag = input, input.Position
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not viewer.Visible then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			zoom = math.clamp(zoom * (input.Position.Z > 0 and 0.88 or 1.14), 0.45, 1.4)
		elseif dragging and (input == dragging or (dragging.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			local delta = input.Position - lastDrag
			lastDrag = input.Position
			-- a full screen width of drag = about one and a half turns
			spin -= delta.X / math.max(200, viewer.AbsoluteSize.X) * math.pi * 3
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == dragging or (dragging and input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
		end
	end)
	UserInputService.TouchPinch:Connect(function(_, scale, _, state)
		if viewer.Visible and state == Enum.UserInputState.Change and scale > 0 then
			zoom = math.clamp(zoom / scale ^ 0.08, 0.45, 1.4)
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		if not viewer.Visible then
			return
		end
		-- right stick turns and zooms on a controller
		local stick = Vector3.zero
		for _, state in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if state.KeyCode == Enum.KeyCode.Thumbstick2 then
				stick = state.Position
			end
		end
		if stick.Magnitude > 0.2 then
			spin -= stick.X * dt * 2.6
			zoom = math.clamp(zoom * (1 - stick.Y * dt * 0.9), 0.45, 1.4)
		end
		-- (eased with 1 - exp(-k dt), never a linear step: 6A motion rule)
		local follow = 1 - math.exp(-14 * dt)
		spinShown += (spin - spinShown) * follow
		zoomShown += (zoom - zoomShown) * follow
		openAmount += (1 - openAmount) * (1 - math.exp(-11 * dt)) -- about 300 ms to settle
		viewerScale.Scale = 0.94 + 0.06 * openAmount
		frameBig()
	end)
	bigPort:GetPropertyChangedSignal("AbsoluteSize"):Connect(frameBig)

	function updateAction()
		action.Text = selected and actionText(selected) or ""
		local equipped = action.Text == "Equipped" or action.Text == "Reward only" or action.Text == "Robux: soon"
			or action.Text == "With the full set"
		action.Interactable = selected ~= nil and not busy and not equipped and (ready or selected.Owned)
		action.BackgroundColor3 = action.Interactable and (selected.Owned and wearColor or buyColor) or inactiveColor
		local both = selected ~= nil and not selected.Owned and selected.GemsOrRobux ~= nil
		robux.Visible = both
		action.Size = both and UDim2.new(0.5, -18 - tap / 2, 0, tap) or UDim2.new(1, -28 - tap, 0, tap)
		if both then
			local made = (selected.PieceProductId or 0) ~= 0
			robux.Text = made and ("R$ " .. selected.GemsOrRobux) or "Robux: soon"
			robux.Interactable = made and not busy and ready
			robux.BackgroundColor3 = robux.Interactable and Color3.fromRGB(40, 150, 80) or inactiveColor
		end
		-- the full view has the same buttons (wearing the look comes from the server's own copy, so a try-on
		-- can't be used to keep it)
		viewerAction.Text = action.Text
		viewerAction.Interactable = action.Interactable
		viewerAction.BackgroundColor3 = action.BackgroundColor3
		viewerRobux.Visible = both
		viewerRobux.Text = robux.Text
		viewerRobux.Interactable = robux.Interactable
		viewerRobux.BackgroundColor3 = robux.BackgroundColor3
	end

	local function buyWithRobux()
		local entry = selected
		if entry and robux.Interactable and (entry.PieceProductId or 0) ~= 0 then
			-- Roblox's own buy window; the piece arrives through the receipt (the Owned attribute changes)
			MarketplaceService:PromptProductPurchase(player, entry.PieceProductId)
		end
	end
	robux.Activated:Connect(buyWithRobux)
	viewerRobux.Activated:Connect(buyWithRobux)

	local function selectEntry(entry)
		selected = entry
		request += 1
		ready = false
		if model then
			model:Destroy()
			model = nil
		end
		turn.Visible = false
		bigView.Visible = entry ~= nil
		bigView.Text = entry and entry.Wearable and "Try on" or "Full view"
		name.Text = entry and entry.Name or ""
		detail.Text = entry and entry.Detail or ""
		status.Text = entry and "Loading preview…" or "No skins here yet"
		updateAction()
		if not entry then
			return
		end
		for id, row in rows do
			row.BackgroundColor3 = id == entry.Id and selectedColor or Ui.PANEL
		end
		local group = kind == "Skins" and category or kind
		selectedByGroup[group] = entry.Id
		local token, previewKind = request, kind
		task.delay(0.18, function()
			for attempt = 1, 3 do
				if token ~= request or not shop.Visible then
					return
				end
				local ok, key, message, original = pcall(Remotes.GetLookPreview.InvokeServer, Remotes.GetLookPreview, previewKind, entry.Id)
				if token ~= request or not shop.Visible then
					return
				end
				if ok and key then
					local transport = player.PlayerGui:WaitForChild("ShopPreviewModels", 4)
					local source = transport and transport:WaitForChild(key, 4)
					if token ~= request or not shop.Visible then
						return
					end
					if source then
						model = source:Clone()
						model.Parent = viewport
						angle = model:GetAttribute("RearView") and math.pi - 0.28 or 0.34
						frameModel()
						status.Text = ""
						turn.Visible = true
						ready = true
						updateAction()
						return
					end
				elseif original then
					status.Text = message
					ready = true
					updateAction()
					return
				end
				if attempt < 3 then
					task.wait(0.7)
				end
			end
			if token == request then
				status.Text = "Select the skin again to reload"
			end
		end)
	end

	local function doAction()
		local entry, actionKind = selected, kind
		if not entry or busy or not action.Interactable then
			return
		end
		busy = true
		updateAction()
		local ok, reason
		if actionKind == "Skins" then
			if not entry.Owned and entry.Robux and not entry.UseTokens then
				-- Robux: Roblox's own buy window; the skin arrives through the receipt (OwnedSkins changes)
				MarketplaceService:PromptProductPurchase(player, entry.ProductId)
				busy = false
				updateAction()
				return
			elseif not entry.Owned then
				ok, reason = Remotes.BuySkin:InvokeServer(entry.Id, entry.UseTokens == true)
			else
				ok, reason = Remotes.EquipSkin:InvokeServer(entry.Wearing and "None:" .. entry.Target or entry.Id)
			end
		elseif entry.Owned then
			ok, reason = Remotes.EquipItem:InvokeServer(actionKind, entry.Id)
		else
			ok, reason = Remotes.BuyItem:InvokeServer(actionKind, entry.Id)
		end
		if not ok then
			notify(reason or "Can't do that", Ui.BAD)
		elseif not entry.Owned then
			notify("You got " .. entry.Name .. "!", Ui.GEM)
			Ui.playSound("Coin")
		end
		task.wait(0.15)
		busy = false
		if panel.Visible and shop.Visible and kind == actionKind then
			rebuild(true)
		else
			updateAction()
		end
	end
	action.Activated:Connect(doAction)
	viewerAction.Activated:Connect(doAction)

	function rebuild(keepPreview)
		for _, row in rows do
			row:Destroy()
		end
		table.clear(rows)
		entries = catalog(kind, category)
		local pick
		local group = kind == "Skins" and category or kind
		for i, entry in entries do
			-- (touch: 64 x 0.58 = 37 px on the smallest phone, a panel button's least)
			local row = make("TextButton", { Name = entry.Id, Size = UDim2.new(1, -10, 0, Ui.isTouch and 64 or 54), LayoutOrder = i,
				Text = "", BackgroundColor3 = Ui.PANEL, ZIndex = 22, Parent = list }, { Ui.corner(8) })
			make("Frame", { Size = UDim2.new(0, 7, 1, -20), Position = UDim2.fromOffset(9, 10), BackgroundColor3 = entry.Color,
				ZIndex = 23, Parent = row }, { Ui.corner(3) })
			label({ Size = UDim2.new(1, -135, 0, 30), Position = UDim2.new(0, 26, 0.5, -15), Text = entry.Name,
				TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23, Parent = row })
			label({ Size = UDim2.fromOffset(96, 24), Position = UDim2.new(1, -8, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5), Text = entry.Wearing and "Equipped" or
					(entry.Owned and "Owned" or (entry.Reward and "Reward" or entry.SoonPiece and "In the set" or entry.Robux and ("R$ " .. entry.Robux) or entry.Price == 0 and "Free" or entry.Price .. " gems")),
				TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Ui.TEXT_DIM, ZIndex = 23, Parent = row })
			row.Activated:Connect(function()
				selectEntry(entry)
			end)
			rows[entry.Id] = row
			if entry.Id == selectedByGroup[group] then
				pick = entry
			end
		end
		pick = pick or (kind ~= "Skins" and entries[2]) or entries[1]
		if keepPreview and pick and selected and pick.Id == selected.Id then
			selected = pick
			rows[pick.Id].BackgroundColor3 = selectedColor
			updateAction()
		else
			selectEntry(pick)
		end
	end

	local categories = { { "Outfit", "Outfits" }, { "Defenders", "Defenders" }, { "Cape", "Capes" }, { "Aura", "Glows" } }
	for i, info in categories do
		local filter = button({ Size = UDim2.new(1 / #categories, -7, 1, 0), Text = info[2], LayoutOrder = i, ZIndex = 22, Parent = filters })
		-- (little padding: beside the preview the four are narrow, and "Defenders" came out at 10 px on a phone)
		Ui.make("UITextSizeConstraint", { MaxTextSize = 20, Parent = filter })
		Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2), Parent = filter })
		filterButtons[info[1]] = filter
		filter.Activated:Connect(function()
			category = info[1]
			list.CanvasPosition = Vector2.zero
			for id, item in filterButtons do
				item.BackgroundColor3 = id == category and selectedColor or Ui.PANEL
			end
			rebuild()
		end)
	end
	filterButtons.Outfit.BackgroundColor3 = selectedColor

	-- a skin or set piece bought with Robux arrives later, through the receipt: refresh the open list then
	player:GetAttributeChangedSignal("OwnedSkins"):Connect(function()
		if panel.Visible and shop.Visible and kind == "Skins" and not busy then
			rebuild(true)
		end
	end)
	player:GetAttributeChangedSignal("Owned"):Connect(function()
		if panel.Visible and shop.Visible and kind ~= "Skins" and not busy then
			rebuild(true)
		end
	end)

	return {
		-- `pick` = an item id to select (the codex opens the wardrobe on a look)
		Show = function(nextKind, pick)
			kind = nextKind
			if pick then
				selectedByGroup[kind] = pick
			end
			panel.Visible = true
			filters.Visible = kind == "Skins"
			-- (phones, the Shop's skins: the preview also takes the height of the category row, which stands over the
			-- list only: 308 high instead of 236, so the outfit is about twice as tall as it was)
			local beside = Ui.isTouch and kind == "Skins"
			panel.Position = UDim2.fromOffset(16, beside and top or contentTop)
			panel.Size = UDim2.new(0.42, -8, 1, -(beside and top or contentTop) - 12)
			filters.Position = beside and UDim2.new(0.42, 16, 0, top) or UDim2.fromOffset(16, top)
			filters.Size = beside and UDim2.new(0.58, -32, 0, tap) or UDim2.new(1, -32, 0, tap)
			list.Size = UDim2.new(0.58, -32, 1, -contentTop - 12)
			list.Position = UDim2.new(0.42, 16, 0, contentTop)
			list.CanvasPosition = Vector2.zero
			rebuild()
			local row = pick and rows[pick]
			if row then
				task.defer(function()
					if row.Parent then
						list.CanvasPosition = Vector2.new(0, math.max(0,
							row.AbsolutePosition.Y - list.AbsolutePosition.Y + list.CanvasPosition.Y - 8))
					end
				end)
			end
		end,
		Hide = function()
			request += 1
			closeViewer()
			panel.Visible = false
			filters.Visible = false
			if model then
				model:Destroy()
				model = nil
			end
			for _, row in rows do
				row:Destroy()
			end
			table.clear(rows)
		end,
	}
end

return ShopLooks
