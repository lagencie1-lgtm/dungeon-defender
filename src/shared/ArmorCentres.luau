-- Where the torso goes inside each armour model (art/tripo/armor_centre.py, Blender rays; do not edit).
-- Fractions of the model's box size, from the box middle, Roblox axes (x right, y up, z back):
-- centre = the barrel's middle (x, z) and the underside of its shoulders (y); bottom = its lowest point (y);
-- w, d = the narrowest inner width and depth of the barrel.
return {
	gear_chestplate = { centre = Vector3.new(0.000, 0.389, 0.032), bottom = -0.500, w = 0.452, d = 0.651, waist = 0.474, front = 0, back = 0 },
	gear_chestplate_cinderforge = { centre = Vector3.new(0.000, 0.388, 0.040), bottom = -0.500, w = 0.318, d = 0.423, waist = 0.719, front = 0, back = 0 },
	gear_chestplate_riftkeeper = { centre = Vector3.new(-0.001, 0.451, -0.054), bottom = -0.500, w = 0.738, d = 0.628, waist = 0.532, front = 0, back = 0 },
	gear_chestplate_suncrest = { centre = Vector3.new(-0.000, 0.423, -0.018), bottom = -0.500, w = 0.706, d = 0.715, waist = 0.825, front = 0, back = 0 },
	gear_mail = { centre = Vector3.new(-0.001, 0.384, -0.001), bottom = -0.500, w = 0.425, d = 0.604, waist = 0.522, front = 0, back = 0 },
	gear_mail_hearthwatch = { centre = Vector3.new(-0.036, 0.421, -0.045), bottom = -0.500, w = 0.329, d = 0.415, waist = 0.691, front = 0, back = 0 },
	gear_mail_moonstone = { centre = Vector3.new(0.021, 0.409, -0.010), bottom = -0.500, w = 0.429, d = 0.615, waist = 0.621, front = 0, back = 0 },
	gear_mail_rimewarden = { centre = Vector3.new(-0.003, 0.424, -0.015), bottom = -0.500, w = 0.557, d = 0.542, waist = 0.756, front = 0, back = 0 },
	gear_tunic = { centre = Vector3.new(0.023, 0.331, -0.034), bottom = -0.500, w = 0.297, d = 0.412, waist = 0.412, front = 0, back = 0 },
	gear_tunic_brambleguard = { centre = Vector3.new(-0.023, 0.432, -0.019), bottom = -0.500, w = 0.585, d = 0.640, waist = 0.643, front = 0, back = 0 },
	gear_tunic_lanternwood = { centre = Vector3.new(-0.002, 0.429, 0.017), bottom = -0.500, w = 0.453, d = 0.458, waist = 0.598, front = 0, back = 0 },
}
