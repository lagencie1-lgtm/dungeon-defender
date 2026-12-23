-- Only in the device pass builds (scripts/device_pass.py makes one per device; Studio's Device Emulator shows the
-- device). At each step the server asks for (Outpost, Menu, every Dock- screen and Tab-, the trade screens, Run,
-- Defender, Barricade, Boss, Victory; Devices.server.luau has the list) this script measures the
-- screen, prints the results, draws thin outlines of Roblox's own touch controls and the TV-safe frame, and holds
-- still while the runner takes a screenshot.
--
-- Rules (numbers checked here; the runner turns them into the labelled sheet):
--   Cut      nothing of ours sticks out of its screen area (the safe area: no notch, no Roblox top bar)   2 px slack
--   TV safe  with a controller, every button and text sits inside the middle 90% of the TV (5% margin per side)
--   Thumbs   on touch, no button of ours lies on the jump button or the thumbstick's resting place
--   Tap      on touch, buttons always on screen are at least 44 px tall and wide, buttons in a panel at least 36
--   Text     text at least 11 px tall on phones and tablets, 12 on PC, 18 per 1080 lines of TV
--   Fits     no text cut off (TextFits)
--   Overlap  no two buttons on top of each other (more than 20% of the smaller one) while no panel is open
--   Road     in a run, at most 8% of the road ahead (middle 40% wide, 18-45% down) under our UI, chips and text too
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local probe = ReplicatedStorage:WaitForChild("DeviceTest")
local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local Gamepad = require(Client:WaitForChild("Gamepad"))
local Ui = require(Client:WaitForChild("Ui"))

local HOLD = probe:GetAttribute("Hold") or 4 -- seconds kept still for the screenshot
local DEVICE = probe:GetAttribute("Device") or "unknown"
local INPUT = probe:GetAttribute("Input") or "mouse" -- touch / pad / mouse

local NOT_OURS = { TouchGui = true, ProximityPrompts = true, BubbleChat = true, Chat = true, Freecam = true,
	DeviceTestMarks = true, DevPanel = true } -- (DevPanel: the owner's test buttons, never shown to players)

local function shown(obj)
	local node = obj
	while node and not node:IsA("LayerCollector") do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil and node.Enabled
end

-- where (0,0) of a screen's own positions is on the real screen: screens that keep clear of Roblox's top bar
-- start below it
local function origin(screen)
	if screen:IsA("ScreenGui") and (screen.ScreenInsets == Enum.ScreenInsets.None or screen.IgnoreGuiInset) then
		return Vector2.zero
	end
	return (GuiService:GetGuiInset())
end
local function rectOf(obj)
	local screen = obj:FindFirstAncestorWhichIsA("LayerCollector")
	local at = obj.AbsolutePosition + origin(screen)
	return at, at + obj.AbsoluteSize
end
local function overlap(a0, a1, b0, b1)
	local w = math.min(a1.X, b1.X) - math.max(a0.X, b0.X)
	local h = math.min(a1.Y, b1.Y) - math.max(a0.Y, b0.Y)
	return (w > 0 and h > 0) and w * h or 0
end
local function inScroll(obj)
	return obj:FindFirstAncestorWhichIsA("ScrollingFrame") ~= nil
end
local function nameOf(obj)
	return (obj:GetFullName():gsub("^Players%.[^%.]+%.PlayerGui%.", ""):gsub("%.Root%.", "."))
end
local function inPanel(obj)
	local node = obj
	while node and node:IsA("GuiObject") do
		if node.SelectionGroup and Gamepad.IsPanel(node) and node.Visible then
			return true
		end
		node = node.Parent
	end
	-- (any open screen: a result card on top (10 summons, an egg hatch) leaves the screen under it a panel, 2026-12-16)
	return false
end

-- Roblox's own touch controls (only on touch devices): the jump button and where the thumb rests
local function touchZones(viewport)
	local zones = {}
	if not GuiService.TouchControlsEnabled then
		return zones -- (a full-screen panel hid Roblox's thumbstick and jump button: nothing to tap by mistake)
	end
	local touch = gui:FindFirstChild("TouchGui")
	local frame = touch and touch:FindFirstChild("TouchControlFrame")
	local jump = frame and frame:FindFirstChild("JumpButton")
	if jump and jump.Visible then
		local a, b = rectOf(jump)
		zones.Jump = { a, b }
	else
		-- the same sizes as Roblox's TouchJump: 70 px on small screens (short side 500 or less), else 120
		local small = math.min(viewport.X, viewport.Y) <= 500
		local size = small and 70 or 120
		local x = viewport.X - (size * 1.5 - 10)
		local y = viewport.Y + (small and (-size - 20) or (-size * 1.75))
		zones.Jump = { Vector2.new(x, y), Vector2.new(x + size, y + size) }
	end
	-- the thumb's resting place: bottom-left, up to 25% of the width (220 px) and 45% of the height (200 px)
	local w, h = math.min(viewport.X * 0.25, 220), math.min(viewport.Y * 0.45, 200)
	zones.Thumbstick = { Vector2.new(0, viewport.Y - h), Vector2.new(w, viewport.Y) }
	return zones
end

-- thin outlines in the screenshot: Roblox's touch controls (blue), the TV-safe frame (green)
local marks = Instance.new("ScreenGui")
marks.Name = "DeviceTestMarks"
marks.ScreenInsets = Enum.ScreenInsets.None
marks.DisplayOrder = 1000
marks.ResetOnSpawn = false
marks.Parent = gui
local function outline(name, a, b, color)
	local f = marks:FindFirstChild(name) or Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.Position = UDim2.fromOffset(a.X, a.Y)
	f.Size = UDim2.fromOffset(b.X - a.X, b.Y - a.Y)
	f.Active = false
	local stroke = f:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 2
	stroke.Transparency = 0.2
	stroke.Parent = f
	f.Parent = marks
end

local function measure(step)
	-- (device_pass.py --maps45: "Map4_Run" is the Run step on Map 4)
	local kind = string.match(step, "^%w+_(.+)$") or step -- ("Branch_Defender" is a Defender step too)
	local viewport = workspace.CurrentCamera.ViewportSize
	local inset = GuiService:GetGuiInset()
	local problems = {} -- check -> list
	local counts = { buttons = 0, texts = 0 }
	local function add(check, text)
		problems[check] = problems[check] or {}
		if #problems[check] < (check == "Text" and 60 or 12) then
			table.insert(problems[check], text)
		end
		problems[check].n = (problems[check].n or 0) + 1
	end
	-- A corner of the map selector covered the Guild caption on the A06
	-- without reaching the general 20% button overlap threshold.
	if step == "Menu" and INPUT == "touch" then
		local dock = gui.SideMenu.Root.Dock
		for _, name in { "PickMap", "StartRun" } do
			local action = gui.RealmGuardiansHud.Root:FindFirstChild(name, true)
			if action and shown(action) then
				local gapX = action.AbsolutePosition.X - dock.AbsolutePosition.X - dock.AbsoluteSize.X
				local gapY = action.AbsolutePosition.Y - dock.AbsolutePosition.Y - dock.AbsoluteSize.Y
				if math.max(gapX, gapY) < 6 then
					add("Overlap", name .. " within 6 px of the open menu")
				end
			end
		end
	end
	local zones = INPUT == "touch" and touchZones(viewport) or {}
	for name, z in zones do
		outline(name, z[1], z[2], Color3.fromRGB(90, 170, 255))
	end
	local tvSafe
	if INPUT == "pad" then
		tvSafe = { viewport * 0.05, viewport * 0.95 }
		outline("TvSafe", tvSafe[1], tvSafe[2], Color3.fromRGB(110, 230, 120))
	end
	local textLeast = INPUT == "pad" and 18 * viewport.Y / 1080 or (INPUT == "touch" and 11 or 12)
	local buttons = {}
	for _, screen in gui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled and not NOT_OURS[screen.Name] then
			local area = screen.AbsoluteSize
			for _, obj in screen:GetDescendants() do
				if obj:IsA("GuiObject") and obj.AbsoluteSize.X > 3 and obj.AbsoluteSize.Y > 3 and shown(obj) then
					local isButton = obj:IsA("GuiButton") and obj.Interactable
					local hasText = (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Text ~= ""
						and obj.TextTransparency < 0.5
					local isPicture = (obj:IsA("ImageLabel") or obj:IsA("ImageButton")) and obj.Image ~= ""
						and obj.ImageTransparency < 0.5
					if isButton or hasText or isPicture then
						-- (positions inside its own screen: a screen that reaches up into Roblox's top bar band,
						-- DeviceSafeInsets, starts above the usual (0,0))
						local own0 = obj.AbsolutePosition - screen.AbsolutePosition
						local own1 = own0 + obj.AbsoluteSize
						local a, b = rectOf(obj)
						if not inScroll(obj) then
							if own0.X < -2 or own0.Y < -2 or own1.X > area.X + 2 or own1.Y > area.Y + 2 then
								add("Cut", nameOf(obj))
							end
							if tvSafe and (isButton or hasText)
								and (a.X < tvSafe[1].X - 2 or a.Y < tvSafe[1].Y - 2 or b.X > tvSafe[2].X + 2 or b.Y > tvSafe[2].Y + 2) then
								add("TV safe", nameOf(obj))
							end
						end
						if isButton then
							counts.buttons += 1
							table.insert(buttons, { obj = obj, a = a, b = b })
							for zone, z in zones do
								if overlap(a, b, z[1], z[2]) > 4 then
									add("Thumbs", nameOf(obj) .. " on the " .. zone)
								end
							end
							if INPUT == "touch" then
								local least = inPanel(obj) and 36 or 44
								local size = obj.AbsoluteSize
								if math.min(size.X, size.Y) < least - 0.5 then
									add("Tap", string.format("%s %dx%d (needs %d)", nameOf(obj), size.X, size.Y, least))
								end
							end
						end
						if hasText then
							counts.texts += 1
							if not obj.TextFits then
								add("Fits", nameOf(obj) .. " '" .. obj.Text:sub(1, 18) .. "'")
							end
							-- one line of text: its letters' height (wrapped text: the size it was given)
							local height = obj.TextBounds.Y
							if obj.TextWrapped and not obj.TextScaled then
								local scale = 1
								local node = obj
								while node do
									local s = node:FindFirstChildOfClass("UIScale")
									if s then
										scale *= s.Scale
									end
									node = node.Parent
								end
								height = obj.TextSize * scale
							elseif obj.TextWrapped or obj.TextScaled then
								-- scaled text on one or more lines: the size its letters came out at, from the drawn
								-- block against the same words measured at size 100 (it was skipped as "can't tell",
								-- and scaled text is most of the HUD: the full check 2026-12-21 found 5-8 px text here)
								height = math.huge
								local ok, at100 = pcall(function()
									return game:GetService("TextService"):GetTextSize(obj.ContentText, 100, obj.Font,
										Vector2.new(100000, 100000))
								end)
								local bounds = obj.TextBounds
								if ok and at100.X > 0 and at100.Y > 0 and bounds.X > 0 then
									for lines = 1, 8 do
										local size = bounds.Y * 100 / (lines * at100.Y)
										if at100.X * size / 100 <= lines * bounds.X * 1.08 + 2 then
											height = size
											break
										end
									end
								end
							end
							if height < textLeast - 0.5 then
								add("Text", string.format("%s '%s' %.0f px", nameOf(obj), obj.Text:sub(1, 14), height))
							end
						end
					end
				end
			end
		end
	end
	if Gamepad.TopPanel() == nil then
		for i = 1, #buttons do
			for j = i + 1, #buttons do
				local p, q = buttons[i], buttons[j]
				if not p.obj:IsAncestorOf(q.obj) and not q.obj:IsAncestorOf(p.obj) then
					local area = math.min(p.obj.AbsoluteSize.X * p.obj.AbsoluteSize.Y, q.obj.AbsoluteSize.X * q.obj.AbsoluteSize.Y)
					if overlap(p.a, p.b, q.a, q.b) > 0.2 * area then
						add("Overlap", nameOf(p.obj) .. " / " .. nameOf(q.obj))
					end
				end
			end
		end
	end
	-- Road: in a run, the road ahead (the middle 40% of the width, 18-45% down the screen: 30+ studs down the lane
	-- on the run camera) stays at least 92% clear of our UI, counting see-through chips and text too
	local roadMark = marks:FindFirstChild("RoadAhead")
	if roadMark then
		roadMark:Destroy() -- (the last run step's box crossed the win screen's chest in its picture)
	end
	if kind == "Run" or kind == "Defender" or kind == "Barricade" or kind == "Boss" then
		local r0, r1 = viewport * Vector2.new(0.3, 0.18), viewport * Vector2.new(0.7, 0.45)
		outline("RoadAhead", r0, r1, Color3.fromRGB(255, 190, 70))
		local cols, rows, cells, covered = 40, 27, {}, 0
		local cw, ch = (r1.X - r0.X) / cols, (r1.Y - r0.Y) / rows
		for _, screen in gui:GetChildren() do
			if screen:IsA("ScreenGui") and screen.Enabled and not NOT_OURS[screen.Name] then
				for _, obj in screen:GetDescendants() do
					if obj:IsA("GuiObject") and shown(obj) and obj.AbsoluteSize.X > 2 and obj.AbsoluteSize.Y > 2
						and not ((kind == "Defender" or kind == "Barricade") and Gamepad.TopPanel() and obj:IsDescendantOf(Gamepad.TopPanel())) then
						local seen = obj.BackgroundTransparency < 0.95
							or ((obj:IsA("ImageLabel") or obj:IsA("ImageButton")) and obj.Image ~= "" and obj.ImageTransparency < 0.95)
							or ((obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Text ~= "" and obj.TextTransparency < 0.95)
						if seen then
							local a, b = rectOf(obj)
							for c = math.max(0, math.floor((a.X - r0.X) / cw)), math.min(cols - 1, math.floor((b.X - r0.X) / cw)) do
								for r = math.max(0, math.floor((a.Y - r0.Y) / ch)), math.min(rows - 1, math.floor((b.Y - r0.Y) / ch)) do
									if not cells[r * cols + c] then
										cells[r * cols + c] = nameOf(obj)
										covered += 1
									end
								end
							end
						end
					end
				end
			end
		end
		local share = covered / (cols * rows)
		if share > 0.08 then
			local names = {}
			for _, name in cells do
				names[name] = true
			end
			local list = {}
			for name in names do
				table.insert(list, name)
			end
			add("Road", string.format("%.0f%% of the road ahead covered by %s", share * 100, table.concat(list, ", ")))
		end
	end
	local scale = gui:FindFirstChild("RealmGuardiansHud") and gui.RealmGuardiansHud.Root:FindFirstChildOfClass("UIScale")
	print(string.format("[DEVICES] SIZE %s %s viewport %dx%d inset %d,%d touch %s pad %s hud scale %.2f, %d buttons, %d texts",
		DEVICE, step, viewport.X, viewport.Y, inset.X, inset.Y, tostring(Ui.isTouch), tostring(Gamepad.active),
		scale and scale.Scale or 0, counts.buttons, counts.texts))
	local total = 0
	for _, check in { "Cut", "TV safe", "Thumbs", "Tap", "Text", "Fits", "Overlap", "Road" } do
		local list = problems[check]
		local n = list and list.n or 0
		total += n
		print(string.format("[DEVICES] CHECK %s %s %s %d%s", DEVICE, step, check, n,
			n > 0 and (": " .. table.concat(list, "; ")) or ""))
		-- (the log cuts a long line: small texts and small buttons also come one a line, so the whole list is kept)
		if n > 0 and (check == "Text" or check == "Tap" or check == "Fits") then
			for _, item in ipairs(list) do
				print(string.format("[DEVICES] ITEM %s %s %s %s", DEVICE, step, check, item))
			end
		end
	end
	return total
end

local function closeAll()
	-- (the phone's side menu stays open until its Menu button is tapped again)
	local side = gui:FindFirstChild("SideMenu")
	if side and side.Root:FindFirstChild("OpenMenu") then
		side.Root.Dock.Visible = false
	end
	for _ = 1, 6 do
		if not Gamepad.TopPanel() then
			break
		end
		Gamepad.Back()
		task.wait(0.2)
	end
	GuiService.SelectedObject = nil
end

local function run()
	local step = probe:GetAttribute("Step")
	if not step then
		return
	end
	if string.sub(step, 1, 6) == "Clear-" then
		closeAll()
		task.wait(0.4)
		probe:FireServer(step, 0)
		return
	end
	local kind = string.match(step, "^%w+_(.+)$") or step -- ("Branch_Defender" is a Defender step too)
	local ok, result = pcall(function()
		if step == "Outpost" or kind == "Run" then
			closeAll()
		elseif step == "Menu" then
			-- the side menu open, the way each input opens it: Menu on a phone, d-pad up on a controller
			-- (full check 2026-12-21: the four seeded items each open a chest reveal that Back does not close; they sat
			-- over every screen after this and hid the Shop's tabs. Close them like a player's "Nice!" tap.)
			for _ = 1, 8 do
				local lootHud = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("LootHud")
				local shut = false
				for _, d in (lootHud and lootHud:GetDescendants() or {}) do
					if d:IsA("TextButton") and d.Text == "Nice!" and d.Parent.Visible then
						d.Parent.Visible = false
						shut = true
					end
				end
				task.wait(1.5)
				if not shut then
					break
				end
			end
			closeAll()
			local dock = gui:WaitForChild("SideMenu").Root.Dock
			if INPUT == "pad" then
				assert(Gamepad.Press(Enum.KeyCode.DPadUp), "d-pad up did nothing")
			else
				dock.Visible = true
			end
		elseif string.sub(step, 1, 5) == "Dock-" then
			-- a side-menu screen, opened through its own dock button
			closeAll()
			task.wait(0.3)
			local b = gui:WaitForChild("SideMenu").Root.Dock:FindFirstChild(string.sub(step, 6))
			assert(b and b.Visible, "no " .. string.sub(step, 6) .. " button in the side menu")
			b.Press:Fire()
		elseif string.sub(step, 1, 4) == "Tab-" then
			-- a tab inside the open screen (Shop-Skins, Looks-Codex...)
			local name = string.match(step, "^Tab%-[^%-]+%-(.+)$")
			local top = Gamepad.TopPanel()
			assert(top, "no screen open for " .. step)
			local tab
			for _, d in top:GetDescendants() do
				if d:IsA("GuiButton") and d.Name == name and d:FindFirstChild("Press") then
					tab = d
					break
				end
			end
			assert(tab, "no tab " .. name .. " in " .. top.Name)
			tab.Press:Fire()
			if Gamepad.active then
				-- (a real controller presses the tab it has highlighted, so the highlight is on it: without this the
				-- pictures showed it left on the first tab while another was open, full check 2026-12-21)
				GuiService.SelectedObject = tab
			end
		elseif step == "Hatch" then
			-- the egg hatch reveal on the open Pets screen: its first egg's Hatch button (gold)
			local top = Gamepad.TopPanel()
			assert(top, "no Pets screen open for the hatch")
			local hatch = top:FindFirstChild("Hatch", true)
			assert(hatch and hatch:FindFirstChild("Press"), "no Hatch button on " .. top.Name)
			hatch.Press:Fire()
			task.wait(2) -- (the egg wobbles about a second, then the pet pops out)
		elseif kind == "Defender" or step == "Barricade" then
			closeAll()
			-- the nearest defender's info panel, the way a controller opens it (works with any input)
			assert(Gamepad.Press(Enum.KeyCode.ButtonY), "Y did nothing")
		end
		-- (UNIT_LOOKS shots: the server's fixed camera on the row of units, test/devices/Devices.server.luau)
		local shotCam = probe:GetAttribute("ShotCam")
		local camera = workspace.CurrentCamera
		if shotCam and (string.sub(step, 1, 9) == "UnitLooks" or step == "UnitBanners") then
			closeAll()
			-- (every frame, after the game's own cameras: the run camera turns to each new wave)
			pcall(RunService.UnbindFromRenderStep, RunService, "DeviceShotCam")
			RunService:BindToRenderStep("DeviceShotCam", Enum.RenderPriority.Last.Value, function()
				camera.CFrame = shotCam
			end)
		elseif string.match(step, "^%a+%d_Defender$") then
			-- (2026-12-19, the Astra picture check: with the hero's own camera each new defender stood cut off at
			-- the bottom edge. A fixed camera for these steps, as far away as the hero's camera (26 studs), on the
			-- defender's front where the view is free (models face -Z), the defender left of the
			-- info panel and whole in the picture)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local nearest, best = nil, math.huge
			for _, m in workspace:WaitForChild("Towers"):GetChildren() do
				local d = root and (m:GetPivot().Position - root.Position).Magnitude or math.huge
				if d < best then
					nearest, best = m, d
				end
			end
			pcall(RunService.UnbindFromRenderStep, RunService, "DeviceShotCam")
			if nearest then
				local at = nearest:GetPivot().Position
				-- (the first direction with a free view of defender and hero, starting at the front's three-quarter
				-- views: straight from -Z the camera stood inside the brick house next to the building ground)
				-- (the floor is the defender's own base, not the hero's feet: on 2026-12-20 the hero stood on a ledge 5 studs
				-- up in every second pass, which lifted the camera until a house roof filled the picture's left)
				local base = nearest:FindFirstChild("Base")
				local floor = base and base.Position.Y or root.Position.Y - 3
				local ground = Vector3.new(at.X, floor, at.Z)
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { workspace.Towers, player.Character }
				-- (only what a player sees blocks the view: zones and other invisible parts are skipped)
				local skipped = { workspace.Towers, player.Character }
				local function blocked(from, direction)
					for _ = 1, 12 do
						params.FilterDescendantsInstances = skipped
						local hit = workspace:Raycast(from, direction, params)
						if not hit then
							return false
						elseif hit.Instance.Transparency < 0.9 then
							return true
						end
						table.insert(skipped, hit.Instance)
					end
					return true
				end
				local eye = ground + Vector3.new(9, 14, -20)
				local free = false
				for _, degrees in { 25, -25, 60, -60, 0, 95, -95, 130, -130, 180 } do
					local flat = CFrame.Angles(0, math.rad(degrees), 0) * Vector3.new(0, 0, -22)
					local try = ground + flat + Vector3.new(0, 14, 0)
					local toDefender = ground + Vector3.new(0, 4, 0) - try
					local toHero = root.Position - try
					-- (both ways: a ray that starts inside a wall does not hit that wall)
					-- (and nothing close in front of the shifted camera: on 2026-12-19 a house roof filled the frame's
					-- left third, 12 studs toward the middle and the four corners of the picture)
					local look = CFrame.lookAt(try, Vector3.new(at.X, floor + 3, at.Z))
					local shifted = look + look.RightVector * 5
					local near = false
					for _, corner in { Vector3.new(0, 0, -1), Vector3.new(-0.9, -0.45, -1), Vector3.new(0.9, -0.45, -1),
						Vector3.new(-0.9, 0.45, -1), Vector3.new(0.9, 0.45, -1) } do
						near = near or blocked(shifted.Position, shifted:VectorToWorldSpace(corner.Unit) * 12)
					end
					if not near and not blocked(try, toDefender) and not blocked(try, toHero)
						and not blocked(try + toDefender, -toDefender) and not blocked(root.Position, -toHero) then
						eye = try
						free = degrees
						break
					end
				end
				-- (eye, defender and hero spots in the log: on 2026-12-20 two passes with the same direction still showed
				-- different pictures, one with a house roof at the left)
				local function spotText(v)
					return string.format("(%d, %d, %d)", v.X, v.Y, v.Z)
				end
				print("[DEVICES] shot camera", step, free and "free view at " .. free .. " degrees" or "NO FREE VIEW",
					"eye", spotText(eye), "defender", nearest.Name, spotText(at), "hero", spotText(root.Position))
				local aim = CFrame.lookAt(eye, Vector3.new(at.X, floor + 3, at.Z))
				local fixed = CFrame.lookAt(eye + aim.RightVector * 5, aim.Position + aim.LookVector * 26 + aim.RightVector * 5)
				RunService:BindToRenderStep("DeviceShotCam", Enum.RenderPriority.Last.Value, function()
					camera.CFrame = fixed
				end)
			end
		else
			pcall(RunService.UnbindFromRenderStep, RunService, "DeviceShotCam")
		end
		task.wait(1.5) -- springs and pictures settle
		local count = measure(step)
		print("[DEVICES] SHOT", DEVICE, step)
		-- (HoldSteps: steps held longer, "Summon,Run": Studio's log reached the runner up to 80 s late on
		-- 2026-12-10, and with a short hold the screenshot showed a later step)
		local long = string.find("," .. (probe:GetAttribute("HoldSteps") or "") .. ",", "," .. step .. ",", 1, true)
		task.wait(long and (probe:GetAttribute("HoldLong") or 100) or HOLD)
		return count
	end)
	if not ok then
		print("[DEVICES] CHECK", DEVICE, step, "Step 1: FAILED " .. tostring(result))
	end
	probe:FireServer(step, ok and result or -1)
end

print("[DEVICES] client ready", DEVICE, INPUT, "touch enabled", UserInputService.TouchEnabled,
	"preferred", tostring(UserInputService.PreferredInput))
probe:GetAttributeChangedSignal("Step"):Connect(run)
run()

-- the dark cover over a run's arrival (RunCamera): how long it stays, and where the hero stands when it opens
task.spawn(function()
	local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("ArriveCover", 60)
	local cover = gui and gui:FindFirstChildOfClass("Frame")
	local shut
	while cover do
		game:GetService("RunService").RenderStepped:Wait()
		if gui.Enabled and cover.BackgroundTransparency == 0 then
			shut = shut or os.clock()
		elseif shut then
			local character = game:GetService("Players").LocalPlayer.Character
			local hum = character and character:FindFirstChildOfClass("Humanoid")
			print(string.format("[DEVICES] COVER shut %.2f s, the hero stands on %s at height %.1f", os.clock() - shut,
				hum and hum.FloorMaterial.Name or "?", character and character:GetPivot().Position.Y or 0))
			shut = nil
		end
	end
end)
