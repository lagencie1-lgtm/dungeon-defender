-- Trading Plaza tour, client side: holds phone camera views of the Harbour Bazaar and marks each one
-- ("[MAPTOUR] <unix ms> shot Plaza <view>") so scripts/map_tour.py --tour plazatour can cut the stills.
-- Views at player height (eyes 5 studs up, the follow camera's height behind a player): the spawn view, the ship
-- from the middle, the plaza from the ship's deck, from a stall, from the gate, and a high overview.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local PlazaLayout = require(ReplicatedStorage.Shared.PlazaLayout)
local cue = ReplicatedStorage:WaitForChild("TourCue")
local camera = workspace.CurrentCamera

local function mark(...)
	print("[MAPTOUR]", DateTime.now().UnixTimestampMillis, ...)
end

local HOLD = 2.6
local function hold(name, eye, look)
	camera.CameraType = Enum.CameraType.Scriptable
	local stop = os.clock() + HOLD
	local marked = false
	while os.clock() < stop do
		camera.CFrame = CFrame.lookAt(eye, look)
		if not marked and os.clock() > stop - HOLD + 1.6 then
			marked = true
			mark("shot", "Plaza", name)
		end
		RunService.RenderStepped:Wait()
	end
end

cue.OnClientEvent:Connect(function()
	-- no screen opens by itself on arrival: players come to trade, and on a phone a screen covers the whole plaza (the
	-- Daily Quests screen covered every view, 2026-12-17)
	local Ui = require(script.Parent:WaitForChild("Client"):WaitForChild("Ui"))
	local open = {}
	for _, d in game:GetService("Players").LocalPlayer.PlayerGui:GetDescendants() do
		if d:IsA("Frame") and d.Visible and d.ZIndex >= 30 and d.BackgroundTransparency < 0.5
			and d.AbsoluteSize.X > 300 and d.AbsoluteSize.Y > 150 then
			local up, shown = d, true
			while up and not up:IsA("ScreenGui") do
				up = up.Parent
				shown = shown and (not up:IsA("GuiObject") or up.Visible)
			end
			if shown and up and up.Enabled then
				table.insert(open, up.Name .. "." .. d.Name .. " " .. tostring(d.AbsoluteSize))
			end
		end
	end
	cue:FireServer("screens", not Ui.anyPanelOpen() and #open == 0, (Ui.anyPanelOpen() and "a panel is open; " or "") .. table.concat(open, ", "))
	local c = Config.OutpostCenter
	local v = Vector3.new
	local spawn = c + PlazaLayout.Spawn
	local S = PlazaLayout.Ship
	local ship = c + v(S.At.X, S.DeckY + 3, S.At.Z)
	local deckEye = c + v(S.At.X - 4, S.DeckY + 7, S.At.Z + (S.DeckZ or 0) + 9) -- (at the rail, over the gangplank)
	-- the follow camera as a player sees it on spawn: 12 behind, 7 up, looking north
	hold("spawn", spawn + v(0, 8, 12), spawn + v(0, 3, -30))
	hold("ship", c + v(10, 7, 4), ship + v(0, 8, 0))
	hold("fromdeck", deckEye, c + v(0, 0, 20))
	-- the Collection Book lectern close up, from the walk side (its book faces +Z, toward the spawn)
	local lec = c + PlazaLayout.Lectern.At
	hold("lectern", lec + v(3, 7, 10), lec + v(0, 3.5, 0))
	hold("stall", c + v(-13, 6.5, 14), c + v(-27, 4, 4)) -- (a west stall with its keeper)
	hold("gate", c + v(16, 7, -2), c + PlazaLayout.Gate.At + v(0, 8, 0))
	hold("overview", c + v(70, 70, 90), c + v(-4, 0, -14))
	camera.CameraType = Enum.CameraType.Custom
	-- the next-goal line at the top shows whole (it read "...or tap" with "Trade" cut off, 2026-12-13)
	local goal = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("NextGoal", true)
	cue:FireServer("goal", goal and goal.Visible and goal.TextFits, goal and goal.Text or "missing",
		goal and goal.AbsoluteSize.X or 0, goal and goal.TextBounds.X or 0)
	cue:FireServer("done")
end)
