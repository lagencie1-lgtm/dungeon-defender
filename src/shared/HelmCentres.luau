-- Where the head goes inside each headwear model (art/tripo/helm_centre.py, Blender rays; do not edit).
-- Fractions of the model's box size, from the box middle, Roblox axes (x right, y up, z back):
-- centre = the shell's middle (x, z) and its inner ceiling (y); w, d = the inner width and depth (0: open);
-- front, back = from the middle to the inner front and back wall (0: open).
return {
	gear_helm = { centre = Vector3.new(0.042, 0.196, -0.085), w = 0.714, d = 0.695, front = 0.348, back = 0.348 },
	gear_helm_cinderforge = { centre = Vector3.new(0.075, 0.227, -0.087), w = 0.635, d = 0.646, front = 0.323, back = 0.323 },
	gear_helm_hearthwatch = { centre = Vector3.new(-0.080, 0.287, -0.115), w = 0.676, d = 0.644, front = 0.322, back = 0.322 },
	gear_helm_riftkeeper = { centre = Vector3.new(-0.010, 0.265, 0.013), w = 0.565, d = 0.717, front = 0.358, back = 0.358 },
	gear_hood = { centre = Vector3.new(-0.004, 0.125, -0.020), w = 0.481, d = 0.000, front = 0.000, back = 0.249 },
	gear_hood_brambleguard = { centre = Vector3.new(-0.003, 0.394, -0.028), w = 0.354, d = 0.445, front = 0.223, back = 0.223 },
	gear_hood_lanternwood = { centre = Vector3.new(-0.029, 0.373, 0.030), w = 0.619, d = 0.000, front = 0.000, back = 0.279 },
	gear_crown = { centre = Vector3.new(0.008, -0.500, 0.000), w = 0.797, d = 0.731, front = 0.366, back = 0.366 },
	gear_crown_moonstone = { centre = Vector3.new(-0.000, -0.500, -0.111), w = 0.000, d = 0.000, front = 0.000, back = 0.535 },
	gear_crown_rimewarden = { centre = Vector3.new(0.000, -0.500, -0.005), w = 0.655, d = 0.000, front = 0.000, back = 0.431 },
	gear_crown_suncrest = { centre = Vector3.new(-0.000, -0.500, 0.054), w = 0.687, d = 0.000, front = 0.000, back = 0.323 },
}
