"""writes what.json: what every piece is and how it is painted"""
import json, os
S = {
 "forest": "warm pale sandstone blocks, each stone with its own tone, a softly lit upper edge, one or two painted chips and a darker joint round it, no small bricks painted on a stone; moss as soft matte mid-green mats with a lighter upper side",
 "magma": "dark charcoal basalt blocks with a faint plum tone, each stone with its own value, a warm lighter upper edge and deep dark joints, a few broad fracture lines, a little orange light only right beside the glowing cracks or fire; cracks with a yellow core and orange-red edge",
 "crystal": "slate-violet cut stone blocks, each stone with its own tone, a light lavender upper edge, deep dark joints, one or two painted chips; crystals with clear light and dark facets in cyan and lilac, bright tips, deeper blue feet",
}
def k(piece, theme, what, more="", **o): return ("mapkit_%s_%s" % (piece, theme), [what, (more + "; " if more else "") + S[theme], o])
A = dict([
 k("wall","crystal","a ruined wall run in a crystal cave",span=1.12), k("wall","forest","a ruined wall run in a forest",span=1.12), k("wall","magma","a ruined wall run in a lava fortress",span=1.12),
 k("low","crystal","a low battlement wall in a crystal cave","raised cap stones clearly paler"), k("low","forest","a low battlement wall in a forest","raised cap stones a little paler"), k("low","magma","a low battlement wall in a lava fortress","raised cap stones clearly paler ash grey"),
 k("arch","crystal","a stone gate arch in a crystal cave","capitals and wedge stones clearly paler lavender than the piers"), k("arch","magma","a stone gate arch in a lava fortress","capitals paler, a glowing amber rune stone in the keystone"),
 k("bridge","crystal","a plank bridge deck with a stone parapet on each side","warm brown planks, each its own tone with broad grain and dark gaps"), k("bridge","magma","an iron plank bridge deck with a stone parapet on each side","broad ash grey deck plates with dark gaps and a few rivets, a fire in an iron cup on each corner post"),
 k("face","forest","a retaining wall with a rim of flagstones","flagstones on top paler with clear joints"), k("face","magma","a retaining wall with a rim of slabs","slabs on top clearly paler ash grey"), k("face","crystal","a retaining wall with a rim of flagstones","flagstones on top clearly paler lavender"),
 k("pillar","forest","a broken stone column with its fallen drum"), k("pillar","magma","a broken basalt column with its fallen drum"), k("pillar","crystal","a broken stone column with crystals and its fallen drum"),
 k("pad","forest","a round paved platform of fitted stones","light centre stone, sparse grass-green moss in the joints of the outer ring",elev=48), k("pad","magma","a round paved platform of fitted slabs in a lava fortress","cool ash grey tops, charcoal sides, thin ember-orange light deep in the joints",elev=48),
 k("flags","forest","five flat fitted flagstones of a footpath","crisp light rim on each stone, darker sides",elev=50),
 k("set","magma","a fire brazier: an iron bowl on three legs on a stepped stone foot","dark blue-black iron with a bright worn rim, charcoal lumps with orange glowing cracks between them, flames with a yellow heart and orange-red tips"),
 k("set","crystal","a wooden mine cart on rails, heaped with crystals","warm brown planks each with its own tone and broad grain, blue-grey iron straps, rails and wheels with bright worn edges and rivets, brass hubs"),
 k("set","forest","an ancient stone gateway with a fallen third stone","big standing stones with broad weathered planes"),
 k("stairs","forest","a flight of stone stairs with a side wall","treads clearly paler with a worn light front edge"), k("stairs","magma","a flight of basalt stairs with a side wall","treads clearly paler ash grey with a worn light front edge, a fire in an iron cup on the end post"), k("stairs","crystal","a flight of stone stairs with a side wall","treads clearly paler lavender with a worn light front edge"),
 k("hoist","crystal","a timber loading hoist of a crystal mine","warm mid-brown timber beams with broad lengthwise grain and lighter worn edges, blue-grey iron fittings, a tan twisted rope, a plank crate"),
 k("furnace","magma","a squat stone furnace with a glowing arched mouth, a round chimney and a slag trough","iron bands blue-black with rivets, the flat roof paler terracotta slabs, soot round the mouth and the chimney top, glowing molten slag with a yellow heart and orange-red rim"),
 k("tower","forest","a ruined stone keep tower with an old tree grown through it","brown roots with painted ridges climbing down the walls, a crown of soft leaf clusters grouped into broad warm light and cool deep green shadow masses",span=1.08),
])
WOOD="warm brown timber with broad lengthwise painted grain, each plank or post its own tone, light worn edges, dark seams"
STONE="warm pale stone blocks, each with its own tone, a softly lit upper edge and dark joints"
A.update({
 "keep_banner":["a hanging cloth banner on a wooden rod","clear royal-blue cloth with broad soft fold shadows and lighter fold tops, a clean polished gold hexagon crest and gold hem with crisp highlights, dark brown rod with gold knobs",{"elev":12}],
 "keep_barrel":["a wooden barrel","warm oak staves, each its own tone with sparse grain and dark seams, blue-grey iron hoops with a bright steel highlight and rivets, a plank lid let into a pale rim",{}],
 "keep_beacon":["a pale stone gate tower with a blue shingle roof and a violet crystal in its lantern top","large staggered pale cream stone blocks with clear soft joints on every wall, softly lit edges, deep blue banners with gold trim, royal blue roof shingles in overlapping rows, brown timber",{"elev":25,"span":1.08}],
 "keep_coal":["a low timber bunk heaped with coal and a shovel","blue-black angular coal with clear painted facets, pale cool grey upper facets and deep dark gaps, "+WOOD+", a bright steel shovel blade",{"span":1.2}],
 "keep_crate":["a wooden crate",WOOD+", corner posts and edge beams darker walnut with iron nails",{}],
 "keep_field_bush":["a leafy berry bush","overlapping broad leaves in soft clusters, warm yellow-green light from the top left, cool deep green shade between the clusters, glossy red berries",{}],
 "keep_field_mushrooms":["a group of toadstools","rich red and violet caps with bold cream spots and a soft light on top, cream undersides with fine gills in shade, ivory stems shading to warm tan at the foot, small grass-green tufts",{"elev":25}],
 "keep_flowerbed":["an oval stone-edged flower bed","chunky warm pale edge stones with lit upper edges, dark brown soil, mid-green leaf rosettes with light midribs, large five-petal flowers in pink, yellow and white with golden hearts",{"elev":40}],
 "keep_lantern":["a timber lamp post with a hanging iron lantern",WOOD+", dark iron frame with bright worn edges, warm amber glass glowing brightest in the middle, a stepped pale stone foot",{"elev":20,"span":1.1}],
 "keep_palisade":["a palisade wall of sharpened logs on a stone footing","upright logs, each its own warm brown tone with broad vertical grain and dark seams between them, pale freshly cut pointed tips, dark walnut rails, blue-grey iron bands with rivets, a footing of large pale stones with lit upper edges",{"elev":25}],
 "keep_pedestal":["a round stepped stone plinth with a gold band","large radial paving slabs with clear joints, a paler top, a darker lower step, a polished gold band with a crisp highlight",{"elev":42}],
 "keep_rack":["a timber weapon rack holding swords",WOOD+", bright cool steel blades with a clear bevel, brass guards, dark leather grips, iron caps and rivets",{"elev":20}],
 "keep_ring":["a flat ring of fitted stones laid in the ground","warm sandstone wedge stones, each its own tone with a soft light edge and dark narrow joints, carved pale key stones with a simple diamond",{"elev":55}],
 "keep_watchtower":["a stone watchtower with a timber lookout, a shingled roof and a pennant",STONE+", projecting pale corner stones, recessed dark arrow slits, "+WOOD+", golden-brown roof shingles in overlapping rows with lighter lower edges, a royal blue pennant",{"elev":25,"span":1.08}],
 "map_camp":["a goblin camp gate: two bundles of sharpened logs, a log lintel, a tattered banner and a campfire","bark-brown logs with broad vertical grooves, pale cut tips, tan twisted rope, a mossy green ragged cloth with a bold cream goblin skull emblem on both sides, grey fire stones, flames with a yellow heart and orange-red tips",{"elev":20}],
 "map_gate":["a demon gate of volcanic stone with curved horns and a fiery portal","large charcoal basalt blocks with a plum tone, lit warm upper edges and deep joints, smooth ivory horns shading to brown at the foot, iron spikes, the portal a swirling vortex of crimson, orange and gold, brightest at its rim, thin lava light in the band between the courses",{"elev":18}],
 "map_portal":["a round standing stone portal ring on a stepped platform","broad cool grey stone wedges, each its own tone, pale bevels and dark joints, big faceted glowing violet gems in dark sockets, a quieter darker platform of radial slabs",{"elev":20}],
 "map_rift":["a jagged stone arch round a violet magic rift","large slate-violet rock blocks with lavender upper edges and dark joints, cyan and lilac crystals with clear facets, the rift a swirling vortex: a deep dark violet centre, curved lavender and magenta bands and a thin bright rim",{"elev":15}],
 "crystal_cluster":["a cluster of big magic crystals growing out of a rock","broad violet facets with clear light and dark planes, slim cyan light on the edges, deep purple at the feet, bright tips, a slate-violet rock base with lavender upper edges",{"elev":25}],
 "map_magma_spires":["a group of basalt spires with glowing cracks","dark charcoal-plum rock with broad clear planes, crisp warm orange light only on the upper edges, a few thin bright lava cracks deep in the gaps with a yellow core, much darker lower parts",{"elev":25}],
 "map_magma_spires_b":["a leaning basalt spire with a glowing crack","dark charcoal-plum rock with broad clear planes, crisp warm orange light only on the upper edges, one bright branching lava crack with a yellow core, darker lower parts",{"elev":25}],
 "tree_dead":["a twisted dead tree","grey-brown bark with short irregular painted grooves that follow each fork and root, cool dark hollows, soft pale highlights on the upper sides, broken pale wood at the branch tips; no leaves",{"elev":15}],
 "tree_oak_b":["a broad fantasy oak tree","the crown as large soft leaf groups that run across the clumps, warm yellow-green light from the top left, cool blue-green shade underneath, no black gaps; warm brown bark whose grain follows the roots; moss at the foot",{"elev":22}],
 "tree_oak_c":["a tall fantasy oak tree","the crown as uneven soft leaf groups that run across the clumps and hide its tiers, one warm light from the top left, cool blue-green shade underneath, no black gaps; warm brown bark whose grain follows the roots; moss at the foot",{"elev":22}],
})
A["keep_barrel"][2]["span"]=1.5; A["keep_crate"][2]["span"]=1.75; A["map_gate"][2]["span"]=1.2; A["map_rift"][2]["span"]=1.2; A["map_camp"][2]["span"]=1.2; A["keep_palisade"][2]["span"]=1.2; A["keep_rack"][2]["span"]=1.25
for n,v in {"stairs_forest":1.3,"stairs_magma":1.3,"stairs_crystal":1.3,"hoist_crystal":1.2,"furnace_magma":1.25,"bridge_crystal":1.2,"bridge_magma":1.2,"face_forest":1.2,"face_magma":1.2,"face_crystal":1.2,"pillar_forest":1.15,"set_magma":1.25,"wall_crystal":1.12}.items():
    A["mapkit_"+n][2]["span"]=v
json.dump(A, open(os.path.join(os.path.dirname(os.path.abspath(__file__)),"what.json"),"w",encoding="utf-8"),indent=1)
print(len(A))
C={"brambleguard":"dark olive leather, bronze-gold trim, a pale gold oak leaf","cinderforge":"near-black iron plates, copper trim, a glowing orange ember diamond with a white stone",
"hearthwatch":"dark steel mail rings on the shell, deep red front plates, brass trim, a golden flame crest","lanternwood":"dark walnut leather shell, golden plates, bright gold trim, a warmly glowing little lantern",
"moonstone":"midnight-blue shell, mid-blue plates, clean silver trim, a silver crescent with a pale blue stone","riftkeeper":"dark plum shell, mid-violet plates, rose-gold trim, a bright violet faceted diamond",
"rimewarden":"royal blue shell, icy light blue plates, silver-white trim, a white snowflake","suncrest":"amber-brown shell, ivory white plates with cool soft shadows, rich gold trim, a golden sun with a pearl"}
N={"bracer":"a fantasy forearm guard","greave":"a fantasy shin guard with a knee plate","cuisse":"a fantasy thigh guard with a belt"}
G={}
for k in open(os.path.join(os.path.dirname(os.path.abspath(__file__)),"..","..","tools","gear_list.txt")).read().split():
    p=k.split("_"); s=p[-1]
    if p[1] in N: G[k]=[N[p[1]],C[s]+"; every plate edge with one crisp highlight and a soft shadow under it, broad calm surfaces, brown leather straps with a light worn edge, dark inside",{"elev":18,"span":1.45}]
W={"gear_staff":"a wizard staff with a faceted crystal in three gold claws|warm brown twisted wood with lengthwise grain, polished gold bands and claws, a pale blue and lavender crystal with clear light and dark facets",
"gear_staff_lanternwood":"a wizard staff with a faceted crystal in three gold claws|deep chestnut wood with lengthwise grain, warm polished gold, an ivory crystal with pale blue shadow facets",
"gear_staff_cinderforge":"a fire wizard staff with a pale crystal in three copper claws|charcoal black wood with thin glowing orange veins, polished copper-orange claws and bands, a pearl-grey crystal with cool shadow facets",
"gear_staff_hearthwatch":"a wizard staff with a glowing orb and two red cloth tails|dark red-brown wood, red leather wrap, polished brass, a luminous ivory orb with a cool blue-grey underside and one highlight, bright red cloth with soft folds",
"gear_staff_moonstone":"a moon wizard staff with a silver crescent and a pale crystal|midnight-blue shaft, clean silver bands, an ivory-silver crescent with a blue inlay and one crisp highlight, a pale blue crystal",
"gear_sword_long_moonstone":"a straight silver long sword|broad clean silver blade planes, a bright cutting edge, a blue-grey groove, polished silver guard, midnight-blue wrapped grip, a pale blue stone",
"gear_sword_great_hearthwatch":"a broad steel great sword|clean cool steel blade planes with a few broad soft reflections, a bright cutting edge, a darker groove, polished brass guard and pommel, deep red leather grip, an ivory stone",
"gear_sword_twin":"a curved single-edged short sword|clean cool steel, one bright cutting edge, a darker spine, polished gold guard, brown wrapped leather grip, a white stone",
"gear_sword_twin_hearthwatch":"a curved single-edged short sword|clean cool steel, one bright cutting edge, a darker spine, polished brass guard, deep red wrapped leather grip, an ivory stone",
"gear_wrench":"a big open-ended wrench weapon|cool gunmetal head with silver worn edges and broad bevels, brass collars, warm brown leather wrap, a white stone in a brass ring",
"gear_wrench_suncrest":"a big golden open-ended wrench weapon|polished rich gold head with broad highlights and amber shadows, a raised golden sun with a pearl, reddish brown leather wrap",
"gear_wrench_riftkeeper":"a violet crescent-headed wrench weapon|cool lilac metal with bright bevels and plum shadows, rose-gold collars, deep violet leather wrap, a glowing violet diamond"}
for k,v in W.items(): a,b=v.split("|"); G[k]=[a,b,{"elev":10,"az0":-15,"span":1.05}]
A.update(G)
json.dump(A, open(os.path.join(os.path.dirname(os.path.abspath(__file__)),"what.json"),"w",encoding="utf-8"),indent=1); print(len(A))
R={"tower_barricade_root":"a low wide log wall with two great roots and a round shield|warm brown logs with clean lengthwise grain, pale log ends with a few rings, dark iron bands, darker bark roots, a green wooden shield with a golden rim, fresh leaf-green clusters with cool shadows",
"tower_barricade_root_ancientrootwall":"a low wide red log wall with two ivory roots and a round golden shield|deep red lacquered logs and posts, golden bands, smooth ivory-white roots with soft grey-violet shadows, blush pink blossom clusters",
"tower_barricade_root_ironoakwall":"a low wide oak wall with two great roots and a bright golden shield|dark cool brown oak logs, bright yellow-gold bands and shield, chestnut roots clearly lighter than the logs, leaf-green clusters",
"tower_barricade_root_scrapworks":"a scrapyard barricade of rough planks with a striped metal plate and a big cog|rough brown planks with clean grain, a yellow and dark grey striped steel plate with small scratches, a dark steel cog with a bright copper hub, brown roots, iron bands",
"tower_storm_l1_scrapworks":"a squat scrapyard spark generator|dark steel base with light bolts, bright orange painted armour plates with worn steel edges, a violet lightning emblem, a cream ceramic insulator with glossy highlights, polished copper horns, a bright violet spark crystal",
"tower_frost_l1_winterheart":"a round frost tower with a big rose crystal|pale lilac stones with crisp light edges, golden bands, deep raspberry red cloth with one white snowflake, smooth white snow with pale blue shadows, a thick rose-violet crystal with clear light and dark facets",
"tower_ballista_l3_scrapworks":"a round scrapyard tower with two crossbows, one higher than the other|light brown planks, dark iron bands and cogs, copper plates, clean red and cream striped banners, dark iron bow limbs, red bolts with bright silver tips",
"keep_beacon":"a tall stone gate tower with a violet crystal under a blue shingle roof|warm sand-coloured stones with crisp light edges and soft joints, a golden keystone, dark timber posts, one whole roof of royal blue shingles, golden finial, blue banners with a golden diamond, a violet crystal with clear light and dark facets",
"map_magma_spires":"a group of tall six-sided basalt columns with lava at the foot|dark burgundy and brick red rock, broad flat planes, crisp orange light along the upper edges, a few thin bright orange lava cracks",
"map_magma_spires_b":"a tall leaning lava rock|dark burgundy and brick red rock with broad distinct planes on every side, crisp warm orange edges, one lava crack with a narrow yellow core",
"tree_dead":"a bare dead tree with a few thick crooked branches|grey-brown bark with short irregular grooves that follow the trunk, each branch and each root, lighter worn ridges, darker creases",
"tree_oak_b":"a broad oak tree|warm brown bark whose grain follows the trunk and roots, a full crown of grouped painted leaves, warm yellow-green on top, mid green at the sides, cool dark green below, leaf groups that run across the clumps",
"tree_oak_c":"a tall oak tree|warm brown bark whose grain follows the trunk and roots, a full crown of grouped painted leaves, warm yellow-green on top, mid green at the sides, cool dark green below, leaf groups that run across the clumps",
"raid_seal":"a standing stone sealed with a golden band|cool blue-grey rock with broad planes, a clean golden band with rivets all the way round, one pale blue lightning crack, large softly glowing pale blue runes on the front, back and both flanks",
"pet_starunicorn":"a cute white baby unicorn pet with a rainbow mane and tail|soft white fur with pale lilac shadows, mane and tail in broad clear ribbons of pink, peach, yellow, mint, sky blue and lilac all the way round the back too, big dark brown eyes with a white highlight, a golden horn with spiral grooves, golden hooves",
"gear_hood":"a fantasy ranger's cloth hood|warm golden-yellow cloth, broad amber fold shadows running from the crown to the neck, a narrow even lighter rim round the opening, dark brown lining inside",
"gear_hood_lanternwood":"a fantasy cloth hood|clean golden cloth, broad amber folds from the crown to the neck, a narrow bright gold rim, dark walnut brown lining inside, no grey anywhere",
"gear_tunic":"a fantasy ranger's tunic with a belt and a short cape|one consistent leaf green cloth with broad soft fold shadows running from the belt over skirt, sleeves and cape, an even gold trim, a brown leather belt with a gold buckle, a soft shadow under the cape",
"gear_bow":"a wooden recurve bow with one string|warm brown wood with clean lengthwise grain and a narrow light edge, polished gold fittings, brown leather grip, a thin pale string"}
O={"tower_barricade_root":{"elev":20,"span":1.2},"tower_storm_l1_scrapworks":{"elev":22},"tower_frost_l1_winterheart":{"elev":22},"tower_ballista_l3_scrapworks":{"elev":25,"span":1.2},"keep_beacon":{"elev":16,"span":1.1},
"map_magma_spires":{"elev":22,"span":1.2},"map_magma_spires_b":{"elev":18},"tree_dead":{"elev":12,"span":1.1},"tree_oak_b":{"elev":14,"span":1.15},"tree_oak_c":{"elev":14,"span":1.1},"raid_seal":{"elev":18,"span":1.2},"pet_starunicorn":{"elev":12,"span":1.15},
"gear_hood":{"elev":14,"span":1.25},"gear_hood_lanternwood":{"elev":14,"span":1.25},"gear_tunic":{"elev":12,"span":1.2},"gear_bow":{"elev":8,"az0":-15,"span":1.05}}
for k,v in R.items():
    a,b=v.split("|"); A[k]=[a,b,dict(O.get(k) or O["tower_barricade_root"])]
json.dump(A, open(os.path.join(os.path.dirname(os.path.abspath(__file__)),"what.json"),"w",encoding="utf-8"),indent=1); print(len(A))

# the second pass, after the first blind check
CR="two or three short thin lava cracks painted flat on the front stones, yellow core and orange-red edge, tapering at both ends"
for k in ("mapkit_pillar_magma","mapkit_low_magma","mapkit_face_magma"): A[k][1]=A[k][1].split("; cracks with")[0].replace(", a little orange light only right beside the glowing cracks or fire","")+"; "+CR
A["mapkit_flags_forest"][1]="cool grey-beige weathered stone (not orange), each stone clearly its own tone from light grey-beige to darker warm grey, a crisp light rim, two or three painted chips, one fine crack, a few broad soft brush patches, soft green moss creeping over some edges, dark sides"
A["tower_barricade_root_ancientrootwall"][1]="deep wine red wooden logs and posts with clear lengthwise grain and soft plum shadows, polished golden bands, smooth ivory-white roots with soft grey-violet shadows, blossom heads painted as many small petals in light, mid and deep pink, white-pink flowers with a golden middle"
A["raid_seal"][1]="cool blue-grey rock with broad planes, a clean golden band with rivets all the way round, one pale blue lightning crack, IMPORTANT: one large glowing pale blue rune also on the bare rock of the left side view and one on the right side view, as big as those on the front"
json.dump(A, open(os.path.join(os.path.dirname(os.path.abspath(__file__)),"what.json"),"w",encoding="utf-8"),indent=1)

# the third pass, after the full blind check
for k in list(A):
    if k.endswith("_forest"): A[k][1]=A[k][1].replace("moss as soft matte mid-green mats with a lighter upper side","moss cushions painted as many small leafy tufts, warm light green on top, deep green between the tufts and below")
A["mapkit_tower_forest"][1]+="; a full oak crown of grouped painted leaves, warm yellow-green on top, cool dark green below, no shine; round brown roots with lengthwise bark grain"
A["map_magma_spires"]=["a group of five six-sided basalt columns with broken rock at the foot","dark burgundy and brick red rock, broad distinct light and dark planes on every side, deep shadows between the columns, crisp orange light along the upper edges, a few thin bright lava cracks with a yellow core low in the seams",{"elev":22,"span":1.12}]
json.dump(A, open(os.path.join(os.path.dirname(os.path.abspath(__file__)),"what.json"),"w",encoding="utf-8"),indent=1)
