-- Decal ids -> image ids (test/decal.project.json): Open Cloud uploads an image as a Decal, and the image inside it
-- is only reachable by loading the decal in a game. scripts/ground_upload.py fills in the list.
local InsertService = game:GetService("InsertService")
local DECALS = { "91347468455180", "92021353093994", "82514051371015", "83772600239248", "92851525659320", "70809797279192", "129608489333867", "93643318930315", "112720247898827", "121489595314346", "129559697388357", "130961541023393" }
for _, id in DECALS do
	local ok, model = pcall(InsertService.LoadAsset, InsertService, tonumber(id))
	local decal = ok and model:FindFirstChildWhichIsA("Decal", true)
	print("[DECAL]", id, decal and decal.Texture or ("FAILED " .. tostring(model)))
end
print("[DECAL] DONE")
