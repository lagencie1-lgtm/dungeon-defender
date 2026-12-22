-- Each battle map's own light and mood (Lemp 2026-12-16): one table per map theme with its sun, sky haze, fog,
-- colour grade and the little that drifts in its air. The server sets the light from it (MapBuilder.setupLighting),
-- each client builds the air (MapAir.client.luau).
--
-- The rules these numbers keep (6A):
--   * no map darker than it was before this work, none under brightness 72: mood comes from colour, never from
--     darkness (scripts/map_mood.py measures it);
--   * one family per map: warm gold-violet forest, ember-orange fortress, moon-blue caves, steel-blue cliffs,
--     sea-green crypt. No two maps share more than 40% of their colours (the same script);
--   * the air is rare and small: at most 40 slow specks alive in the 70-stud field round the hero (about eight in
--     view), each under 0.7 studs and soft-edged (at 0.3 studs nobody found them on a phone still; mist wisps aside, which are nearly clear; the cliffs' rain is at most 70 thin streaks, each gone in under
--     a second), none brighter than the monsters. If you can name it, it is too strong.
local c = Color3.fromRGB

local MapMood = {}

-- A speck's look. Textures are Roblox's own (particles draw only uploaded or built-in images).
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SOFT = "rbxasset://textures/particles/smoke_main.dds"

MapMood.Themes = {
	-- Cursed Forest: a golden late afternoon; the curse is the violet in the haze and the shade
	-- (a lower sun for long shadows was tried, round 6: brightness fell from 101 to 81 and the forest shared 58% of
	-- its colours with the cliffs. The sun stays at 15.3)
	Forest = {
		-- (sun 2.7 -> 2.45, full check 2026-12-21: in the runs the sunlit faces of the orange defenders and the pink and
		-- orange monsters went near-white on every device; the shade and the haze stay as they were)
		ClockTime = 15.3, Latitude = 41.73, Brightness = 2.45, Exposure = 0.52, ShadowSoftness = 0.3,
		SunTint = c(30, 24, 10), Ambient = c(142, 148, 156), OutdoorAmbient = c(170, 178, 192),
		FogColor = c(150, 120, 190),
		Haze = { Density = 0.33, Offset = 0.08, Color = c(230, 198, 200), Decay = c(128, 96, 176), Haze = 2.4, Glare = 0.3 },
		Grade = { Brightness = 0.03, Contrast = 0.09, Saturation = 0.13, Tint = c(255, 250, 240) },
		Air = {
			-- fireflies: slow yellow-green points that blink, low over the ground
			{
				Name = "Fireflies", Texture = SOFT, Rate = 7.5, Lifetime = { 4, 6.5 }, Speed = { 0.3, 1 }, Spread = 180,
				Size = { { 0, 0 }, { 0.15, 0.42 }, { 0.85, 0.42 }, { 1, 0 } },
				Transparency = { { 0, 1 }, { 0.12, 0.1 }, { 0.3, 0.75 }, { 0.48, 0.1 }, { 0.66, 0.8 }, { 0.84, 0.15 }, { 1, 1 } },
				Color = { c(255, 240, 130), c(236, 255, 120) }, LightEmission = 1, Drag = 0.6,
				Accel = Vector3.new(0, 0.12, 0), Box = Vector3.new(70, 5, 70), Height = 4,
			},
		},
	},
	-- Magma Fortress: ember dusk. Deep orange-red light from a low sun, ash haze
	-- (rounds 5-7 lifted it to brightness 87-96 with plum shade and a flatter grade: two blind judges called that a
	-- pink wash with a blown-out lane and preferred the old deep red. The old light is back, a touch brighter)
	Magma = {
		ClockTime = 16.2, Latitude = 41.73, Brightness = 2.1, Exposure = 0.55, ShadowSoftness = 0.3,
		SunTint = c(22, 11, 4), Ambient = c(152, 136, 132), OutdoorAmbient = c(180, 158, 150),
		FogColor = c(80, 30, 20),
		Haze = { Density = 0.3, Offset = 0.1, Color = c(255, 165, 110), Decay = c(140, 60, 40), Haze = 2.5, Glare = 0.6 },
		Grade = { Brightness = 0.05, Contrast = 0.1, Saturation = 0.14, Tint = c(255, 244, 232) },
		Air = {
			-- embers: small orange sparks that rise, wander and burn out
			{
				Name = "Embers", Texture = SOFT, Rate = 9.5, Lifetime = { 3, 5 }, Speed = { 1.2, 2.6 }, Spread = 28,
				Size = { { 0, 0.38 }, { 0.6, 0.26 }, { 1, 0 } },
				Transparency = { { 0, 1 }, { 0.1, 0.05 }, { 0.7, 0.3 }, { 1, 1 } },
				Color = { c(255, 170, 60), c(200, 50, 20) }, LightEmission = 1, Drag = 0.25,
				Accel = Vector3.new(0.5, 0.5, -0.3), Box = Vector3.new(70, 4, 70), Height = 2.5,
			},
		},
	},
	-- Crystal Caves: a moonlit cavern, blue-violet, the crystals' glints hanging in the air
	Crystal = {
		ClockTime = 0, Latitude = 41.73, Brightness = 3.4, Exposure = 0.93, ShadowSoftness = 0.35,
		SunTint = c(9, 14, 26), Ambient = c(168, 168, 222), OutdoorAmbient = c(188, 184, 238),
		FogColor = c(22, 20, 50),
		Haze = { Density = 0.45, Offset = 0, Color = c(104, 104, 196), Decay = c(40, 34, 100), Haze = 2.8, Glare = 0 },
		Grade = { Brightness = 0.07, Contrast = 0.08, Saturation = 0.16, Tint = c(238, 236, 255) },
		Air = {
			-- glints: tiny pale stars that turn once and fade, almost still
			{
				Name = "Glints", Texture = SPARK, Rate = 10, Lifetime = { 3, 4.5 }, Speed = { 0, 0.25 }, Spread = 180,
				Size = { { 0, 0 }, { 0.35, 0.4 }, { 0.65, 0.36 }, { 1, 0 } },
				Transparency = { { 0, 1 }, { 0.3, 0.15 }, { 0.7, 0.3 }, { 1, 1 } },
				Color = { c(206, 196, 255), c(184, 160, 255) }, LightEmission = 0.8, Drag = 0,
				RotSpeed = { -25, 25 }, Accel = Vector3.new(0, -0.05, 0), Box = Vector3.new(70, 7, 70), Height = 5,
			},
		},
	},
	-- Stormspire Cliffs: a bright storm. Cold steel light from the other side of the sky than the forest's sun,
	-- thick blue-grey haze, mist blown across the field
	Storm = {
		Clouds = { Cover = 0.92, Density = 0.55, Color = c(176, 184, 200) },
		LaneLamp = { Color = c(255, 190, 110), Range = 16, Brightness = 1.3 }, -- warm lamps in cold rain
		PlainSky = true, -- (the forest's painted dusk sky over an overcast day read as night: the haze makes the sky here)
		ClockTime = 10.2, Latitude = 30, Brightness = 2.5, Exposure = 0.7, ShadowSoftness = 0.5,
		SunTint = c(18, 15, 6), Ambient = c(160, 174, 200), OutdoorAmbient = c(190, 206, 236),
		FogColor = c(120, 136, 168),
		Haze = { Density = 0.35, Offset = 0.15, Color = c(182, 190, 206), Decay = c(104, 116, 142), Haze = 10, Glare = 0 },
		Grade = { Brightness = 0.03, Contrast = 0.16, Saturation = -0.28, Tint = c(186, 216, 255) },
		Air = {
			-- mist: wide, nearly clear wisps the wind carries across the field
			{
				Name = "Mist", Texture = SOFT, Rate = 2, Lifetime = { 7, 9 }, Speed = { 6, 9 }, Spread = 8,
				Direction = Enum.NormalId.Right,
				Size = { { 0, 9 }, { 1, 14 } },
				Transparency = { { 0, 1 }, { 0.25, 0.72 }, { 0.75, 0.78 }, { 1, 1 } },
				Color = { c(226, 234, 248), c(206, 218, 240) }, LightEmission = 0.1, Drag = 0,
				RotSpeed = { -8, 8 }, Accel = Vector3.new(0, 0.1, 0), Box = Vector3.new(8, 5, 120), Height = 5, Upwind = 60,
			},
			-- rain: thin short streaks slanting with the wind, about ten in view at a time
			{
				Name = "Rain", Texture = SOFT, Rate = 80, Lifetime = { 0.7, 0.9 }, Speed = { 46, 54 }, Spread = 3,
				Direction = Enum.NormalId.Bottom, Streak = true,
				Size = { { 0, 0.6 }, { 1, 0.6 } }, Squash = 2.4,
				Transparency = { { 0, 0.3 }, { 1, 0.5 } },
				Color = { c(214, 226, 246), c(214, 226, 246) }, LightEmission = 0.2, Drag = 0,
				Accel = Vector3.new(10, 0, 0), Box = Vector3.new(80, 2, 80), Height = 30,
			},
		},
	},
	-- Sunken Crypt: drowned stone under sea-green light, pale wisps rising off the water
	Crypt = {
		-- (under a green grade the caves' peach road turned mustard: the grade here takes colour out, -0.12, so the
		-- road is pale sand under warm lamps and the teal comes from the shade and the haze)
		LaneLamp = { Color = c(255, 204, 136), Range = 16, Brightness = 0.9 },
		ClockTime = 0, Latitude = -24, Brightness = 3.3, Exposure = 1.05, ShadowSoftness = 0.4,
		SunTint = c(4, 26, 20), Ambient = c(134, 190, 182), OutdoorAmbient = c(152, 212, 202),
		FogColor = c(14, 44, 40),
		Haze = { Density = 0.45, Offset = 0, Color = c(70, 170, 160), Decay = c(16, 66, 64), Haze = 2.8, Glare = 0 },
		Grade = { Brightness = 0.07, Contrast = 0.09, Saturation = -0.12, Tint = c(206, 250, 240) },
		Air = {
			-- cold dust: pale sea-green specks that sink slowly from above head height
			{
				Name = "Dust", Texture = SOFT, Rate = 6.5, Lifetime = { 5, 7 }, Speed = { 0.3, 0.7 }, Spread = 25,
				Direction = Enum.NormalId.Bottom,
				Size = { { 0, 0 }, { 0.2, 0.4 }, { 1, 0.18 } },
				Transparency = { { 0, 1 }, { 0.2, 0.2 }, { 0.8, 0.45 }, { 1, 1 } },
				Color = { c(190, 255, 232), c(140, 236, 226) }, LightEmission = 0.9, Drag = 0.2,
				Accel = Vector3.new(0.1, -0.04, 0.08), Box = Vector3.new(70, 3, 70), Height = 9,
			},
		},
	},
}

function MapMood.For(theme)
	return MapMood.Themes[theme]
end

return MapMood
