local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(ReplicatedStorage.Shared.Art)
local images = ReplicatedStorage:WaitForChild("ArtImages")
local theme, sky, loading
local revision = 0

local function update()
	-- (a map whose mood wants no painting overhead, MapMood PlainSky: the engine's own sky behind that map's haze)
	local nextTheme = not Lighting:GetAttribute("PlainSky") and Lighting:GetAttribute("Theme") or nil
	if nextTheme ~= theme then
		theme = nextTheme
		revision += 1
		loading = false
		if sky then
			sky:Destroy()
			sky = nil
		end
	end
	if not theme or sky or loading then
		return
	end
	local prefix = "sky_" .. string.lower(theme) .. "_"
	local side, up, down = images:GetAttribute(prefix .. "side"), images:GetAttribute(prefix .. "up"), images:GetAttribute(prefix .. "down")
	-- (Magma has no "down" painting uploaded, so its sky never showed anywhere: the side painting stands in for the
	-- floor face, which the run camera never sees; map beauty 2026-12-09)
	if side and up and not down and (Art.Textures[prefix .. "down"] or "") == "" then
		down = side
	end
	if not side or not up or not down then
		return
	end
	loading = true
	local requested = revision
	print("MapSky: loading " .. tostring(side) .. " " .. tostring(up) .. " " .. tostring(down))
	task.spawn(function()
		local ready = true
		local ok = pcall(function()
			ContentProvider:PreloadAsync({ side, up, down }, function(id, status)
				if status ~= Enum.AssetFetchStatus.Success then
					warn("MapSky: " .. tostring(id) .. " " .. tostring(status))
				end
				ready = ready and status == Enum.AssetFetchStatus.Success
			end)
		end)
		-- (map beauty 2026-12-09: PreloadAsync answers Failure on the client for every image id given as a string, also
		-- for model paints that show fine on their meshes: measured with a paint probe. Refusing the sky on that left
		-- every map on the default blue sky. The preload only waits now; the sky goes up either way and its faces
		-- stream in like any texture)
		if requested ~= revision then
			return
		end
		if not ok or not ready then
			print("MapSky: preload not confirmed for " .. tostring(theme) .. ", sky set anyway")
		end
		print("MapSky: sky for " .. tostring(theme))
		sky = Instance.new("Sky")
		sky.Name = "MapSky"
		sky.SkyboxBk, sky.SkyboxFt, sky.SkyboxLf, sky.SkyboxRt = side, side, side, side
		sky.SkyboxUp, sky.SkyboxDn = up, down
		sky.CelestialBodiesShown = false
		sky.StarCount = 0
		sky.Parent = Lighting
	end)
end

Lighting:GetAttributeChangedSignal("Theme"):Connect(update)
Lighting:GetAttributeChangedSignal("PlainSky"):Connect(update)
images.AttributeChanged:Connect(function(name)
	if string.sub(name, 1, 4) == "sky_" then
		update()
	end
end)
update()
