-- Made by scripts/map_kit_data.py from the built kit (art/models/mapkit). Do not edit by hand.
-- Boxes: each kit model's box in the piece's own space (X right, Y up, front at -Z), in studs.
-- Solid: what a hero bumps into (the pictures themselves never collide: an arch's rough hull would block the lane).
local MapKit = {}

MapKit.Boxes = {
	mapkit_arch_crystal = { Min = Vector3.new(-10.564, -0.201, -3.848), Max = Vector3.new(10.559, 16.37, 1.963) },
	mapkit_arch_forest = { Min = Vector3.new(-10.776, -0.232, -3.43), Max = Vector3.new(10.55, 15.882, 3.125) },
	mapkit_arch_magma = { Min = Vector3.new(-10.561, -0.208, -4.039), Max = Vector3.new(11.508, 15.875, 1.967) },
	mapkit_bridge_crystal = { Min = Vector3.new(-9.309, -0.132, -9.106), Max = Vector3.new(9.303, 5.21, 9.108) },
	mapkit_bridge_forest = { Min = Vector3.new(-9.427, -0, -9.356), Max = Vector3.new(9.3, 4.132, 9.223) },
	mapkit_bridge_magma = { Min = Vector3.new(-9.31, -0.137, -9.107), Max = Vector3.new(9.309, 5.66, 9.108) },
	mapkit_face_crystal = { Min = Vector3.new(-6.001, -1.512, -1.102), Max = Vector3.new(6, 6.727, 5.185) },
	mapkit_face_forest = { Min = Vector3.new(-5.99, -1.514, -1.257), Max = Vector3.new(6.011, 5.527, 5.186) },
	mapkit_face_magma = { Min = Vector3.new(-6.009, -1.494, -0.936), Max = Vector3.new(6.006, 5.17, 5.189) },
	mapkit_flags_crystal = { Min = Vector3.new(-2.006, -0, -1.402), Max = Vector3.new(1.958, 0.13, 1.415) },
	mapkit_flags_forest = { Min = Vector3.new(-1.927, -0, -1.42), Max = Vector3.new(1.916, 0.191, 1.46) },
	mapkit_flags_magma = { Min = Vector3.new(-1.88, -0, -1.438), Max = Vector3.new(1.859, 0.13, 1.457) },
	mapkit_furnace_magma = { Min = Vector3.new(-6.688, -0.191, -12.6), Max = Vector3.new(6.3, 15.975, 4.814) },
	mapkit_hoist_crystal = { Min = Vector3.new(-2.252, -0.067, -5.95), Max = Vector3.new(2.26, 8.697, 2.801) },
	mapkit_low_crystal = { Min = Vector3.new(-5.998, -0.123, -0.817), Max = Vector3.new(5.999, 4.545, 1.109) },
	mapkit_low_forest = { Min = Vector3.new(-6.797, -0.159, -2.52), Max = Vector3.new(6.347, 3.048, 1.436) },
	mapkit_low_magma = { Min = Vector3.new(-5.994, -0.122, -0.774), Max = Vector3.new(6, 2.632, 0.771) },
	mapkit_pad_crystal = { Min = Vector3.new(-3.393, -0.039, -3.724), Max = Vector3.new(3.544, 0.967, 3.532) },
	mapkit_pad_forest = { Min = Vector3.new(-3.465, -0.02, -3.577), Max = Vector3.new(3.457, 0.509, 3.498) },
	mapkit_pad_magma = { Min = Vector3.new(-3.485, -0.02, -3.339), Max = Vector3.new(3.415, 0.297, 3.362) },
	mapkit_pillar_crystal = { Min = Vector3.new(-3.713, -0.133, -2.282), Max = Vector3.new(1.723, 8.373, 2.245) },
	mapkit_pillar_forest = { Min = Vector3.new(-4.24, -0.133, -2.612), Max = Vector3.new(2.175, 7.374, 2.248) },
	mapkit_pillar_magma = { Min = Vector3.new(-3.713, -0.105, -2.84), Max = Vector3.new(1.579, 7.147, 1.575) },
	mapkit_set_crystal = { Min = Vector3.new(-3.75, -0.228, -1.924), Max = Vector3.new(3.75, 4.349, 1.73) },
	mapkit_set_forest = { Min = Vector3.new(-8.279, -0.353, -3.419), Max = Vector3.new(3.89, 9.004, 1.65) },
	mapkit_set_magma = { Min = Vector3.new(-1.84, -0, -1.865), Max = Vector3.new(1.841, 4.63, 1.813) },
	mapkit_stairs_crystal = { Min = Vector3.new(-4.475, -1.526, -4.225), Max = Vector3.new(3.31, 5.63, -0.502) },
	mapkit_stairs_forest = { Min = Vector3.new(-4.475, -1.523, -4.308), Max = Vector3.new(3.325, 5.961, -0.495) },
	mapkit_stairs_magma = { Min = Vector3.new(-4.475, -1.525, -4.225), Max = Vector3.new(3.31, 5.63, -0.506) },
	mapkit_tower_forest = { Min = Vector3.new(-8.978, -0.261, -7.517), Max = Vector3.new(6.457, 25.172, 7.834) },
	mapkit_wall_crystal = { Min = Vector3.new(-7.055, -0.193, -3.529), Max = Vector3.new(6.998, 7.079, 2.723) },
	mapkit_wall_forest = { Min = Vector3.new(-7.062, -0.243, -3.053), Max = Vector3.new(7.263, 6.254, 2.899) },
	mapkit_wall_magma = { Min = Vector3.new(-7.05, -0.194, -3.261), Max = Vector3.new(7.007, 5.908, 2.716) },
}

MapKit.Solid = {
	wall = { { Centre = Vector3.new(3.5, 2.4, 0), Size = Vector3.new(7, 4.8, 1.8) }, { Centre = Vector3.new(-3.5, 1.5, 0), Size = Vector3.new(7, 3, 1.8) } },
	low = { { Centre = Vector3.new(0, 1.2, 0), Size = Vector3.new(12, 2.4, 1.4) } },
	arch = { { Centre = Vector3.new(8.6, 4.5, 0), Size = Vector3.new(3.6, 9, 3.6) }, { Centre = Vector3.new(-8.6, 4.5, 0), Size = Vector3.new(3.6, 9, 3.6) } },
	pillar = { { Centre = Vector3.new(0, 3.4, 0), Size = Vector3.new(2.4, 6.8, 2.4) } },
	bridge = { { Centre = Vector3.new(0, 1.3, -8.1), Size = Vector3.new(17, 2.6, 1.5) }, { Centre = Vector3.new(0, 1.3, 8.1), Size = Vector3.new(17, 2.6, 1.5) } },
	set_forest = { { Centre = Vector3.new(2.6, 3.6, 0), Size = Vector3.new(2, 7.2, 1.5) }, { Centre = Vector3.new(-2.6, 3.6, 0), Size = Vector3.new(2, 7.2, 1.5) } },
	set_magma = { { Centre = Vector3.new(0, 2.2, 0), Size = Vector3.new(3.4, 4.4, 3.4) } },
	set_crystal = { { Centre = Vector3.new(0, 1.4, 0), Size = Vector3.new(4, 2.8, 2.8) } },
	face = { { Centre = Vector3.new(0, 1.55, 0), Size = Vector3.new(12, 6.1, 1.3) }, { Centre = Vector3.new(0, 4.87, 2.15), Size = Vector3.new(12, 0.55, 6.2) } },
	tower = { { Centre = Vector3.new(0, 9, 0), Size = Vector3.new(9.6, 18, 9.6) } },
	furnace = { { Centre = Vector3.new(0, 3.8, 0), Size = Vector3.new(12.4, 7.6, 9.4) } },
	hoist = { { Centre = Vector3.new(0, 4, 1.2), Size = Vector3.new(4, 8, 2.6) } },
}

return MapKit
