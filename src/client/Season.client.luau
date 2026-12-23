-- The Season screen, three tabs:
--   Pass    the month's battle pass: your season level, and a free and a paid reward on every level to claim
--   Ranked  the month's season points, your bracket, what it gives at the end of the month, and the top players
--   Atlas   the Mastery Atlas: three stars on every map and difficulty, the next star to go for, and its rewards
-- (Rules and numbers: shared/Atlas.luau and Store.Season.)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Store = require(ReplicatedStorage.Shared.Store)
local Atlas = require(ReplicatedStorage.Shared.Atlas)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons)
local make, corner, stroke, label, button = Ui.make, Ui.corner, Ui.stroke, Ui.label, Ui.button

local player = Players.LocalPlayer
local S = Store.Season

-- a wrapped label whose text never grows past `size` (Ui.label takes no children)
local function capped(props, size)
	local l = label(props)
	make("UITextSizeConstraint", { MaxTextSize = size, Parent = l })
	return l
end
local BRASS = Color3.fromRGB(226, 196, 120)

local gui = make("ScreenGui", { Name = "SeasonHud", ResetOnSpawn = false, DisplayOrder = 3,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui })
Ui.fitRoot(gui, root, 924, 474)

local seasonButton, dot = require(script.Parent.Menu).Add("Season", "Season", 7)

local panel = make("Frame", { Size = UDim2.fromOffset(900, 450), Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.DARK, Visible = false, ZIndex = 30, Parent = root },
	{ corner(18), stroke(Color3.fromRGB(255, 120, 200), 3) })
local titleLabel = label({ Size = UDim2.fromOffset(330, 34), Position = UDim2.fromOffset(16, 10), Text = S.Name,
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = panel })
local closeButton = button({ Size = UDim2.fromOffset(Ui.isTouch and 64 or 44, Ui.isTouch and 64 or 44), Position = UDim2.new(1, -12, 0, 8), AnchorPoint = Vector2.new(1, 0),
	Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 31, Parent = panel })

-- the tabs, between the title and the close button
local TAB_H = Ui.isTouch and 62 or 40 -- (62 x 0.59 on the smallest phone = 36 px; at 48 the tabs measured 28-32 px, full check 2026-12-21)
local TABS = { { Id = "Pass", Name = "Pass" }, { Id = "Ranked", Name = "Ranked" }, { Id = "Atlas", Name = "Atlas" } }
local pages, tabButtons, tabDots = {}, {}, {}
for i, tab in TABS do
	local b = button({ Name = "Tab" .. tab.Id, Size = UDim2.fromOffset(124, TAB_H), Position = UDim2.fromOffset(356 + (i - 1) * 132, Ui.isTouch and 4 or 8),
		Text = tab.Name, ZIndex = 31, Parent = panel })
	Ui.evenText(b, 22)
	tabButtons[tab.Id] = b
	tabDots[tab.Id] = make("Frame", { Name = "Dot", Size = UDim2.fromOffset(14, 14), Position = UDim2.new(1, -8, 0, -5),
		BackgroundColor3 = Color3.fromRGB(255, 60, 60), Visible = false, ZIndex = 34, Parent = b },
		{ corner(7), make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1.5 }) })
	pages[tab.Id] = make("Frame", { Name = tab.Id .. "Page", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		Visible = i == 1, ZIndex = 31, Parent = panel })
end

local function rewardText(r)
	if r.Kind == "Gems" then
		return "x" .. r.Amount
	elseif r.Kind == "Gold" then
		return "x" .. r.Amount
	elseif r.Kind == "Skin" then
		return (Store.Skins[r.Id] and Store.Skins[r.Id].Name or r.Id) .. " skin"
	elseif r.Kind == "Title" then
		local t = Config.FindById(Config.Titles, r.Id)
		return "Title: " .. (t and t.Name or r.Id)
	end
	return "?"
end

-------------------------------------------------------------------------------
-- Pass tab (the battle pass)
-------------------------------------------------------------------------------
local passPage = pages.Pass
local levelLabel = label({ Size = UDim2.fromOffset(520, 22), Position = UDim2.fromOffset(16, Ui.isTouch and 68 or 52), Text = "",
	Font = Enum.Font.Gotham, TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = passPage })
local barBack = make("Frame", { Size = UDim2.fromOffset(400, Ui.isTouch and 6 or 10), Position = UDim2.fromOffset(16, Ui.isTouch and 91 or 80),
	BackgroundColor3 = Color3.fromRGB(50, 45, 60), ZIndex = 31, Parent = passPage }, { corner(4) })
local bar = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(255, 120, 200), ZIndex = 32, Parent = barBack },
	{ corner(4) })
local passLabel = label({ Size = UDim2.fromOffset(330, 22), Position = UDim2.new(1, -16, 0, Ui.isTouch and 74 or 56), AnchorPoint = Vector2.new(1, 0),
	Text = "", TextColor3 = Ui.GOLD, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 31, Parent = passPage })
label({ Size = UDim2.fromOffset(60, 20), Position = UDim2.fromOffset(16, Ui.isTouch and 187 or 178), Text = "FREE", Font = Enum.Font.GothamBlack,
	TextColor3 = Color3.fromRGB(120, 255, 160), ZIndex = 31, Parent = passPage })
label({ Size = UDim2.fromOffset(60, 20), Position = UDim2.fromOffset(16, Ui.isTouch and 341 or 318), Text = "PASS", Font = Enum.Font.GothamBlack,
	TextColor3 = Ui.GOLD, ZIndex = 31, Parent = passPage })

local strip = make("ScrollingFrame", { Size = UDim2.new(1, -100, 0, 340), Position = UDim2.fromOffset(84, 98),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 8, ScrollingDirection = Enum.ScrollingDirection.X,
	AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(), ZIndex = 31, Parent = passPage },
	{ make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }) })

local state = nil
-- touch: the Claim button takes the lower half of each reward card (32 high was 18 px on a small phone, device pass
-- 2026-12-12); the picture gets smaller to make room
local TAP = Ui.isTouch and 62 or 32
local PICTURE = Ui.isTouch and 36 or 60
-- (phones: a reward card is 16 taller, so its name gets two rows at 11 px under the picture: "Goblin Hunter skin" in
-- one 22-high scaled box came out at 6 px on the smallest phone, full check 2026-12-21)
local BOX_H = Ui.isTouch and 150 or 134
-- A level that pays a skin or a title gets a wider column: "Goblin Uprising Survivor" needs two rows of 15 letters
-- (in the 110 wide card the names were 8-10 px on phones and 10-11 px on a laptop and a 720p TV)
local WIDE = 180
local function named(reward)
	return reward.Kind == "Skin" or reward.Kind == "Title"
end

local function rewardBox(column, reward, level, track, y)
	local claimed = state and (track == "Paid" and state.PaidClaimed[tostring(level)] or track == "Free" and state.Free[tostring(level)])
	local reached = state and state.Level >= level
	local locked = track == "Paid" and not (state and state.Paid)
	local wide = named(reward)
	local pictureSize = (Ui.isTouch and wide) and 30 or PICTURE
	local box = make("Frame", { Size = UDim2.new(1, 0, 0, BOX_H), Position = UDim2.fromOffset(0, y), ZIndex = 32,
		BackgroundColor3 = reward.Kind == "Skin" and Color3.fromRGB(80, 50, 110) or Ui.PANEL, Parent = column },
		{ corner(10), stroke(track == "Paid" and Ui.GOLD or Color3.fromRGB(120, 255, 160), claimed and 1 or 2) })
	-- the reward itself as a picture (gem pile, gold, a preview of the skin), its amount or name under it
	local pictureSlot = make("Frame", { Size = UDim2.fromOffset(pictureSize, pictureSize), Position = UDim2.new(0.5, 0, 0, 4),
		AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, ZIndex = 33, Parent = box })
	local _, hasPicture = Ui.rewardPicture(pictureSlot, reward, reward.Kind == "Skin" and Store.Skins[reward.Id] or nil, 33)
	local words = rewardText(reward)
	if Ui.isTouch and hasPicture then
		-- (the picture says what kind of thing it is: the name alone fits two rows)
		words = string.gsub(string.gsub(words, " skin$", ""), "^Title: ", "")
	end
	local captionH = Ui.isTouch and (wide and 46 or 40) or (wide and 28 or 22)
	local caption = label({ Size = UDim2.new(1, -8, 0, captionH), Position = UDim2.fromOffset(4, pictureSize + (Ui.isTouch and 5 or 6)),
		Text = words, TextWrapped = true, TextColor3 = reward.Kind == "Gems" and Ui.GEM or reward.Kind == "Gold" and Ui.GOLD or Color3.new(1, 1, 1),
		ZIndex = 33, Parent = box })
	if Ui.isTouch then
		make("UITextSizeConstraint", { MaxTextSize = 22, Parent = caption })
	end
	if not hasPicture then
		caption.Size, caption.Position = UDim2.new(1, -8, 0, BOX_H - TAP - 16), UDim2.fromOffset(4, 6)
	end
	if claimed then
		box.BackgroundTransparency = 0.5 -- already yours: faded
	end
	local b = button({ Size = UDim2.new(1, -12, 0, TAP), Position = UDim2.new(0, 6, 1, -TAP - 6), ZIndex = 33, Parent = box,
		Text = claimed and "Got it" or (not reached and "Lv " .. level) or (locked and "Pass") or "Claim",
		BackgroundColor3 = (reached and not claimed and not locked) and Color3.fromRGB(60, 140, 60) or Color3.fromRGB(70, 70, 80) })
	Ui.evenText(b, 22) -- (scaled text filled the taller touch button with huge letters)
	b.Activated:Connect(function()
		local ok = Remotes.ClaimSeason:InvokeServer(level, track)
		if ok then
			Ui.playSound("Coin")
		end
	end)
end

local function refreshPass()
	if not state then
		return
	end
	local seasonId = state.Id or S.Id
	titleLabel.Text = state.Name or S.Name
	-- the end date as a plain date (6A: no ticking countdown)
	levelLabel.Text = "Level " .. state.Level .. " / " .. S.Levels .. " · " .. state.Xp .. "/" .. S.XpPerLevel .. " xp"
		.. (state.EndText and (" · " .. state.EndText) or "")
	bar.Size = UDim2.fromScale(state.Level >= S.Levels and 1 or math.clamp(state.Xp / S.XpPerLevel, 0, 1), 1)
	passLabel.Text = state.Paid and "Season Pass: active" or "Season Pass: Shop > Robux"
	for _, child in strip:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for level = 1, S.Levels do
		local free, paid = Store.SeasonReward(level, seasonId)
		local column = make("Frame", { Size = UDim2.fromOffset((named(free) or named(paid)) and WIDE or 110, Ui.isTouch and 330 or 320), BackgroundTransparency = 1, LayoutOrder = level,
			ZIndex = 31, Parent = strip })
		label({ Size = UDim2.new(1, 0, 0, 20), Text = "Level " .. level, Font = Enum.Font.GothamBold,
			TextColor3 = state.Level >= level and Color3.new(1, 1, 1) or Ui.TEXT_DIM, ZIndex = 32, Parent = column })
		rewardBox(column, free, level, "Free", Ui.isTouch and 24 or 26)
		rewardBox(column, paid, level, "Paid", Ui.isTouch and 178 or 166)
	end
end

-------------------------------------------------------------------------------
-- Ranked tab
-------------------------------------------------------------------------------
local rankedPage = pages.Ranked
local TOP = Ui.isTouch and 78 or 58 -- (below the touch close button, 8-72)
local leftBox = make("Frame", { Size = UDim2.fromOffset(420, 440 - TOP - 6), Position = UDim2.fromOffset(16, TOP),
	BackgroundColor3 = Ui.PANEL, ZIndex = 31, Parent = rankedPage }, { corner(12) })
local bracketLabel = label({ Size = UDim2.new(1, -24, 0, 40), Position = UDim2.fromOffset(12, 8), Text = "",
	Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 32, Parent = leftBox })
local pointsLabel = label({ Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(12, 50), Text = "",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 32, Parent = leftBox })
local rankBarBack = make("Frame", { Size = UDim2.new(1, -24, 0, 12), Position = UDim2.fromOffset(12, 82),
	BackgroundColor3 = Color3.fromRGB(50, 45, 60), ZIndex = 32, Parent = leftBox }, { corner(5) })
local rankBar = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = BRASS, ZIndex = 33, Parent = rankBarBack }, { corner(5) })
local nextLabel = label({ Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 100), Text = "", Font = Enum.Font.Gotham,
	TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 32, Parent = leftBox })
local endRewardLabel = capped({ Size = UDim2.new(1, -24, 0, 48), Position = UDim2.fromOffset(12, 130), Text = "",
	TextWrapped = true, TextColor3 = Ui.GEM, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	ZIndex = 32, Parent = leftBox }, 20)
local howLabel = capped({ Size = UDim2.new(1, -24, 0, 118), Position = UDim2.fromOffset(12, 190), Text = "", Font = Enum.Font.Gotham,
	TextWrapped = true, TextColor3 = Ui.TEXT_DIM, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	ZIndex = 32, Parent = leftBox }, 18)

local rightBox = make("Frame", { Size = UDim2.fromOffset(432, 440 - TOP - 6), Position = UDim2.fromOffset(452, TOP),
	BackgroundColor3 = Ui.PANEL, ZIndex = 31, Parent = rankedPage }, { corner(12) })
label({ Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 8), Text = "TOP OF THE MONTH",
	Font = Enum.Font.GothamBlack, TextColor3 = BRASS, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 32, Parent = rightBox })
local topList = make("Frame", { Size = UDim2.new(1, -24, 1, -78), Position = UDim2.fromOffset(12, 40), BackgroundTransparency = 1,
	ZIndex = 32, Parent = rightBox }, { make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }) })
local youLabel = label({ Size = UDim2.new(1, -24, 0, 26), Position = UDim2.new(0, 12, 1, -34), Text = "",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 32, Parent = rightBox })

local function bracketById(id)
	if id == Atlas.Champion.Id then
		return Atlas.Champion
	end
	return Config.FindById(Atlas.Brackets, id or "")
end

local function refreshRanked()
	local ok, data = pcall(Remotes.GetRanked.InvokeServer, Remotes.GetRanked)
	if not ok or not data then
		return
	end
	local bracket, nextUp = bracketById(data.Bracket), bracketById(data.Next)
	bracketLabel.Text = bracket and bracket.Name or "No rank yet"
	bracketLabel.TextColor3 = bracket and bracket.Color or Ui.TEXT_DIM
	pointsLabel.Text = data.Points .. " season points"
	local from = bracket and bracket.At or 0
	if nextUp then
		rankBar.Size = UDim2.fromScale(math.clamp((data.Points - from) / (nextUp.At - from), 0, 1), 1)
		nextLabel.Text = (nextUp.At - data.Points) .. " more for " .. nextUp.Name
	else
		rankBar.Size = UDim2.fromScale(1, 1)
		nextLabel.Text = "The top bracket. The top 100 become Champions"
	end
	if bracket then
		local title = bracket.Title and Config.FindById(Config.Titles, bracket.Title)
		endRewardLabel.Text = "If the season ended now: +" .. bracket.Gems .. " gems"
			.. (title and (" and the title " .. title.Name) or "")
	else
		endRewardLabel.Text = "Reach " .. Atlas.Brackets[1].At .. " points for a reward at the end of the month"
	end
	local P = Atlas.WinPoints
	howLabel.Text = "Points for a win: Easy " .. P.Easy .. ", Normal " .. P.Normal .. ", Hard " .. P.Hard .. ", Insane " .. P.Insane
		.. ", Mythic " .. (P.Mythic + Atlas.PerMythicTier) .. " and up. Later maps give up to twice as much, a challenge a quarter more."
		.. " Lost runs and Endless give points for every wave. " .. (data.EndText or "") .. ", then a new board starts."
	for _, child in topList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	if not data.Online then
		label({ Size = UDim2.new(1, 0, 0, 26), Text = "The leaderboard shows in the live game", Font = Enum.Font.Gotham,
			TextColor3 = Ui.TEXT_DIM, ZIndex = 33, Parent = topList })
	elseif #data.Top == 0 then
		label({ Size = UDim2.new(1, 0, 0, 26), Text = "Nobody has points yet. Be the first!", Font = Enum.Font.Gotham,
			TextColor3 = Ui.TEXT_DIM, ZIndex = 33, Parent = topList })
	end
	local rowH = Ui.isTouch and 28 or 26
	for i = 1, math.min(10, #data.Top) do
		local line = data.Top[i]
		local me = line.UserId == player.UserId
		local row = make("Frame", { Size = UDim2.new(1, 0, 0, rowH), BackgroundColor3 = me and Color3.fromRGB(90, 70, 40) or Ui.DARK,
			BackgroundTransparency = me and 0 or 0.4, LayoutOrder = i, ZIndex = 33, Parent = topList }, { corner(6) })
		label({ Size = UDim2.new(0, 36, 1, -4), Position = UDim2.fromOffset(6, 2), Text = tostring(i),
			TextColor3 = i <= 3 and BRASS or Ui.TEXT_DIM, ZIndex = 34, Parent = row })
		label({ Size = UDim2.new(1, -150, 1, -4), Position = UDim2.fromOffset(48, 2), Text = line.Name,
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 34, Parent = row })
		label({ Size = UDim2.new(0, 90, 1, -4), Position = UDim2.new(1, -96, 0, 2), Text = tostring(line.Points),
			TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = BRASS, ZIndex = 34, Parent = row })
	end
	youLabel.Text = data.Rank and ("You: number " .. data.Rank .. " this month")
		or (data.Online and "You: not in the top 50 yet" or "")
end

-------------------------------------------------------------------------------
-- Atlas tab
-------------------------------------------------------------------------------
local atlasPage = pages.Atlas
local atlas = nil -- { Stars, Claimed, Cleared }
local selected = nil -- { Map, Column }

local starsLabel = label({ Size = UDim2.fromOffset(600, 26), Position = UDim2.fromOffset(16, TOP - 2), Text = "",
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = BRASS, ZIndex = 31, Parent = atlasPage })
local goalLabel = label({ Size = UDim2.fromOffset(600, 22), Position = UDim2.fromOffset(16, TOP + 26), Text = "",
	Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = atlasPage })

local GRID_Y = TOP + 54
local NAME_W, CELL_W, ROW_H, GAP = 140, 88, Ui.isTouch and 56 or 50, 4
local grid = make("ScrollingFrame", { Size = UDim2.fromOffset(NAME_W + 5 * (CELL_W + GAP) + 12, 440 - GRID_Y),
	Position = UDim2.fromOffset(16, GRID_Y), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
	ScrollingDirection = Enum.ScrollingDirection.Y, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
	ZIndex = 31, Parent = atlasPage }, { make("UIListLayout", { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder }) })

local DETAIL_H = 206
local detailBox = make("Frame", { Size = UDim2.fromOffset(252, DETAIL_H), Position = UDim2.fromOffset(632, TOP),
	BackgroundColor3 = Ui.PANEL, ZIndex = 31, Parent = atlasPage }, { corner(12) })
local detailTitle = label({ Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 8), Text = "",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 32, Parent = detailBox })
local detailLines = {}
for star = 1, 3 do
	local y = 38 + (star - 1) * 54
	local pip = make("Frame", { Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(18, y + 10), AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = 45, ZIndex = 32, Parent = detailBox }, { corner(3), stroke(BRASS, 1.5) })
	local text = capped({ Size = UDim2.new(1, -48, 0, 50), Position = UDim2.fromOffset(38, y), Text = "", Font = Enum.Font.Gotham,
		TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 32,
		Parent = detailBox }, 17)
	detailLines[star] = { Pip = pip, Text = text }
end

local rewardBoxA = make("Frame", { Size = UDim2.fromOffset(252, 440 - TOP - DETAIL_H - 8), Position = UDim2.fromOffset(632, TOP + DETAIL_H + 8),
	BackgroundColor3 = Ui.PANEL, ZIndex = 31, Parent = atlasPage }, { corner(12), stroke(BRASS, 1) })
local milestoneLabel = label({ Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 6), Text = "",
	TextColor3 = BRASS, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 32, Parent = rewardBoxA })
local milestonePicture = make("Frame", { Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(10, 32), BackgroundTransparency = 1,
	ZIndex = 32, Parent = rewardBoxA })
local milestoneText = capped({ Size = UDim2.new(1, -80, 0, 48), Position = UDim2.fromOffset(70, 34), Text = "", TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 32, Parent = rewardBoxA }, 18)
local claimAtlasButton = button({ Name = "ClaimAtlas", Size = UDim2.new(1, -20, 0, Ui.isTouch and 48 or 34), Position = UDim2.new(0, 10, 1, -(Ui.isTouch and 54 or 40)),
	Text = "", ZIndex = 32, Parent = rewardBoxA })
Ui.evenText(claimAtlasButton, 22)

local function columnInfo(column)
	return Config.FindById(Config.Difficulties, column)
end

local function showDetail()
	if not atlas or not selected then
		return
	end
	local map = Config.Maps[selected.Map]
	local open = Atlas.Open(atlas.Cleared, selected.Map, selected.Column)
	detailTitle.Text = (map and map.Name or selected.Map) .. " · " .. selected.Column
	for star, line in detailLines do
		local has = Atlas.Has(atlas.Stars, selected.Map, selected.Column, star)
		line.Pip.BackgroundColor3 = has and BRASS or Ui.DARK
		line.Text.Text = Atlas.StarText(selected.Map, selected.Column, star)
		line.Text.TextColor3 = has and Color3.new(1, 1, 1) or Ui.TEXT_DIM
	end
	if not open then
		local diff = columnInfo(selected.Column)
		detailLines[3].Text.Text = detailLines[3].Text.Text .. " (opens after a " .. (diff and diff.Unlock or "") .. " win here)"
	end
end

local function refreshAtlas()
	if not atlas then
		return
	end
	local have, max = Atlas.Count(atlas.Stars), Atlas.MaxStars()
	starsLabel.Text = "Mastery Atlas: " .. have .. " / " .. max .. " stars"
	local nextStar = Atlas.Next(atlas.Stars, atlas.Cleared)
	goalLabel.Text = nextStar and ("Next star: " .. nextStar.Text) or "Every open star is yours. Win harder difficulties to open more"
	if not selected then
		selected = nextStar and { Map = nextStar.Map, Column = nextStar.Column } or { Map = Config.MapOrder[1], Column = "Normal" }
	end
	-- (the cells are rebuilt: a controller's highlight moves to the new cell of the same square)
	local GuiService = game:GetService("GuiService")
	local focused = GuiService.SelectedObject
	local focusName = focused and focused:IsDescendantOf(grid) and focused.Name or nil
	for _, child in grid:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	-- the header: one column per difficulty, in its own colour
	local header = make("Frame", { Size = UDim2.new(1, -12, 0, 22), BackgroundTransparency = 1, LayoutOrder = 0, ZIndex = 32, Parent = grid })
	for c, column in Atlas.Columns do
		local diff = columnInfo(column)
		label({ Size = UDim2.fromOffset(CELL_W, 22), Position = UDim2.fromOffset(NAME_W + (c - 1) * (CELL_W + GAP), 0), Text = diff and diff.Name or column,
			TextColor3 = diff and diff.Color or Color3.new(1, 1, 1), ZIndex = 33, Parent = header })
	end
	for r, mapId in Config.MapOrder do
		local map = Config.Maps[mapId]
		local row = make("Frame", { Size = UDim2.new(1, -12, 0, ROW_H), BackgroundTransparency = 1, LayoutOrder = r, ZIndex = 32, Parent = grid })
		capped({ Size = UDim2.fromOffset(NAME_W - 8, ROW_H - 8), Position = UDim2.fromOffset(0, 4), Text = map.Name, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = row }, 18)
		for c, column in Atlas.Columns do
			local open = Atlas.Open(atlas.Cleared, mapId, column)
			local count = Atlas.SquareCount(atlas.Stars, mapId, column)
			local isSelected = selected and selected.Map == mapId and selected.Column == column
			local cell = make("TextButton", { Name = mapId .. "_" .. column, Size = UDim2.fromOffset(CELL_W, ROW_H),
				Position = UDim2.fromOffset(NAME_W + (c - 1) * (CELL_W + GAP), 0), Text = "", AutoButtonColor = true,
				BackgroundColor3 = count == 3 and Color3.fromRGB(96, 74, 38) or Ui.PANEL, BackgroundTransparency = open and 0 or 0.55,
				ZIndex = 33, Parent = row }, { corner(8), stroke(isSelected and Color3.new(1, 1, 1) or BRASS, isSelected and 2 or 1) })
			if open then
				for star = 1, 3 do
					local has = Atlas.Has(atlas.Stars, mapId, column, star)
					make("Frame", { Size = UDim2.fromOffset(14, 14), Position = UDim2.new(0.5, (star - 2) * 24, 0.5, 0),
						AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, BackgroundColor3 = has and BRASS or Ui.DARK, ZIndex = 34,
						Parent = cell }, { corner(3), stroke(BRASS, 1.5) })
				end
			else
				Icons.Draw(cell, "Lock", Ui.TEXT_DIM, { Size = UDim2.fromScale(0.5, 0.5), Position = UDim2.fromScale(0.25, 0.25), ZIndex = 34 })
			end
			cell.Activated:Connect(function()
				selected = { Map = mapId, Column = column }
				Ui.playSound("Click")
				refreshAtlas()
			end)
		end
	end
	if focusName then
		GuiService.SelectedObject = grid:FindFirstChild(focusName, true)
	end
	showDetail()
	-- the next reward
	local m = Atlas.NextMilestone(atlas.Claimed)
	for _, child in milestonePicture:GetChildren() do
		child:Destroy()
	end
	if m then
		milestoneLabel.Text = "Reward at " .. m.At .. " stars"
		Ui.rewardPicture(milestonePicture, m, m.Kind == "Skin" and Store.Skins[m.Id] or nil, 33)
		milestoneText.Text = rewardText(m)
		local ready = have >= m.At
		claimAtlasButton.Text = ready and "Claim" or (m.At - have) .. " more stars"
		claimAtlasButton.BackgroundColor3 = ready and Color3.fromRGB(60, 140, 60) or Color3.fromRGB(70, 70, 80)
	else
		milestoneLabel.Text = "Every reward claimed"
		milestoneText.Text = "Atlas Master!"
		claimAtlasButton.Text = "Done"
		claimAtlasButton.BackgroundColor3 = Color3.fromRGB(70, 70, 80)
	end
end

claimAtlasButton.Activated:Connect(function()
	local ok = Remotes.ClaimAtlas:InvokeServer()
	if ok then
		Ui.playSound("Coin")
		Ui.pop(milestonePicture, 1.15)
	end
end)

-------------------------------------------------------------------------------
-- tabs, dots, opening and closing
-------------------------------------------------------------------------------
local currentTab = "Pass"
local function showTab(id)
	currentTab = id
	for tabId, page in pages do
		page.Visible = tabId == id
		tabButtons[tabId].BackgroundColor3 = tabId == id and Color3.fromRGB(150, 95, 50) or Ui.PANEL
	end
	if id == "Pass" then
		refreshPass()
	elseif id == "Ranked" then
		task.spawn(refreshRanked)
	else
		atlas = Remotes.GetAtlas:InvokeServer() or atlas
		refreshAtlas()
	end
end
for id, b in tabButtons do
	b.Activated:Connect(function()
		showTab(id)
	end)
end

Remotes.Season.OnClientEvent:Connect(function(s)
	local name, endText = state and state.Name, state and state.EndText
	state = s
	state.Name, state.EndText = state.Name or name, state.EndText or endText
	if panel.Visible and currentTab == "Pass" then
		refreshPass()
	end
end)
Remotes.Atlas.OnClientEvent:Connect(function(a)
	atlas = a
	if panel.Visible and currentTab == "Atlas" then
		refreshAtlas()
	end
end)
local function refreshDots()
	local season, atlasReady = player:GetAttribute("SeasonReady") or 0, player:GetAttribute("AtlasReady") or 0
	dot.Visible = season + atlasReady > 0
	tabDots.Pass.Visible = season > 0
	tabDots.Atlas.Visible = atlasReady > 0
end
player:GetAttributeChangedSignal("SeasonReady"):Connect(refreshDots)
player:GetAttributeChangedSignal("AtlasReady"):Connect(refreshDots)
refreshDots()

local function toggle()
	panel.Visible = not panel.Visible
	if panel.Visible then
		state = Remotes.GetSeason:InvokeServer() or state
		Ui.pop(panel, 0.85)
		-- opens on the tab with something to claim (the pass first), else where it was left
		if (player:GetAttribute("SeasonReady") or 0) > 0 then
			showTab("Pass")
		elseif (player:GetAttribute("AtlasReady") or 0) > 0 then
			showTab("Atlas")
		else
			showTab(currentTab)
		end
	end
end
seasonButton.Activated:Connect(toggle)
seasonButton.Press.Event:Connect(toggle)
closeButton.Activated:Connect(function()
	panel.Visible = false
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.K then
		toggle()
	elseif input.KeyCode == Enum.KeyCode.Q then
		panel.Visible = false
	end
end)

-- controllers: the highlight jumps into the panel when it opens, B closes it
Ui.Gamepad.Panel(panel, { closeButton = closeButton })
-- on touch, Roblox's thumbstick and jump button hide while it is open (its rows reach both bottom corners)
Ui.hideTouchControlsWhileOpen(panel)
