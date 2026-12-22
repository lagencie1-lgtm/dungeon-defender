-- Small helpers for building the game screen, plus click sounds and
-- a bouncy hover effect on every button.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage.Shared.Config)
local Gamepad = require(script.Parent.Gamepad)

local Ui = {}
Ui.Gamepad = Gamepad

Ui.isTouch = (UserInputService.TouchEnabled and UserInputService.PreferredInput == Enum.PreferredInput.Touch)
	or (RunService:IsStudio() and ReplicatedStorage:FindFirstChild("MobileTest") ~= nil)

function Ui.fitRoot(gui, root, mobileWidth, mobileHeight)
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local function fit()
		local size = gui.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		-- a TV can cut off its edges (overscan): with a controller everything stays inside the middle 90% of the
		-- screen, 5% off each side (scripts/device_pass.py "TV safe", 2026-11-25)
		-- (the scale is worked out on the whole screen, so text stays as big as before: the layout area just gets
		-- 10% smaller, and the screens were made for a 930x480 phone, so they fit)
		local safe = Gamepad.active and 0.9 or 1
		local width, height = 1280, 720
		-- a TV is far away: with a controller the screens grow to fill the TV (1080p shows the full 1280x720
		-- layout at 1.5x, so the smallest HUD text is about 18 pixels or more). A bigger TV screen (4K reports
		-- up to 3840x2160) grows the same way, up to 3x, so text is as big as at 1080p, not half (2026-11-24).
		local biggest = Gamepad.active and math.clamp(size.Y / 720, 1.5, 3) or 1.3
		if Ui.isTouch then
			width, height = mobileWidth, mobileHeight
			biggest = 1.3
		end
		local factor = math.min(size.X / width, size.Y / height, biggest)
		scale.Scale = factor
		root.Position = UDim2.fromScale((1 - safe) / 2, (1 - safe) / 2)
		root.Size = UDim2.fromScale(safe / factor, safe / factor)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	Gamepad.OnChanged(fit)
	fit()
	return scale
end

Ui.GOLD = Color3.fromRGB(255, 210, 70)
Ui.MANA = Color3.fromRGB(170, 150, 255) -- the building money during a run
Ui.SCRAP = Color3.fromRGB(190, 170, 150)
Ui.GEM = Color3.fromRGB(90, 220, 255)
Ui.DARK = Color3.fromRGB(38, 27, 20) -- dark wood
Ui.PANEL = Color3.fromRGB(64, 45, 32) -- lighter wood
Ui.TEXT_DIM = Color3.fromRGB(225, 205, 175)
Ui.BAD = Color3.fromRGB(255, 120, 120)

function Ui.make(className, props, children)
	local obj = Instance.new(className)
	local parent = props.Parent
	for k, v in props do
		if k ~= "Parent" then
			obj[k] = v
		end
	end
	for _, child in children or {} do
		child.Parent = obj
	end
	obj.Parent = parent -- parent last, it's faster
	return obj
end

function Ui.corner(radius)
	return Ui.make("UICorner", { CornerRadius = UDim.new(0, radius or 8) })
end

function Ui.stroke(color, thickness)
	return Ui.make("UIStroke", {
		Color = color or Color3.fromRGB(200, 160, 80), -- brass
		Thickness = thickness or 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

-- (children: like Ui.make. Until 2026-12-22 a second argument was dropped without a word, so a size cap handed over
-- with a label never reached it)
function Ui.label(props, children)
	local defaults = {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
	}
	for k, v in props do
		defaults[k] = v
	end
	return Ui.make("TextLabel", defaults, children)
end

-- local sounds for clicks (loaded and checked at the start by SoundBank, see SoundCheck.client.luau)
local SoundBank = require(script.Parent.SoundBank)
local sound = SoundBank.Get

function Ui.playSound(name)
	local info = Config.Sounds[name]
	if not info then
		return
	end
	local s = sound(name)
	if info.Pitch then
		s.PlaybackSpeed = info.Pitch[1] + math.random() * (info.Pitch[2] - info.Pitch[1])
	end
	SoundService:PlayLocalSound(s)
end

-- puts a painted 9-slice image (the UI kit, art/ui) behind a frame or button: its border keeps its size,
-- the middle stretches. Waits for the image to load; until then the plain colours show.
-- `border` is the painted border width in image pixels, `width` how wide it shows on screen.
local KIT = {
	ui_panel = { border = 50, width = 20 },
	ui_button = { border = 66, width = 12 },
	ui_slot = { border = 66, width = 10 },
	ui_parchment = { border = 34, width = 12 },
	ui_ribbon = { border = 120, width = 30 },
}
function Ui.skin(obj, name, tint)
	-- Native text stays on the same render layer as its button on every device.
	if obj:IsA("TextButton") or obj:IsA("TextLabel") then
		return
	end
	local kit = KIT[name]
	if not kit or obj:FindFirstChild("Skin") then
		return
	end
	local images = ReplicatedStorage:WaitForChild("ArtImages", 10)
	local function apply()
		local image = images and images:GetAttribute(name)
		if not image or obj:FindFirstChild("Skin") then
			return image ~= nil
		end
		local skin = Ui.make("ImageLabel", {
			Name = "Skin",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Image = image,
			ImageColor3 = tint or Color3.new(1, 1, 1),
			ScaleType = Enum.ScaleType.Slice,
			SliceCenter = Rect.new(kit.border, kit.border, 512 - kit.border, 512 - kit.border),
			SliceScale = kit.width / kit.border,
			ZIndex = obj.ZIndex > 1 and obj.ZIndex or 0,
			Parent = obj,
		})
		local connection
		local function reveal()
			if not skin.IsLoaded then
				return
			end
			connection:Disconnect()
			obj.BackgroundTransparency = 1
			local stroke = obj:FindFirstChildOfClass("UIStroke")
			if stroke and stroke.ApplyStrokeMode ~= Enum.ApplyStrokeMode.Contextual then
				stroke.Enabled = false
			end
		end
		connection = skin:GetPropertyChangedSignal("IsLoaded"):Connect(reveal)
		reveal()
		return true
	end
	if not apply() and images then
		local connection
		connection = images:GetAttributeChangedSignal(name):Connect(function()
			if apply() then
				connection:Disconnect()
			end
		end)
	end
end

function Ui.button(props)
	local defaults = {
		BackgroundColor3 = Ui.PANEL,
		Font = Enum.Font.GothamBold,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		AutoButtonColor = true,
	}
	for k, v in props do
		defaults[k] = v
	end
	local b = Ui.make("TextButton", defaults, { Ui.corner(Ui.isTouch and 8 or 10), Ui.stroke(nil, Ui.isTouch and 1 or 2) })
	-- painted brass-and-wood button, tinted with the button's own colour
	b.TextStrokeTransparency = 0.35
	Ui.skin(b, "ui_button", defaults.BackgroundColor3:Lerp(Color3.new(1, 1, 1), 0.25))
	local scale = Ui.make("UIScale", { Parent = b })
	b.MouseEnter:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1.06 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1 }):Play()
	end)
	b.Activated:Connect(function()
		Ui.playSound("Click")
		scale.Scale = 0.92
		TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end)
	return b
end

-- Full-screen panels on touch (Looks, Pets): Roblox's thumbstick and jump button hide while one is open, because
-- the panel's rows reach into both bottom corners and a tap there must press the row, not walk or jump the hero
-- (device pass "Thumbs"). They come back when the last such panel closes.
-- On every device the Outpost's station prompts (the tap/click/X buttons over the Rewards chest, the Shop...) also
-- hide while a panel is open: Lemp 2026-12-15, the Rewards chest's prompt sat behind the open Shop and a tap on the
-- Shop opened the chest over it. Ui.anyPanelOpen() lets a screen that a station opens wait its turn.
local touchHolders = {}
function Ui.hideTouchControlsWhileOpen(panel)
	local GuiService = game:GetService("GuiService")
	local Prompts = game:GetService("ProximityPromptService")
	local function update()
		touchHolders[panel] = panel.Visible and panel.Parent ~= nil or nil
		local open = next(touchHolders) ~= nil
		if Ui.isTouch then
			GuiService.TouchControlsEnabled = not open
		end
		Prompts.Enabled = not open
	end
	panel:GetPropertyChangedSignal("Visible"):Connect(update)
	panel.AncestryChanged:Connect(update)
	update()
end

-- A run starting closes the Outpost's screens. The Rewards calendar opens by itself once a visit, and a run that
-- started under it (the start circle, or a friend starting it) kept it over the battlefield on all five maps
-- (full check 2026-12-21, map tour).
task.spawn(function()
	local state = game:GetService("ReplicatedStorage"):WaitForChild("GameState")
	local was = state:GetAttribute("State")
	state:GetAttributeChangedSignal("State"):Connect(function()
		local now = state:GetAttribute("State")
		if was == "Lobby" and (now == "Break" or now == "Wave") then
			local open = {}
			for panel in touchHolders do
				table.insert(open, panel)
			end
			for _, panel in open do
				panel.Visible = false
			end
		end
		was = now
	end)
end)

-- true while any big screen (or the phone's open menu) is showing
function Ui.anyPanelOpen()
	return next(touchHolders) ~= nil
end

-- Phones: a tall panel (made for a 600+ high layout) was shrunk to fit the phone's height, so its buttons came out
-- 12-19 px (device pass 2026-12-12). On touch its screen is scaled by the phone's width instead (fitRoot with a short
-- mobile height) and everything under the header (the top `header` units: title, close) scrolls. The panel keeps
-- its layout: its children move into a scrolling frame of the panel's full design height. Call after building it.
function Ui.scrollOnTouch(panel, header)
	if not Ui.isTouch then
		return nil
	end
	local design = panel.Size.Y.Offset
	local scroll = Ui.make("ScrollingFrame", { Name = "TouchScroll", Size = UDim2.new(1, 0, 1, -header),
		Position = UDim2.fromOffset(0, header), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
		ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(1, 0, 0, design - header),
		ZIndex = panel.ZIndex + 1, Selectable = false })
	-- (+1: the painted board, Ui.skin, is a sibling at the panel's own ZIndex and was drawn over the scroll,
	-- so the touch Heroes panel showed an empty board; device pass 2026-12-12)
	local content = Ui.make("Frame", { Name = "Content", Size = UDim2.new(1, 0, 0, design), Position = UDim2.fromOffset(0, -header),
		BackgroundTransparency = 1, ZIndex = panel.ZIndex + 1, Parent = scroll })
	for _, child in panel:GetChildren() do
		if child:IsA("GuiObject") and child.Position.Y.Scale == 0 and child.Position.Y.Offset >= header then
			child.Parent = content
		elseif child:IsA("GuiObject") and child.Position.Y.Scale > 0 then
			child.Parent = content -- (placed from the bottom: stays at the bottom of the full layout)
		end
	end
	scroll.Parent = panel
	-- a sign that there is more below: the Heroes stat list looked cut off, with nothing saying that it scrolls (full
	-- check 2026-12-21). A small chip at the bottom edge until the player has reached the end.
	local more = Ui.make("TextLabel", { Name = "MoreBelow", Size = UDim2.fromOffset(132, 24), Position = UDim2.new(0.5, 0, 1, 7), -- (astride the bottom rim, so it hides little)
		AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = Ui.DARK, BackgroundTransparency = 0.08, Text = "More below",
		Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = Ui.TEXT_DIM, ZIndex = panel.ZIndex + 8, Parent = panel },
		{ Ui.corner(8), Ui.stroke(Ui.GOLD, 1) })
	local function showMore()
		more.Visible = scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteWindowSize.Y - scroll.CanvasPosition.Y > 12
	end
	scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(showMore)
	scroll:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(showMore)
	scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(showMore)
	showMore()
	local root = panel.Parent
	local function fit()
		local scale = root:FindFirstChildOfClass("UIScale")
		local factor = scale and scale.Scale > 0 and scale.Scale or 1
		local room = root.AbsoluteSize.Y / factor - 16
		if room > 0 then
			panel.Size = UDim2.new(panel.Size.X.Scale, panel.Size.X.Offset, 0, math.min(design, room))
		end
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local scale = root:FindFirstChildOfClass("UIScale")
	if scale then
		scale:GetPropertyChangedSignal("Scale"):Connect(fit)
	end
	fit()
	return scroll
end

-- A row of tab buttons with words of different lengths: one text size for all (scaled text made "Armor" big and
-- "Weapons" small, and a long word touched its edges on a phone). 20 = the size of the longest tab word that fits.
function Ui.evenText(b, size)
	Ui.make("UITextSizeConstraint", { MaxTextSize = size or 20, Parent = b })
	Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = b })
	return b
end

-- The picture of a reward (season pass, daily reward): a gem pile, a gold stack, a medal, or a preview of a skin
-- (its defender's picture or a cape, in the skin's own colours). `reward` = { Kind, Amount, Id }, `skin` = the
-- skin's entry from Store.Skins for Kind "Skin". Fills `parent`. Returns the frame it made.
local TOWER_PICTURE = { Ranger = "tower_ranger", FlameCannon = "tower_flame", FrostCrystal = "tower_frost",
	StormObelisk = "tower_storm", Ballista = "tower_ballista" }
function Ui.rewardPicture(parent, reward, skin, zIndex)
	local Art = require(game:GetService("ReplicatedStorage").Shared.Art)
	local holder = Ui.make("Frame", { Name = "RewardPicture", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		ZIndex = zIndex or 1, Parent = parent })
	local name, tint = nil, Color3.new(1, 1, 1)
	if reward.Kind == "Gems" then
		name = (reward.Amount or 0) >= 40 and "reward_gems_big" or "reward_gems_small"
	elseif reward.Kind == "Gold" then
		name = (reward.Amount or 0) >= 400 and "reward_gold_big" or "reward_gold_small"
	elseif reward.Kind == "Title" then
		name = "reward_title"
	elseif reward.Kind == "Skin" and skin then
		if skin.Target == "Cape" then
			name, tint = "reward_cape", skin.Primary
		else
			name = TOWER_PICTURE[skin.Target]
			-- the defender on a plate in the skin's colours
			holder.BackgroundTransparency = 0
			holder.BackgroundColor3 = skin.Primary
			Ui.make("UICorner", { CornerRadius = UDim.new(0, 10), Parent = holder })
			Ui.make("UIStroke", { Color = skin.Accent or Color3.new(1, 1, 1), Thickness = 3, Parent = holder })
			tint = (skin.Accent or Color3.new(1, 1, 1)):Lerp(Color3.new(1, 1, 1), 0.55)
		end
	end
	local image = name and Art.Image(name)
	if image then
		Ui.make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, -6, 1, -6), Position = UDim2.fromOffset(3, 3),
			Image = image, ImageColor3 = tint, ScaleType = Enum.ScaleType.Fit, ZIndex = (zIndex or 1) + 1, Parent = holder })
	end
	return holder, image ~= nil
end

-- make something pop (bigger for a moment)
function Ui.pop(guiObject, amount)
	local scale = guiObject:FindFirstChildOfClass("UIScale") or Ui.make("UIScale", { Parent = guiObject })
	scale.Scale = amount or 1.25
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

return Ui
