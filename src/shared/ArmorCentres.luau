-- Where the torso goes inside each armour model (art/tripo/armor_centre.py, Blender rays; do not edit).
-- Fractions of the model's box size, from the box middle, Roblox axes (x right, y up, z back):
-- centre = the barrel's middle (x, z) and the underside of its shoulders (y); bottom = its lowest point (y);
-- w, d = the narrowest inner width and depth of the barrel.
return {
	gear_chestplate = { centre = Vector3.new(0.000, 0.389, 0.032), bottom = -0.500, w = 0.452, d = 0.651, waist = 0.474, front = 0, back = 0 },
	gear_chestplate_cinderforge = { centre = Vector3.new(0.005, 0.420, 0.042), bottom = -0.500, w = 0.232, d = 0.416, waist = 0.520, front = 0, back = 0 },
	gear_chestplate_riftkeeper = { centre = Vector3.new(0.003, 0.404, -0.054), bottom = -0.500, w = 0.336, d = 0.465, waist = 0.289, front = 0, back = 0 },
	gear_chestplate_suncrest = { centre = Vector3.new(0.004, 0.420, -0.018), bottom = -0.500, w = 0.473, d = 0.715, waist = 0.550, front = 0, back = 0 },
	gear_mail = { centre = Vector3.new(-0.000, 0.384, 0.019), bottom = -0.500, w = 0.429, d = 0.602, waist = 0.525, front = 0, back = 0 },
	gear_mail_hearthwatch = { centre = Vector3.new(-0.031, 0.416, -0.050), bottom = -0.500, w = 0.311, d = 0.444, waist = 0.529, front = 0, back = 0 },
	gear_mail_moonstone = { centre = Vector3.new(0.021, 0.398, -0.012), bottom = -0.500, w = 0.349, d = 0.621, waist = 0.510, front = 0, back = 0 },
	gear_mail_rimewarden = { centre = Vector3.new(0.002, 0.408, -0.015), bottom = -0.500, w = 0.361, d = 0.538, waist = 0.491, front = 0, back = 0 },
	gear_tunic = { centre = Vector3.new(0.032, 0.331, -0.031), bottom = -0.500, w = 0.317, d = 0.436, waist = 0.411, front = 0, back = 0 },
	gear_tunic_brambleguard = { centre = Vector3.new(-0.024, 0.419, -0.014), bottom = -0.500, w = 0.433, d = 0.623, waist = 0.477, front = 0, back = 0 },
	gear_tunic_lanternwood = { centre = Vector3.new(0.024, 0.345, 0.017), bottom = -0.500, w = 0.352, d = 0.455, waist = 0.451, front = 0, back = 0 },
}
