-- Where the head goes inside each headwear model (art/tripo/helm_centre.py, Blender rays; do not edit).
-- Fractions of the model's box size, from the box middle, Roblox axes (x right, y up, z back):
-- centre = the shell's middle (x, z) and its inner ceiling (y); w, d = the inner width and depth (0: open);
-- front, back = from the middle to the inner front and back wall (0: open); rim = the lowest height its back and
-- side walls still stand (y).
return {
	gear_helm = { centre = Vector3.new(0.042, 0.101, -0.085), w = 0.714, d = 0.695, front = 0.348, back = 0.348, rim = -0.399 },
	gear_helm_cinderforge = { centre = Vector3.new(-0.008, 0.308, 0.022), w = 0.777, d = 0.772, front = 0.386, back = 0.386, rim = -0.500 },
	gear_helm_hearthwatch = { centre = Vector3.new(-0.080, 0.215, -0.115), w = 0.676, d = 0.644, front = 0.322, back = 0.322, rim = -0.265 },
	gear_helm_riftkeeper = { centre = Vector3.new(-0.001, 0.233, 0.027), w = 0.792, d = 0.758, front = 0.379, back = 0.379, rim = -0.417 },
	gear_hood = { centre = Vector3.new(-0.004, 0.125, -0.020), w = 0.481, d = 0.000, front = 0.000, back = 0.249, rim = -0.500 },
	gear_hood_brambleguard = { centre = Vector3.new(-0.003, 0.394, -0.028), w = 0.354, d = 0.445, front = 0.223, back = 0.223, rim = -0.500 },
	gear_hood_lanternwood = { centre = Vector3.new(-0.029, 0.373, 0.030), w = 0.619, d = 0.000, front = 0.000, back = 0.279, rim = -0.500 },
	gear_crown = { centre = Vector3.new(0.008, -0.500, 0.000), w = 0.797, d = 0.731, front = 0.366, back = 0.366, rim = -0.500 },
	gear_crown_moonstone = { centre = Vector3.new(-0.000, -0.500, 0.040), w = 0.725, d = 0.741, front = 0.370, back = 0.370, rim = -0.500 },
	gear_crown_rimewarden = { centre = Vector3.new(0.001, -0.500, 0.037), w = 0.918, d = 0.924, front = 0.462, back = 0.462, rim = -0.500 },
	gear_crown_suncrest = { centre = Vector3.new(0.002, -0.500, 0.011), w = 0.853, d = 0.941, front = 0.471, back = 0.471, rim = -0.500 },
}
