-- Where the torso goes inside each armour model (art/tripo/armor_centre.py, Blender rays; do not edit).
-- Fractions of the model's box size, from the box middle, Roblox axes (x right, y up, z back):
-- centre = the barrel's middle (x, z) and the underside of its shoulders (y); bottom = its lowest point (y);
-- w, d = the narrowest inner width and depth of the barrel.
return {
	gear_chestplate = { centre = Vector3.new(0.000, 0.389, 0.032), bottom = -0.500, w = 0.452, d = 0.651, waist = 0.474, front = 0, back = 0 },
	gear_chestplate_cinderforge = { centre = Vector3.new(-0.001, 0.388, 0.042), bottom = -0.500, w = 0.357, d = 0.417, waist = 0.778, front = 0, back = 0 },
	gear_chestplate_riftkeeper = { centre = Vector3.new(-0.001, 0.451, -0.054), bottom = -0.500, w = 0.738, d = 0.628, waist = 0.532, front = 0, back = 0 },
	gear_chestplate_suncrest = { centre = Vector3.new(-0.000, 0.423, -0.018), bottom = -0.500, w = 0.706, d = 0.715, waist = 0.825, front = 0, back = 0 },
	gear_mail = { centre = Vector3.new(-0.000, 0.384, 0.019), bottom = -0.500, w = 0.429, d = 0.602, waist = 0.525, front = 0, back = 0 },
	gear_mail_hearthwatch = { centre = Vector3.new(-0.011, 0.421, -0.050), bottom = -0.500, w = 0.406, d = 0.435, waist = 0.727, front = 0, back = 0 },
	gear_mail_moonstone = { centre = Vector3.new(0.027, 0.409, -0.012), bottom = -0.500, w = 0.450, d = 0.623, waist = 0.655, front = 0, back = 0 },
	gear_mail_rimewarden = { centre = Vector3.new(-0.003, 0.424, -0.015), bottom = -0.500, w = 0.557, d = 0.542, waist = 0.756, front = 0, back = 0 },
	gear_tunic = { centre = Vector3.new(0.032, 0.331, -0.031), bottom = -0.500, w = 0.317, d = 0.436, waist = 0.411, front = 0, back = 0 },
	gear_tunic_brambleguard = { centre = Vector3.new(-0.026, 0.432, -0.014), bottom = -0.500, w = 0.591, d = 0.614, waist = 0.652, front = 0, back = 0 },
	gear_tunic_lanternwood = { centre = Vector3.new(-0.004, 0.429, 0.017), bottom = -0.500, w = 0.471, d = 0.483, waist = 0.597, front = 0, back = 0 },
}
