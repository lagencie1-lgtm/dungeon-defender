-- Offline check of the difficulty twists, leak damage and early-call bonus (no Studio needed):
--   python scripts/check_twists.py   (needs the luau CLI from github.com/luau-lang/luau releases on PATH or in tools/)
-- Loads src/shared/Config.luau and Twists.luau with small stand-ins for Roblox types, prints each difficulty's
-- waves for every map and checks the rules with numbers (CLAUDE.md: every complaint becomes a rule a tool checks).
-- 2026-12-18 blind check: "difficulty = HP only" and "leaks are all or nothing".

-- (scripts/check_twists.py bundles src/shared modules into one file before this one: the luau CLI has no file
-- reading; LoadShared(name) returns a module, with stand-ins for Color3, Vector3 and Vector2)
local load = LoadShared

local Config = load("Config")
local Twists = load("Twists")

local failures = 0
local function check(ok, text)
	if not ok then
		failures += 1
		print("FAILED: " .. text)
	end
end

local function waveStats(waves)
	local monsters, elites, kinds = 0, 0, {}
	for _, wave in waves do
		for _, g in ipairs(wave) do
			monsters += g.Count
			if g.EliteEvery then
				elites += g.Count // g.EliteEvery
			end
			kinds[g.Enemy] = true
		end
	end
	local n = 0
	for _ in kinds do
		n += 1
	end
	return monsters, elites, n
end

-- 1. every difficulty above Normal changes the waves themselves, and every map's harder waves still end on its boss
for _, mapId in Config.MapOrder do
	local base = Config.Maps[mapId].Waves
	local line = mapId
	for _, d in Config.Difficulties do
		local waves = Twists.Waves(base, d.Id, 4, mapId)
		local monsters, elites, kinds = waveStats(waves)
		line ..= string.format("  %s %d mons/%d elite/%d kinds", d.Id, monsters, elites, kinds)
		check(#waves == #base, mapId .. " " .. d.Id .. " has another wave count")
		local last = waves[#waves]
		local bossLast = false
		for _, g in ipairs(last) do
			bossLast = bossLast or Config.Enemies[g.Enemy].Boss == true
		end
		check(bossLast, mapId .. " " .. d.Id .. " lost its boss")
		for w, wave in waves do
			for _, g in ipairs(wave) do
				check(Config.Enemies[g.Enemy] ~= nil, mapId .. " wave " .. w .. ": unknown monster " .. tostring(g.Enemy))
				check(not (g.Ambush and Config.Enemies[g.Enemy].Boss), "a boss ambushes")
				check(not Config.Enemies[g.Enemy].Veil or mapId == "SunkenCrypt", "veiled monsters off the crypt")
			end
		end
		if d.Id == "Easy" or d.Id == "Normal" then
			check(elites == 0 and monsters == waveStats(base), d.Id .. " must keep the map's own waves")
		else
			check(elites > 0, d.Id .. " has no elites on " .. mapId)
		end
		if d.Id == "Insane" or d.Id == "Mythic" then
			local _, _, baseKinds = waveStats(base)
			check(kinds > baseKinds, d.Id .. " brings no new monster kind to " .. mapId)
		end
	end
	print(line)
end
-- base waves must stay untouched
check(Config.Maps.CursedForest.Waves[4][1].EliteEvery == nil, "Twists.Waves changed the map's own waves")

-- 2. Mythic: two affixes per tier, the 10 pairs all different, then round again
local seen = {}
for tier = 1, 10 do
	local lineText = Twists.AffixLine("Mythic", tier)
	check(lineText ~= nil and not seen[lineText], "mythic tier " .. tier .. " repeats or has no affixes")
	seen[lineText or ""] = true
	if tier <= 3 then
		print("Mythic " .. tier .. ": " .. tostring(lineText))
	end
end
check(Twists.AffixLine("Mythic", 11) == Twists.AffixLine("Mythic", 1), "the affix pairs don't come round again")
check(Twists.AffixLine("Insane", 3) == nil, "affixes below Mythic")

-- 3. elite stats: tougher and armored, never a boss, the base table untouched
local eliteStats, eliteHealth = Twists.Stats("Goblin", { Elite = true, Affixes = {} })
check(eliteStats.Elite and eliteHealth == Config.Elite.Health and eliteStats.Armor == Config.Elite.Armor, "elite goblin stats")
check(Config.Enemies.Goblin.Elite == nil and Config.Enemies.Goblin.Armor == nil, "elite changed the goblin itself")
local bossStats, bossHealth = Twists.Stats("GoblinKing", { Elite = true, Affixes = {} })
check(not bossStats.Elite and bossHealth == 1, "a boss turned elite")

-- 4. leaks scale: Normal full health unchanged, harder costs more, a hurt boss is not the whole portal
local L = Config.LeakDamage
local E = Config.Enemies
print(string.format("leaks  goblin N %d H %d I %d | brute N %d I %d | boss at 100%% N %d, 30%% N %d I %d, 5%% N %d",
	L(E.Goblin, 1, "Normal"), L(E.Goblin, 1, "Hard"), L(E.Goblin, 1, "Insane"), L(E.Brute, 1, "Normal"),
	L(E.Brute, 1, "Insane"), L(E.GoblinKing, 1, "Normal"), L(E.GoblinKing, 0.3, "Normal"), L(E.GoblinKing, 0.3, "Insane"),
	L(E.GoblinKing, 0.05, "Normal")))
for name, stats in E do
	if (stats.Damage or 0) > 0 and not stats.Boss then
		check(L(stats, 1, "Normal") == math.ceil(stats.Damage), name .. ": a Normal full-health leak changed")
	end
end
check(L(E.Goblin, 1, "Insane") >= 2, "an Insane goblin leak still costs 1")
check(L(E.GoblinKing, 1, "Normal") >= Config.PortalHealth, "a full-health boss leak no longer ends the run")
check(L(E.GoblinKing, 0.3, "Normal") <= 35, "a 30% boss leak costs more than a third of the portal")
check(L(E.GoblinKing, 0.01, "Normal") == Config.Leak.BossMin, "a nearly dead boss leak is not BossMin")
check(L(E.LootGoblin, 1, "Insane") == 0, "the Loot Goblin hurts the portal")

-- 5. early call: nothing in the first build phase, the overlap pays more than any break
local breakMax = Config.EarlyCallBonus(2, Config.BreakTime, false)
local overlap = Config.EarlyCallBonus(2, nil, true)
print(string.format("early call  first break %d, full break %d, 5 s left %d, on top of a wave %d",
	Config.EarlyCallBonus(1, Config.FirstBreakTime, false), breakMax, Config.EarlyCallBonus(2, 5, false), overlap))
check(Config.EarlyCallBonus(1, Config.FirstBreakTime, false) == 0, "an early call pays in the first break")
check(overlap > breakMax and breakMax > 0, "calling on top of a wave doesn't pay more than skipping a break")
check(overlap <= Config.WaveBonusGold + 30, "the overlap bonus is bigger than a late wave's clear bonus")

print(failures == 0 and "[TWISTCHECK] OK" or ("[TWISTCHECK] FAILED " .. failures))
