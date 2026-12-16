-- The Guild screen (2026-12-16). Not in a guild: a list of guilds to join (guilds playing on this server first),
-- join by a friend's code, or make your own (name from three word lists, a crest). In a guild: three tabs.
--   Goal: the shared weekly goal, 5 steps, each opened by every member who earned ClaimMin points this week
--   Quests: this week's 3 guild quests (gold for you, points for the guild)
--   Members: who is in it, their points this week; the leader can remove a member or pass the lead; Leave
-- The server does everything (server/GuildService); this screen only shows it and sends presses.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons)
local make, corner, stroke, button = Ui.make, Ui.corner, Ui.stroke, Ui.button
-- a text label with optional children (a size cap, a corner)
local function label(props, children)
	local l = Ui.label(props)
	for _, child in children or {} do
		child.Parent = l
	end
	return l
end

local G = Config.Guild
local player = Players.LocalPlayer
local CREAM = Color3.fromRGB(255, 236, 200)
local BRASS = Color3.fromRGB(214, 170, 80)
local GREEN = Color3.fromRGB(60, 140, 60)
local GREY = Color3.fromRGB(70, 70, 80)
local TOUCH = Ui.isTouch
local BUTTON_H = TOUCH and 48 or 44 -- (touch: 48 design px, 36 px on the smallest phone; device pass 2026-12-12)

local W, H = 620, 340
local gui = make("ScreenGui", { Name = "GuildHud", ResetOnSpawn = false, DisplayOrder = 3,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui })
Ui.fitRoot(gui, root, W + 24, H + 24)

local guildButton, readyDot = require(script.Parent.Menu).Add("Guild", "Guild", 11)

local panel = make("Frame", { Name = "GuildPanel", Size = UDim2.fromOffset(W, H), Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Ui.DARK, Visible = false, ZIndex = 30, Parent = root },
	{ corner(18), stroke(BRASS, 3) })

-- a crest: the emblem in cream on a shield of the guild's colour
local function crest(parent, emblem, colour, size, position)
	local holder = make("Frame", { Name = "Crest", Size = UDim2.fromOffset(size, size), Position = position or UDim2.new(),
		BackgroundColor3 = G.Colours[colour or 1] or G.Colours[1], ZIndex = (parent.ZIndex or 30) + 1, Parent = parent },
		{ corner(math.floor(size * 0.22)), stroke(BRASS, 2) })
	local icon = Icons.Draw(holder, G.Emblems[emblem or 1] or "Heroes", CREAM,
		{ Size = UDim2.fromScale(0.72, 0.72), Position = UDim2.fromScale(0.14, 0.14) })
	for _, d in icon:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = holder.ZIndex + 1
		end
	end
	return holder
end

-- header: crest, title, close
local headerCrest = make("Frame", { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(16, 8), BackgroundTransparency = 1,
	ZIndex = 31, Parent = panel })
local title = label({ Size = UDim2.new(1, -150, 0, 34), Position = UDim2.fromOffset(64, 10), Text = "Guilds",
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31, Parent = panel })
local closeButton = button({ Size = UDim2.fromOffset(BUTTON_H, BUTTON_H), Position = UDim2.new(1, -12, 0, 6),
	AnchorPoint = Vector2.new(1, 0), Text = "X", BackgroundColor3 = Color3.fromRGB(140, 50, 50), ZIndex = 31, Parent = panel })

-- the body: everything below the header is rebuilt on each update
local body = make("Frame", { Name = "Body", Size = UDim2.new(1, -24, 1, -60), Position = UDim2.fromOffset(12, 56),
	BackgroundTransparency = 1, ZIndex = 31, Parent = panel })

local state = nil -- the last view from the server
local mode = "Browse" -- not in a guild: "Browse" or "Create"
local tab = "Goal" -- in a guild: "Goal", "Quests" or "Members"
local showLast = false -- Goal tab: last week's steps instead of this week's
local browseRows = nil
local pick = { 1, 1, 1, 1, 1 } -- name words 1-3, emblem, colour
local confirmAt = {} -- two-press buttons (Leave, Remove): [key] = os.clock() of the first press
local render -- (defined below)

local function say(text, good)
	Ui.playSound(good and "Coin" or "Click")
	local toast = label({ Size = UDim2.new(1, -40, 0, 26), Position = UDim2.new(0.5, 0, 1, -8), AnchorPoint = Vector2.new(0.5, 1),
		Text = text, TextColor3 = good and Ui.GOLD or Ui.BAD, BackgroundColor3 = Ui.DARK, BackgroundTransparency = 0.1,
		ZIndex = 45, Parent = panel }, { corner(8) })
	make("UITextSizeConstraint", { MaxTextSize = 18, Parent = toast })
	task.delay(2.6, function()
		toast:Destroy()
	end)
end

local function act(action, ...)
	local ok, a, b = Remotes.GuildAction:InvokeServer(action, ...)
	return ok, a, b
end

-- small dim text. props.Max = the biggest text size (taken out before the label is made)
local function small(props)
	local max = props.Max or 18
	props.Max = nil
	props.Font = props.Font or Enum.Font.Gotham
	props.TextColor3 = props.TextColor3 or Ui.TEXT_DIM
	props.ZIndex = props.ZIndex or 33
	local l = label(props)
	make("UITextSizeConstraint", { MaxTextSize = max, Parent = l })
	return l
end

local function btn(props)
	local max = props.Max or 20
	props.Max = nil
	props.ZIndex = props.ZIndex or 33
	local b = button(props)
	Ui.evenText(b, max)
	return b
end

local function twoPress(key, b, firstText, fn)
	b.Activated:Connect(function()
		local t = confirmAt[key]
		if t and os.clock() - t < 4 then
			confirmAt[key] = nil
			fn()
		else
			confirmAt[key] = os.clock()
			b.Text = firstText
		end
	end)
end

local function list(parent, size, position)
	local scroll = make("ScrollingFrame", { Size = size, Position = position, BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 6, ScrollingDirection = Enum.ScrollingDirection.Y, AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(), ZIndex = 32, Selectable = false, Parent = parent },
		{ make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })
	return scroll
end

-------------------------------------------------------------------------------
-- not in a guild: the join list and the code box
-------------------------------------------------------------------------------
local function renderBrowse()
	title.Text = "Join a guild"
	small({ Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(4, 0), Text = "Play together: guild quests, one weekly goal, chests for everyone.",
		TextXAlignment = Enum.TextXAlignment.Left, Parent = body })
	local scroll = list(body, UDim2.new(1, 0, 1, -24 - BUTTON_H - 12), UDim2.fromOffset(0, 24))
	if not browseRows then
		small({ Size = UDim2.new(1, 0, 0, 30), Text = "Looking for guilds...", Parent = scroll })
	elseif #browseRows == 0 then
		small({ Size = UDim2.new(1, 0, 0, 30), Text = "No guilds yet. Make the first one!", Parent = scroll })
	end
	for i, row in browseRows or {} do
		local frame = make("Frame", { Size = UDim2.new(1, -10, 0, BUTTON_H + 10), BackgroundColor3 = Ui.PANEL, LayoutOrder = i,
			ZIndex = 32, Parent = scroll }, { corner(10) })
		crest(frame, row.Emblem, row.Colour, BUTTON_H - 4, UDim2.fromOffset(8, 7))
		label({ Size = UDim2.new(1, -200, 0, 24), Position = UDim2.fromOffset(BUTTON_H + 12, 5), Text = row.Name,
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = frame }, { make("UITextSizeConstraint", { MaxTextSize = 20 }) })
		local info = string.format("%d / %d players   %d points this week", row.Count, G.MaxMembers, row.Points)
		if row.Here then
			info ..= "   playing here now"
		end
		small({ Size = UDim2.new(1, -200, 0, 18), Position = UDim2.fromOffset(BUTTON_H + 12, 30), Text = info,
			TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = row.Here and Ui.GOLD or Ui.TEXT_DIM, Max = 15, Parent = frame })
		local full = row.Count >= G.MaxMembers
		local join = btn({ Size = UDim2.fromOffset(120, BUTTON_H), Position = UDim2.new(1, -8, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
			Text = full and "Full" or "Join", BackgroundColor3 = full and GREY or GREEN, Parent = frame })
		join.Activated:Connect(function()
			if full then
				return
			end
			local ok, why = act("Join", row.Id)
			if ok then
				tab = "Goal"
				say("Welcome to " .. tostring(why) .. "!", true)
			else
				say(why or "Could not join")
			end
		end)
	end
	-- the bottom bar: a friend's code, or make a guild
	local bar = make("Frame", { Size = UDim2.new(1, 0, 0, BUTTON_H), Position = UDim2.new(0, 0, 1, -BUTTON_H - 4),
		BackgroundTransparency = 1, ZIndex = 32, Parent = body })
	local box = make("TextBox", { Size = UDim2.fromOffset(150, BUTTON_H), PlaceholderText = "Friend's code", Text = "",
		ClearTextOnFocus = false, Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = CREAM,
		PlaceholderColor3 = Color3.fromRGB(160, 140, 120), BackgroundColor3 = Color3.fromRGB(30, 22, 16), ZIndex = 33, Parent = bar },
		{ corner(8), stroke(BRASS, 1), make("UITextSizeConstraint", { MaxTextSize = 20 }) })
	local codeJoin = btn({ Size = UDim2.fromOffset(110, BUTTON_H), Position = UDim2.fromOffset(158, 0), Text = "Join code",
		BackgroundColor3 = GREEN, Parent = bar })
	codeJoin.Activated:Connect(function()
		local ok, why = act("Join", box.Text)
		if ok then
			tab = "Goal"
			say("Welcome to " .. tostring(why) .. "!", true)
		else
			say(why or "Could not join")
		end
	end)
	local makeButton = btn({ Size = UDim2.fromOffset(190, BUTTON_H), Position = UDim2.new(1, 0, 0, 0), AnchorPoint = Vector2.new(1, 0),
		Text = "Make a guild", BackgroundColor3 = Color3.fromRGB(150, 110, 40), Parent = bar })
	makeButton.Activated:Connect(function()
		mode = "Create"
		render()
	end)
end

-------------------------------------------------------------------------------
-- not in a guild: making one (three words, an emblem, a colour)
-------------------------------------------------------------------------------
local PICKERS = {
	{ Name = "Word 1", Count = #G.Words1, Text = function(i) return G.Words1[i] end },
	{ Name = "Word 2", Count = #G.Words2, Text = function(i) return G.Words2[i] end },
	{ Name = "Word 3", Count = #G.Words3, Text = function(i) return G.Words3[i] end },
	{ Name = "Emblem", Count = #G.Emblems, Text = function(i) return "Emblem " .. i end },
	{ Name = "Colour", Count = #G.Colours, Text = function(i) return "Colour " .. i end },
}

local function renderCreate()
	title.Text = "Make a guild"
	local name = Config.GuildName(pick[1], pick[2], pick[3])
	-- the preview: crest and full name
	crest(body, pick[4], pick[5], 64, UDim2.fromOffset(4, 0))
	label({ Size = UDim2.new(1, -90, 0, 30), Position = UDim2.fromOffset(80, 4), Text = name, TextColor3 = CREAM,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = body }, { make("UITextSizeConstraint", { MaxTextSize = 24 }) })
	small({ Size = UDim2.new(1, -90, 0, 20), Position = UDim2.fromOffset(80, 38),
		Text = string.format("Costs %d gold. Up to %d players. Friends join with your guild's code.", G.CreateGold, G.MaxMembers),
		TextXAlignment = Enum.TextXAlignment.Left, Max = 15, Parent = body })
	-- five pickers in two columns: < word >
	local rowH = BUTTON_H + 4
	for i, p in PICKERS do
		local col = (i <= 3) and 0 or 1
		local row = (i <= 3) and (i - 1) or (i - 4)
		local x = col * 300
		local y = 72 + row * rowH
		local prev = btn({ Size = UDim2.fromOffset(BUTTON_H, BUTTON_H), Position = UDim2.fromOffset(x, y), Text = "<", Parent = body })
		local word = label({ Size = UDim2.fromOffset(180, BUTTON_H), Position = UDim2.fromOffset(x + BUTTON_H + 6, y),
			Text = p.Text(pick[i]), TextColor3 = CREAM, ZIndex = 33, Parent = body }, { make("UITextSizeConstraint", { MaxTextSize = 20 }) })
		if i == 4 or i == 5 then
			word.Text = ""
			local sample = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 33, Parent = word })
			crest(sample, i == 4 and pick[4] or 1, i == 5 and pick[5] or 8, BUTTON_H - 4, UDim2.new(0.5, -(BUTTON_H - 4) / 2, 0, 2))
		end
		local nextB = btn({ Size = UDim2.fromOffset(BUTTON_H, BUTTON_H), Position = UDim2.fromOffset(x + BUTTON_H + 192, y), Text = ">",
			Parent = body })
		prev.Activated:Connect(function()
			pick[i] = (pick[i] - 2) % p.Count + 1
			render()
		end)
		nextB.Activated:Connect(function()
			pick[i] = pick[i] % p.Count + 1
			render()
		end)
	end
	local back = btn({ Size = UDim2.fromOffset(120, BUTTON_H), Position = UDim2.new(0, 0, 1, -BUTTON_H - 4), Text = "Back", Parent = body })
	back.Activated:Connect(function()
		mode = "Browse"
		render()
	end)
	local wins = player:GetAttribute("Wins")
	local makeIt = btn({ Size = UDim2.fromOffset(240, BUTTON_H), Position = UDim2.new(1, 0, 1, -BUTTON_H - 4), AnchorPoint = Vector2.new(1, 0),
		Text = "Make it: " .. G.CreateGold .. " gold", BackgroundColor3 = GREEN, Parent = body })
	if type(wins) == "number" and wins < G.CreateWins then
		makeIt.Text = "Win a map first"
		makeIt.BackgroundColor3 = GREY
	end
	makeIt.Activated:Connect(function()
		local ok, why = act("Create", pick[1], pick[2], pick[3], pick[4], pick[5])
		if ok then
			mode, tab = "Browse", "Members"
			say("Your guild is made! Its code is " .. tostring(why), true)
		else
			say(why or "Could not make it")
		end
	end)
end

-------------------------------------------------------------------------------
-- in a guild: tabs
-------------------------------------------------------------------------------
local function rewardText(step)
	local parts = { step.Gold .. " gold", step.Gems .. " gems" }
	if step.Scrolls then
		table.insert(parts, step.Scrolls .. (step.Scrolls == 1 and " scroll" or " scrolls"))
	end
	return table.concat(parts, "\n")
end

local function renderGoal(v)
	local last = showLast and v.Last
	local points = last and v.Last.Points or v.Guild.Points
	local mine = last and v.Last.MyPoints or v.MyPoints
	local steps = last and v.Last.Steps or v.Steps
	local top = G.Steps[#G.Steps].At
	-- the next goal, always in sight
	local nextText
	for i, step in G.Steps do
		if points < step.At then
			nextText = string.format("Next: step %d at %d points (%d to go)", i, step.At, step.At - points)
			break
		end
	end
	nextText = nextText or "Every step reached. Amazing guild!"
	label({ Size = UDim2.new(1, -170, 0, 24), Position = UDim2.fromOffset(4, 0),
		Text = (last and "Last week: " or "This week: ") .. points .. " guild points", TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 33, Parent = body }, { make("UITextSizeConstraint", { MaxTextSize = 22 }) })
	small({ Size = UDim2.new(1, -170, 0, 18), Position = UDim2.fromOffset(4, 26), Text = last and "Open what your guild reached last week" or nextText,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Ui.GOLD, Parent = body })
	if v.Last then
		local lastButton = btn({ Size = UDim2.fromOffset(160, 44), Position = UDim2.new(1, 0, 0, 0), AnchorPoint = Vector2.new(1, 0),
			Text = showLast and "This week" or "Last week", BackgroundColor3 = showLast and GREY or Color3.fromRGB(150, 110, 40), Parent = body })
		lastButton.Activated:Connect(function()
			showLast = not showLast
			render()
		end)
	end
	-- the bar with the 5 step marks
	local barBack = make("Frame", { Size = UDim2.new(1, -8, 0, 12), Position = UDim2.fromOffset(4, 48), BackgroundColor3 = Color3.fromRGB(50, 45, 60),
		ZIndex = 32, Parent = body }, { corner(6) })
	make("Frame", { Size = UDim2.fromScale(math.clamp(points / top, 0, 1), 1), BackgroundColor3 = Color3.fromRGB(120, 220, 120),
		ZIndex = 33, Parent = barBack }, { corner(6) })
	for _, step in G.Steps do
		make("Frame", { Size = UDim2.fromOffset(3, 20), Position = UDim2.new(step.At / top, -1, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = points >= step.At and Ui.GOLD or CREAM, ZIndex = 34, Parent = barBack })
	end
	-- the 5 steps
	local tileW = math.floor((W - 24 - 4 * 8) / #G.Steps)
	for i, step in G.Steps do
		local s = steps[i]
		local tile = make("Frame", { Size = UDim2.fromOffset(tileW, 138), Position = UDim2.fromOffset((i - 1) * (tileW + 8), 66),
			BackgroundColor3 = Ui.PANEL, ZIndex = 32, Parent = body }, { corner(10), stroke(s == "Ready" and Ui.GOLD or BRASS, s == "Ready" and 2 or 1) })
		label({ Size = UDim2.new(1, -8, 0, 20), Position = UDim2.fromOffset(4, 4), Text = "Step " .. i, ZIndex = 33, Parent = tile },
			{ make("UITextSizeConstraint", { MaxTextSize = 18 }) })
		small({ Size = UDim2.new(1, -8, 0, 14), Position = UDim2.fromOffset(4, 24), Text = step.At .. " points", Max = 14, Parent = tile })
		small({ Size = UDim2.new(1, -8, 0, 44), Position = UDim2.fromOffset(4, 40), Text = rewardText(step), TextColor3 = Ui.GOLD,
			Max = 15, Parent = tile })
		local text, colour = "Locked", GREY
		if s == "Claimed" then
			text = "Opened"
		elseif s == "Ready" then
			text, colour = "Open!", GREEN
		elseif s == "NeedPoints" then
			text = "Earn " .. G.ClaimMin
		end
		local b = btn({ Size = UDim2.new(1, -8, 0, BUTTON_H), Position = UDim2.new(0, 4, 1, -BUTTON_H - 4), Text = text,
			BackgroundColor3 = colour, Max = 18, Parent = tile })
		b.Activated:Connect(function()
			if s ~= "Ready" then
				if s == "NeedPoints" then
					say("Earn " .. G.ClaimMin .. " guild points yourself first (you have " .. mine .. ")")
				end
				return
			end
			local ok, why = act("ClaimStep", last and "Last" or "Now", i)
			if ok then
				say("Step " .. i .. " opened: " .. rewardText(step):gsub("\n", ", "), true)
			else
				say(why or "Could not open it")
			end
		end)
	end
	local you = string.format("You: %d points this week", v.MyPoints)
	if v.MyPoints < G.ClaimMin then
		you ..= string.format(" (%d opens the steps)", G.ClaimMin)
	end
	if v.FriendBonus then
		you ..= string.format("   Guildmate here: +%d%% points", math.floor((G.FriendBonus - 1) * 100 + 0.5))
	end
	small({ Size = UDim2.new(1, -8, 0, 18), Position = UDim2.fromOffset(4, 208), Text = you, TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = v.FriendBonus and Ui.GOLD or Ui.TEXT_DIM, Parent = body })
end

local function renderQuests(v)
	local left = v.ResetIn or 0
	small({ Size = UDim2.new(1, -8, 0, 18), Position = UDim2.fromOffset(4, 0),
		Text = string.format("This week's guild quests. New ones in %dd %dh", left // 86400, (left % 86400) // 3600),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = body })
	for i, q in v.Quests do
		local info = Config.FindById(G.Quests, q.Id)
		if not info then
			continue
		end
		local row = make("Frame", { Size = UDim2.new(1, 0, 0, 62), Position = UDim2.fromOffset(0, 24 + (i - 1) * 66),
			BackgroundColor3 = Ui.PANEL, ZIndex = 32, Parent = body }, { corner(10) })
		label({ Size = UDim2.new(1, -200, 0, 22), Position = UDim2.fromOffset(12, 4), Text = string.format(info.Text, info.Goal),
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = row }, { make("UITextSizeConstraint", { MaxTextSize = 20 }) })
		small({ Size = UDim2.new(1, -200, 0, 16), Position = UDim2.fromOffset(12, 28),
			Text = string.format("You get %d gold, your guild gets %d points", info.Gold, info.Points), TextColor3 = Ui.GOLD, Max = 15,
			TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		local barBack = make("Frame", { Size = UDim2.new(1, -200, 0, 8), Position = UDim2.fromOffset(12, 48),
			BackgroundColor3 = Color3.fromRGB(50, 45, 60), ZIndex = 33, Parent = row }, { corner(4) })
		make("Frame", { Size = UDim2.fromScale(math.clamp(q.Progress / info.Goal, 0, 1), 1), BackgroundColor3 = Color3.fromRGB(120, 220, 120),
			ZIndex = 34, Parent = barBack }, { corner(4) })
		local text, colour = q.Progress .. " / " .. info.Goal, GREY
		if q.Claimed then
			text = "Claimed"
		elseif q.Progress >= info.Goal then
			text, colour = "Claim!", GREEN
		end
		local claim = btn({ Size = UDim2.fromOffset(170, BUTTON_H), Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
			Text = text, BackgroundColor3 = colour, Parent = row })
		claim.Activated:Connect(function()
			if q.Claimed or q.Progress < info.Goal then
				return
			end
			local ok, gold, pts = act("ClaimQuest", i)
			if ok then
				say(string.format("+%d gold, +%d guild points", gold, pts), true)
			else
				say(gold or "Could not claim it")
			end
		end)
	end
end

local function renderMembers(v)
	small({ Size = UDim2.new(1, -260, 0, 18), Position = UDim2.fromOffset(4, 0),
		Text = string.format("%d / %d players. Points this week:", v.Guild.Count, G.MaxMembers), TextXAlignment = Enum.TextXAlignment.Left,
		Parent = body })
	local scroll = list(body, UDim2.new(1, 0, 1, -24 - BUTTON_H - 12), UDim2.fromOffset(0, 24))
	for i, m in v.Guild.Members do
		local me = m.UserId == tostring(player.UserId)
		local row = make("Frame", { Size = UDim2.new(1, -10, 0, BUTTON_H + 6), BackgroundColor3 = me and Color3.fromRGB(84, 62, 40) or Ui.PANEL,
			LayoutOrder = i, ZIndex = 32, Parent = scroll }, { corner(8) })
		make("Frame", { Size = UDim2.fromOffset(12, 12), Position = UDim2.new(0, 10, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = m.Online and Color3.fromRGB(110, 220, 110) or Color3.fromRGB(90, 85, 80), ZIndex = 33, Parent = row }, { corner(6) })
		label({ Size = UDim2.new(1, -330, 1, -8), Position = UDim2.fromOffset(30, 4), Text = m.Name .. (m.Leader and "  (leader)" or ""),
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = row }, { make("UITextSizeConstraint", { MaxTextSize = 19 }) })
		small({ Size = UDim2.fromOffset(80, BUTTON_H), Position = UDim2.new(1, -300, 0, 3), Text = tostring(m.Points), TextColor3 = Ui.GOLD,
			Parent = row })
		if v.Guild.Leader and not me then
			local lead = btn({ Size = UDim2.fromOffset(100, BUTTON_H), Position = UDim2.new(1, -112, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
				Text = "Make leader", Max = 15, Parent = row })
			twoPress("lead" .. m.UserId, lead, "Sure?", function()
				local ok, why = act("Leader", m.UserId)
				if ok then
					say(m.Name .. " leads the guild now", true)
				else
					say(why or "Could not do that")
				end
			end)
			local remove = btn({ Size = UDim2.fromOffset(100, BUTTON_H), Position = UDim2.new(1, -6, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
				Text = "Remove", BackgroundColor3 = Color3.fromRGB(140, 50, 50), Max = 15, Parent = row })
			twoPress("kick" .. m.UserId, remove, "Sure?", function()
				local ok, why = act("Kick", m.UserId)
				if not ok then
					say(why or "Could not do that")
				end
			end)
		end
	end
	local bar = make("Frame", { Size = UDim2.new(1, 0, 0, BUTTON_H), Position = UDim2.new(0, 0, 1, -BUTTON_H - 4),
		BackgroundTransparency = 1, ZIndex = 32, Parent = body })
	label({ Size = UDim2.new(1, -200, 1, 0), Text = "Guild code: " .. v.Guild.Id .. "  (friends join with it)", TextColor3 = CREAM,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33, Parent = bar }, { make("UITextSizeConstraint", { MaxTextSize = 19 }) })
	local leave = btn({ Size = UDim2.fromOffset(180, BUTTON_H), Position = UDim2.new(1, 0, 0, 0), AnchorPoint = Vector2.new(1, 0),
		Text = "Leave guild", BackgroundColor3 = Color3.fromRGB(140, 50, 50), Parent = bar })
	twoPress("leave", leave, "Press again to leave", function()
		local ok, why = act("Leave")
		if ok then
			mode, browseRows = "Browse", nil
			say("You left the guild", true)
		else
			say(why or "Could not leave")
		end
	end)
end

local TABS = { "Goal", "Quests", "Members" }
local function renderGuild(v)
	title.Text = v.Guild.Name
	crest(headerCrest, v.Guild.Emblem, v.Guild.Colour, 40)
	-- the tab row
	for i, name in TABS do
		local ready = 0
		if name == "Goal" then
			for _, s in v.Steps do
				ready += s == "Ready" and 1 or 0
			end
			for _, s in (v.Last and v.Last.Steps) or {} do
				ready += s == "Ready" and 1 or 0
			end
		elseif name == "Quests" then
			for _, q in v.Quests do
				local info = Config.FindById(G.Quests, q.Id)
				ready += (info and not q.Claimed and q.Progress >= info.Goal) and 1 or 0
			end
		end
		local b = btn({ Size = UDim2.fromOffset(150, BUTTON_H), Position = UDim2.fromOffset((i - 1) * 158, 0), Text = name .. (ready > 0 and " (" .. ready .. ")" or ""),
			BackgroundColor3 = tab == name and Color3.fromRGB(150, 110, 40) or GREY, Parent = body })
		b.Activated:Connect(function()
			tab = name
			showLast = false
			render()
		end)
	end
	local content = make("Frame", { Size = UDim2.new(1, 0, 1, -BUTTON_H - 6), Position = UDim2.fromOffset(0, BUTTON_H + 6), BackgroundTransparency = 1,
		ZIndex = 32, Parent = body })
	local saved = body
	body = content
	if tab == "Quests" then
		renderQuests(v)
	elseif tab == "Members" then
		renderMembers(v)
	else
		renderGoal(v)
	end
	body = saved
end

function render()
	if not panel.Visible then
		return
	end
	local selected = game:GetService("GuiService").SelectedObject
	local hadFocus = selected ~= nil and selected:IsDescendantOf(panel)
	body:ClearAllChildren()
	headerCrest:ClearAllChildren()
	if not state then
		title.Text = "Guilds"
		small({ Size = UDim2.new(1, 0, 0, 30), Text = "Loading...", Parent = body })
	elseif state.InGuild then
		renderGuild(state)
	elseif mode == "Create" then
		renderCreate()
	else
		renderBrowse()
	end
	-- controllers: the rebuilt screen keeps the highlight inside it
	if hadFocus and Ui.Gamepad.active then
		task.defer(Ui.Gamepad.Focus)
	end
end

local function refreshBrowse()
	task.spawn(function()
		local ok, rows = act("Browse")
		if ok and type(rows) == "table" then
			browseRows = rows
			if state and not state.InGuild and mode == "Browse" then
				render()
			end
		end
	end)
end

Remotes.Guild.OnClientEvent:Connect(function(v)
	local wasIn = state and state.InGuild
	state = v
	if wasIn and not v.InGuild then
		mode, browseRows = "Browse", nil
		if panel.Visible then
			refreshBrowse()
		end
	end
	render()
end)

player:GetAttributeChangedSignal("GuildReady"):Connect(function()
	readyDot.Visible = (player:GetAttribute("GuildReady") or 0) > 0
end)
readyDot.Visible = (player:GetAttribute("GuildReady") or 0) > 0

local function toggle()
	panel.Visible = not panel.Visible
	if panel.Visible then
		Ui.pop(panel, 0.85)
		task.spawn(function()
			local ok, v = act("Get")
			if ok and type(v) == "table" then
				state = v
				render()
				if not v.InGuild then
					refreshBrowse()
				end
			end
		end)
		render()
	end
end
guildButton.Activated:Connect(toggle)
guildButton.Press.Event:Connect(toggle)
closeButton.Activated:Connect(function()
	panel.Visible = false
end)
Remotes.OpenPanel.OnClientEvent:Connect(function(name)
	if Ui.anyPanelOpen() then
		return -- (a station never opens over another screen)
	end
	if name == "Guild" and not panel.Visible then
		toggle()
	end
end)

-- controllers: the highlight jumps into the panel when it opens, B closes it
Ui.Gamepad.Panel(panel, { closeButton = closeButton })
-- on touch, Roblox's thumbstick and jump button hide while it is open
Ui.hideTouchControlsWhileOpen(panel)
