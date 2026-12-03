-- Roblox's own screens that repeat ours are switched off on every device:
--   Backpack Roblox's tool hotbar (our heroes use buttons and the Backpack screen, not Tools)
-- Kept on: Roblox's health bar (the only live display of the hero's health: the hero panel shows max health only, and
-- the overhead bar is off in HeroService; 2026-12-03, turn it off only once our HUD has its own hero health bar),
-- the player list (it shows leaderstats on purpose), chat, emotes and the Roblox menu.
local StarterGui = game:GetService("StarterGui")

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
