-- Where the head goes inside each headwear model (art/tripo/helm_centre.py, Blender rays; do not edit).
-- Fractions of the model's box size, from the box middle, Roblox axes (x right, y up, z back):
-- centre = the shell's middle (x, z) and its inner ceiling (y); w, d = the inner width and depth (0: open);
-- front, back = from the middle to the inner front and back wall (0: open).
return {
	gear_helm = { centre = Vector3.new(-0.043, 0.196, -0.087), w = 0.714, d = 0.695, front = 0.346, back = 0.349 },
	gear_helm_cinderforge = { centre = Vector3.new(-0.081, 0.226, -0.095), w = 0.635, d = 0.647, front = 0.316, back = 0.331 },
	gear_helm_hearthwatch = { centre = Vector3.new(-0.011, 0.267, 0.007), w = 0.613, d = 0.600, front = 0.410, back = 0.190 },
	gear_helm_riftkeeper = { centre = Vector3.new(-0.000, 0.265, 0.013), w = 0.564, d = 0.718, front = 0.360, back = 0.358 },
	gear_hood = { centre = Vector3.new(-0.015, 0.117, -0.020), w = 0.478, d = 0.000, front = 0.000, back = 0.249 },
	gear_hood_brambleguard = { centre = Vector3.new(-0.011, 0.389, -0.049), w = 0.394, d = 0.419, front = 0.016, back = 0.403 },
	gear_hood_lanternwood = { centre = Vector3.new(-0.010, 0.367, 0.030), w = 0.624, d = 0.000, front = 0.000, back = 0.270 },
	gear_crown = { centre = Vector3.new(-0.001, -0.500, -0.001), w = 0.797, d = 0.731, front = 0.364, back = 0.367 },
	gear_crown_moonstone = { centre = Vector3.new(0.000, -0.500, -0.111), w = 0.000, d = 0.000, front = 0.000, back = 0.535 },
	gear_crown_rimewarden = { centre = Vector3.new(0.000, -0.500, -0.005), w = 0.655, d = 0.000, front = 0.000, back = 0.431 },
	gear_crown_suncrest = { centre = Vector3.new(0.000, -0.500, 0.054), w = 0.687, d = 0.000, front = 0.000, back = 0.323 },
}
