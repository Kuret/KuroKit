-- The maps of the inside of the dungeons and where on them each boss is: for the Dungeon Card.
-- Made by tools/make_dungeon_maps.py; do not edit by hand (bosses the journal does not place go in
-- tools/dungeon_pins.json); for game version 1.60.1.71309. The floors and the bosses' spots from the tables of
-- Mists of Pandaria Classic build 5.5.4.71317 and retail build 12.1.7.71319 (wago.tools); the pictures by their file
-- IDs in this client.
--   ns.DungeonMaps[instance map] = { key, floors = { { name, w, h (the picture, px), tw, th (a tile),
--       cols, rows, tiles = { file ID, ... row by row }, boxes = { { x0, y0, z0, x1, y1, z1, u0, v0,
--       u1, v1 }: a part of the world (x north, y west) and where on the floor it is drawn } } },
--       pins = { { floor, x, y (0..1), boss } } }
--   a floor of the game's minimap pictures (a dungeon it has no map of): { name, minimap = true,
--       region = { x0, y0, x1, y1 } (terrain tiles: x east, y south),
--       tiles = { [x * 64 + y] = file ID } }
--   a dungeon with layout = "art1": its floors are Santiago Reyes's maps (Atlas de Azeroth: Forever,
--       used whole as his terms ask; Media/Dungeons/NOTICE.md): { name, art = texture, w, h }; its pins
--       are on those maps; credit = the line shown with them
local _, ns = ...
ns.DungeonMaps = {
    [389] = { key = "ragefire-chasm", -- Ragefire Chasm
        floors = {
            { name = "Ragefire Chasm", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449736, 449740, 449741, 449742,
                    449743, 449744, 449745, 449746,
                    449747, 449737, 449738, 449739,
                },
                boxes = {
                    { -453, -286, -10000, 39.6, 452.9, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.5606, y = 0.3798, boss = "Oggleflint" },
            { floor = 1, x = 0.4098, y = 0.5771, boss = "Taragaman the Hungerer" },
            { floor = 1, x = 0.3298, y = 0.8453, boss = "Jergosh the Invoker" },
            { floor = 1, x = 0.4153, y = 0.8618, boss = "Bazzalan" },
        },
    },
    [3065] = { key = "the-hall-of-thanes", -- The Hall of Thanes
        layout = "art1", credit = "Map: Santiago Reyes, Atlas de Azeroth: Forever (sreyesmaps.com)",
        floors = {
            { name = "The Hall of Thanes", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\HallOfThanes" },
        },
        pins = {
            { floor = 1, x = 0.505, y = 0.669, boss = "Faldrim Anvilmar" },
            { floor = 1, x = 0.508, y = 0.512, boss = "Plunder" },
            { floor = 1, x = 0.717, y = 0.494, boss = "Infurnus" },
            { floor = 1, x = 0.507, y = 0.169, boss = "Durgen Dirgehammer" },
        },
    },
    [2999] = { key = "ruins-of-lordaeron", -- Ruins of Lordaeron
        layout = "art1", credit = "Map: Santiago Reyes, Atlas de Azeroth: Forever (sreyesmaps.com)",
        floors = {
            { name = "Ruins of Lordaeron", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\RuinsOfLordaeron" },
        },
        pins = {
            { floor = 1, x = 0.707, y = 0.369, boss = "Witherfang" },
            { floor = 1, x = 0.403, y = 0.522, boss = "The Abandoned" },
            { floor = 1, x = 0.477, y = 0.626, boss = "Rath'mael" },
            { floor = 1, x = 0.349, y = 0.378, boss = "Lordaeron Captain" },
            { floor = 1, x = 0.382, y = 0.666, boss = "Viktor the Vile" },
            { floor = 1, x = 0.407, y = 0.425, boss = "Bjork" },
        },
    },
    [36] = { key = "deadmines", -- Deadmines
        floors = {
            { name = "The Deadmines", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449591, 449595, 449596, 449597,
                    449598, 449599, 449600, 449601,
                    449602, 449592, 449593, 449594,
                },
                boxes = {
                    { -337.5, -796.6, -10000, 35.3, -237.4, 1e+06, 0, 0, 1, 1 },
                    { -337.5, -796.6, 27, 35.3, -237.4, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Ironclad Cove", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449603, 449607, 449608, 449609,
                    449610, 449611, 449612, 449613,
                    449614, 449604, 449605, 449606,
                },
                boxes = {
                    { -267.5, -1016.6, -10000, 65.3, -517.4, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.3653, y = 0.6123, boss = "Rhahk'Zor" },
            { floor = 1, x = 0.502, y = 0.8683, boss = "Sneed" },
            { floor = 2, x = 0.1248, y = 0.759, boss = "Gilnid" },
            { floor = 2, x = 0.5518, y = 0.2536, boss = "Mr. Smite" },
            { floor = 2, x = 0.6076, y = 0.3748, boss = "Captain Greenskin" },
            { floor = 2, x = 0.6076, y = 0.4489, boss = "Edwin VanCleef" },
            { floor = 2, x = 0.6763, y = 0.4017, boss = "Cookie" },
            { floor = 1, x = 0.527, y = 0.5054, boss = "Miner Johnson" },
            { floor = 1, x = 0.3798, y = 0.588, boss = "Defias Watchman" },
            { floor = 1, x = 0.4855, y = 0.9244, boss = "Sneed's Shredder" },
        },
    },
    [43] = { key = "wailing-caverns", -- Wailing Caverns
        floors = {
            { name = "Wailing Caverns", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448454, 448458, 448459, 448460,
                    448461, 448462, 448463, 448464,
                    448465, 448455, 448456, 448457,
                },
                boxes = {
                    { -410.1, -375.9, -10000, 214.2, 560.5, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.306, y = 0.4303, boss = "Lady Anacondra" },
            { floor = 1, x = 0.1913, y = 0.3955, boss = "Lord Pythas" },
            { floor = 1, x = 0.1667, y = 0.5676, boss = "Lord Cobrahn" },
            { floor = 1, x = 0.3852, y = 0.3607, boss = "Kresh" },
            { floor = 1, x = 0.623, y = 0.7439, boss = "Skum" },
            { floor = 1, x = 0.6161, y = 0.5389, boss = "Lord Serpentis" },
            { floor = 1, x = 0.5546, y = 0.4652, boss = "Verdan the Everliving" },
            { floor = 1, x = 0.3456, y = 0.1373, boss = "Mutanus the Devourer" },
            { floor = 1, x = 0.674, y = 0.373, boss = "Deviate Faerie Dragon" },
        },
    },
    [33] = { key = "shadowfang-keep", -- Shadowfang Keep
        floors = {
            { name = "The Courtyard", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448226, 448230, 448231, 448232,
                    448233, 448234, 448235, 448236,
                    448237, 448227, 448228, 448229,
                },
                boxes = {
                    { -319.9, 2003.8, -10000, -84.9, 2356.2, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Dining Hall", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448238, 448242, 448243, 448244,
                    448245, 448246, 448247, 448248,
                    448249, 448239, 448240, 448241,
                },
                boxes = {
                    { -303.2, 2147.6, -10000, -161.6, 2360, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "The Vacant Den", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448250, 448254, 448255, 448256,
                    448257, 448258, 448259, 448260,
                    448261, 448251, 448252, 448253,
                },
                boxes = {
                    { -193.2, 2103.8, -10000, -91.6, 2256.2, 1e+06, 0, 0, 1, 1 },
                    { -193.2, 2103.8, 100, -91.6, 2256.2, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Lower Observatory", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448262, 448266, 448267, 448268,
                    448269, 448270, 448271, 448272,
                    448273, 448263, 448264, 448265,
                },
                boxes = {
                    { -193.2, 2103.8, 127, -91.6, 2256.2, 1e+06, 0, 0, 1, 1 },
                    { -193.2, 2103.8, -10000, -91.6, 2256.2, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Upper Observatory", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448274, 448278, 448279, 448280,
                    448281, 448282, 448283, 448284,
                    448285, 448275, 448276, 448277,
                },
                boxes = {
                    { -193.2, 2103.8, -10000, -91.6, 2256.2, 1e+06, 0, 0, 1, 1 },
                    { -193.2, 2103.8, 137, -91.6, 2256.2, 1e+06, 0, 0, 1, 1 },
                    { -193.2, 2103.8, 136, -91.6, 2256.2, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Lord Godfrey's Chamber", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448286, 448290, 448291, 448292,
                    448293, 448294, 448295, 448296,
                    448297, 448287, 448288, 448289,
                },
                boxes = {
                    { -182.5, 2080.8, -10000, -50.3, 2279.2, 1e+06, 0, 0, 1, 1 },
                    { -182.5, 2080.8, 150, -50.3, 2279.2, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "The Wall Walk", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448298, 448302, 448303, 448304,
                    448305, 448306, 448307, 448308,
                    448309, 448299, 448300, 448301,
                },
                boxes = {
                    { -278.2, 2023.8, -10000, -96.6, 2296.2, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 2, x = 0.3044, y = 0.774, boss = "Baron Silverlaine" },
            { floor = 1, x = 0.2804, y = 0.5973, boss = "Commander Springvale" },
            { floor = 1, x = 0.6615, y = 0.7115, boss = "Rethilgore" },
            { floor = 2, x = 0.4802, y = 0.2895, boss = "Razorclaw the Butcher" },
            { floor = 7, x = 0.551, y = 0.7715, boss = "Odo the Blindwatcher" },
            { floor = 4, x = 0.5741, y = 0.4331, boss = "Fenrus the Devourer" },
            { floor = 5, x = 0.6181, y = 0.2864, boss = "Wolf Master Nandos" },
            { floor = 6, x = 0.6391, y = 0.2005, boss = "Archmage Arugal" },
        },
    },
    [48] = { key = "blackfathom-deeps", -- Blackfathom Deeps
        floors = {
            { name = "The Pool of Ask'Ar", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    447578, 447582, 447583, 447584,
                    447585, 447586, 447587, 447588,
                    447589, 447579, 447580, 447581,
                },
                boxes = {
                    { -677.1, -381.3, -10000, -87.7, 502.9, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Moonshrine Sanctum", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    447590, 447594, 447595, 447596,
                    447597, 447598, 447599, 447600,
                    447601, 447591, 447592, 447593,
                },
                boxes = {
                    { -927.1, -581.3, -10000, -337.7, 302.9, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "The Forgotten Pool", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    447602, 447606, 447607, 447608,
                    447609, 447610, 447611, 447612,
                    447613, 447603, 447604, 447605,
                },
                boxes = {
                    { -877.1, -281.3, -10000, -687.7, 2.9, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.3333, y = 0.6069, boss = "Ghamoo-ra" },
            { floor = 1, x = 0.1119, y = 0.3896, boss = "Lady Sarevess" },
            { floor = 1, x = 0.5433, y = 0.5642, boss = "Gelihast" },
            { floor = 3, x = 0.5866, y = 0.309, boss = "Old Serra'kis" },
            { floor = 2, x = 0.5239, y = 0.8082, boss = "Twilight Lord Kelris" },
            { floor = 2, x = 0.8552, y = 0.8642, boss = "Aku'mai" },
            { floor = 2, x = 0.42, y = 0.72, boss = "Baron Aquanis" },
            { floor = 2, x = 0.325, y = 0.7, boss = "Lorgus Jett" },
        },
    },
    [34] = { key = "stormwind-stockade", -- Stormwind Stockade
        floors = {
            { name = "The Stockade", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    455959, 455963, 455964, 455965,
                    455966, 455967, 455968, 455969,
                    455970, 455960, 455961, 455962,
                },
                boxes = {
                    { -31.5, -188.3, -10000, 220.6, 189.8, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.6921, y = 0.3094, boss = "Kam Deepfury" },
            { floor = 1, x = 0.7818, y = 0.4566, boss = "Hamhock" },
            { floor = 1, x = 0.8574, y = 0.5101, boss = "Bazil Thredd" },
            { floor = 1, x = 0.217, y = 0.263, boss = "Dextren Ward" },
            { floor = 1, x = 0.424, y = 0.464, boss = "Targorr the Dread" },
            { floor = 1, x = 0.325, y = 0.412, boss = "Bruegal Ironknuckle" },
        },
    },
    [2998] = { key = "excavation-site-wetlands", -- Excavation Site: Wetlands
        layout = "art1", credit = "Map: Santiago Reyes, Atlas de Azeroth: Forever (sreyesmaps.com)",
        floors = {
            { name = "Excavation Site", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\ExcavationSite" },
        },
        pins = {
            { floor = 1, x = 0.5, y = 0.394, boss = "Saltspine" },
            { floor = 1, x = 0.34, y = 0.47, boss = "Shadetooth" },
            { floor = 1, x = 0.341, y = 0.66, boss = "Relic Guardian" },
            { floor = 1, x = 0.081, y = 0.374, boss = "Highland Horror" },
        },
    },
    [2959] = { key = "city-of-dalaran", -- City of Dalaran
        layout = "art1", credit = "Map: Santiago Reyes, Atlas de Azeroth: Forever (sreyesmaps.com)",
        floors = {
            { name = "City of Dalaran", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\Dalaran1" },
            { name = "The Underbelly", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\Dalaran2" },
        },
        pins = {
            { floor = 1, x = 0.517, y = 0.859, boss = "Arcane Anomaly" },
            { floor = 1, x = 0.515, y = 0.581, boss = "Fel Ancient" },
            { floor = 1, x = 0.36, y = 0.833, boss = "Mana Devourer" },
            { floor = 1, x = 0.593, y = 0.431, boss = "Unstable Sentinel" },
            { floor = 1, x = 0.5, y = 0.248, boss = "Shade of the Archmage" },
            { floor = 2, x = 0.7, y = 0.174, boss = "Lyn the Ignored" },
            { floor = 2, x = 0.545, y = 0.51, boss = "Atrexis the Grave Knight" },
        },
    },
    [90] = { key = "gnomeregan", -- Gnomeregan
        floors = {
            { name = "The Hall of Gears", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449580, 449584, 449585, 449586,
                    449587, 449588, 449589, 449590,
                    449627, 449581, 449582, 449583,
                },
                boxes = {
                    { -694, -277.8, -10000, -180.9, 491.9, 1e+06, 0, 0, 1, 1 },
                    { -694, -277.8, -180, -180.9, 491.9, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "The Dormitory", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449628, 449632, 449633, 449634,
                    449635, 449636, 449637, 449638,
                    449639, 449629, 449630, 449631,
                },
                boxes = {
                    { -714, -77.8, -10000, -200.9, 691.9, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Launch Bay", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449640, 449644, 449645, 449646,
                    449647, 449648, 449649, 449650,
                    449651, 449641, 449642, 449643,
                },
                boxes = {
                    { -967.3, -127.8, -10000, -387.6, 741.9, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Tinkers' Court", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449652, 449656, 449657, 449658,
                    449659, 449660, 449661, 449662,
                    449663, 449653, 449654, 449655,
                },
                boxes = {
                    { -937.3, 73, -10000, -357.6, 942.7, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.7787, y = 0.6701, boss = "Grubbis" },
            { floor = 2, x = 0.7596, y = 0.4652, boss = "Viscous Fallout" },
            { floor = 2, x = 0.2432, y = 0.6844, boss = "Electrocutioner 6000" },
            { floor = 3, x = 0.4317, y = 0.8832, boss = "Crowd Pummeler 9-60" },
            { floor = 4, x = 0.3115, y = 0.3033, boss = "Mekgineer Thermaplugg" },
        },
    },
    [47] = { key = "razorfen-kraul", -- Razorfen Kraul
        floors = {
            { name = "Razorfen Kraul", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448106, 448110, 448111, 448112,
                    448113, 448114, 448115, 448116,
                    448117, 448107, 448108, 448109,
                },
                boxes = {
                    { 1858.7, 1322.5, -10000, 2349.6, 2058.9, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.873, y = 0.4221, boss = "Death Speaker Jargba" },
            { floor = 1, x = 0.8019, y = 0.5164, boss = "Aggem Thorncurse" },
            { floor = 1, x = 0.571, y = 0.3053, boss = "Overlord Ramtusk" },
            { floor = 1, x = 0.0806, y = 0.6885, boss = "Agathelos the Raging" },
            { floor = 1, x = 0.2172, y = 0.3135, boss = "Charlga Razorflank" },
            { floor = 1, x = 0.8723, y = 0.4108, boss = "Roogug" },
            { floor = 1, x = 0.5623, y = 0.2925, boss = "Razorfen Spearhide" },
            { floor = 1, x = 0.1096, y = 0.3031, boss = "Blind Hunter" },
            { floor = 1, x = 0.4938, y = 0.4706, boss = "Earthcaller Halmgar" },
        },
    },
    [189] = { key = "scarlet-monastery", -- Scarlet Monastery
        floors = {
            { name = "Graveyard", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449760, 449764, 449765, 449766,
                    449767, 449768, 449769, 449770,
                    449771, 449761, 449762, 449763,
                },
                boxes = {
                    { 1616.9, 948, -10000, 2030.2, 1568, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Library", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449772, 449776, 449777, 449778,
                    449779, 449780, 449781, 449782,
                    449783, 449773, 449774, 449775,
                },
                boxes = {
                    { 93.9, -482.5, -10000, 307.4, -162.3, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Armory", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449784, 449788, 449789, 449790,
                    449791, 449792, 449793, 449794,
                    449795, 449785, 449786, 449787,
                },
                boxes = {
                    { 1600.6, -562.4, -10000, 2009.1, 50.3, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Cathedral", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449796, 449800, 449801, 449802,
                    449803, 449804, 449805, 449806,
                    449807, 449797, 449798, 449799,
                },
                boxes = {
                    { 812.4, 1040.7, -10000, 1281.3, 1744, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.7155, y = 0.5896, boss = "Interrogator Vishas" },
            { floor = 1, x = 0.244, y = 0.5079, boss = "Bloodmage Thalnos" },
            { floor = 2, x = 0.3079, y = 0.8782, boss = "Houndmaster Loksey" },
            { floor = 2, x = 0.832, y = 0.7452, boss = "Arcanist Doan" },
            { floor = 3, x = 0.7865, y = 0.1077, boss = "Herod" },
            { floor = 4, x = 0.5541, y = 0.261, boss = "High Inquisitor Fairbanks" },
            { floor = 4, x = 0.4904, y = 0.1689, boss = "High Inquisitor Whitemane" },
            { floor = 4, x = 0.4914, y = 0.2717, boss = "Scarlet Commander Mograine" },
            { floor = 1, x = 0.276, y = 0.559, boss = "Fallen Champion" },
            { floor = 1, x = 0.433, y = 0.68, boss = "Ironspine" },
            { floor = 1, x = 0.258, y = 0.669, boss = "Azshir the Sleepless" },
        },
    },
    [2970] = { key = "the-drowned-city", -- The Drowned City
        layout = "art1", credit = "Map: Santiago Reyes, Atlas de Azeroth: Forever (sreyesmaps.com)",
        floors = {
            { name = "The Drowned City", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\DrownedCity1" },
            { name = "Atal'Byzal", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\DrownedCity2" },
        },
        pins = {
            { floor = 1, x = 0.697, y = 0.572, boss = "Zul'Alai" },
            { floor = 1, x = 0.514, y = 0.689, boss = "Var'Taka" },
            { floor = 1, x = 0.546, y = 0.344, boss = "Captain Dreadrise" },
            { floor = 1, x = 0.349, y = 0.536, boss = "Deathless Guardians" },
            { floor = 1, x = 0.618, y = 0.672, boss = "Primeval Elemental" },
            { floor = 1, x = 0.196, y = 0.539, boss = "Min'loth the Serpent" },
        },
    },
    [129] = { key = "razorfen-downs", -- Razorfen Downs
        floors = {
            { name = "Razorfen Downs", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448094, 448098, 448099, 448100,
                    448101, 448102, 448103, 448104,
                    448105, 448095, 448096, 448097,
                },
                boxes = {
                    { 2209.9, 570.9, -10000, 2682.6, 1279.9, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.5943, y = 0.3402, boss = "Tuten'kash" },
            { floor = 1, x = 0.8607, y = 0.4672, boss = "Mordresh Fire Eye" },
            { floor = 1, x = 0.3429, y = 0.668, boss = "Glutton" },
            { floor = 1, x = 0.4454, y = 0.6045, boss = "Amnennar the Coldbringer" },
            { floor = 1, x = 0.5295, y = 0.6723, boss = "Ragglesnout" },
            { floor = 1, x = 0.461, y = 0.23, boss = "Plaguemaw the Rotting" },
        },
    },
    [3039] = { key = "kroldok-stronghold", -- Krol'dok Stronghold
        layout = "art1", credit = "Map: Santiago Reyes, Atlas de Azeroth: Forever (sreyesmaps.com)",
        floors = {
            { name = "Krol'dok Stronghold", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\Kroldok" },
        },
        pins = {
            { floor = 1, x = 0.26, y = 0.769, boss = "Slavecrusher Grox" },
            { floor = 1, x = 0.411, y = 0.729, boss = "Twilight Commander Zarmok" },
            { floor = 1, x = 0.621, y = 0.527, boss = "Handler Ashka" },
            { floor = 1, x = 0.375, y = 0.571, boss = "Nar'gurk" },
            { floor = 1, x = 0.685, y = 0.204, boss = "Overseer Mugg" },
        },
    },
    [70] = { key = "uldaman", -- Uldaman
        floors = {
            { name = "Hall of the Keepers", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448430, 448434, 448435, 448436,
                    448437, 448438, 448439, 448440,
                    448441, 448431, 448432, 448433,
                },
                boxes = {
                    { -391.5, -248.5, -10000, 204.3, 645.1, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Khaz'Goroth's Seat", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448442, 448446, 448447, 448448,
                    448449, 448450, 448451, 448452,
                    448453, 448443, 448444, 448445,
                },
                boxes = {
                    { -57.8, 52.5, -10000, 270.6, 545.1, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.5342, y = 0.7254, boss = "Revelosh" },
            { floor = 1, x = 0.5847, y = 0.9201, boss = "The Lost Dwarves" },
            { floor = 1, x = 0.373, y = 0.7398, boss = "Ironaya" },
            { floor = 1, x = 0.2894, y = 0.5974, boss = "Obsidian Sentinel" },
            { floor = 1, x = 0.4754, y = 0.4406, boss = "Ancient Stone Keeper" },
            { floor = 1, x = 0.2678, y = 0.3279, boss = "Galgann Firehammer" },
            { floor = 1, x = 0.2199, y = 0.2561, boss = "Grimlok" },
            { floor = 2, x = 0.5533, y = 0.5041, boss = "Archaedas" },
            { floor = 1, x = 0.585, y = 0.921, boss = "Baelog" },
            { floor = 1, x = 0.585, y = 0.921, boss = "Eric \"The Swift\"" },
            { floor = 1, x = 0.585, y = 0.921, boss = "Olaf" },
        },
    },
    [209] = { key = "zulfarrak", -- Zul'Farrak
        floors = {
            { name = "Zul'Farrak", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449820, 449824, 449825, 449826,
                    449827, 449828, 449829, 449830,
                    449831, 449821, 449822, 449823,
                },
                boxes = {
                    { 1129.2, 241.7, -1e+06, 2052.1, 1625, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.3362, y = 0.4484, boss = "Hydromancer Velratha" },
            { floor = 1, x = 0.2809, y = 0.3828, boss = "Gahz'rilla" },
            { floor = 1, x = 0.6462, y = 0.2766, boss = "Antu'sul" },
            { floor = 1, x = 0.5314, y = 0.2623, boss = "Theka the Martyr" },
            { floor = 1, x = 0.4426, y = 0.1762, boss = "Witch Doctor Zum'rah" },
            { floor = 1, x = 0.4221, y = 0.3299, boss = "Chief Ukorz Sandscalp" },
            { floor = 1, x = 0.2964, y = 0.1742, boss = "Nekrum Gutchewer" },
            { floor = 1, x = 0.5376, y = 0.373, boss = "Zerillis" },
            { floor = 1, x = 0.2422, y = 0.1791, boss = "Sandfury Executioner" },
            { floor = 1, x = 0.294, y = 0.168, boss = "Shadowpriest Sezz'ziz" },
            { floor = 1, x = 0.327, y = 0.182, boss = "Dustwraith" },
            { floor = 1, x = 0.524, y = 0.428, boss = "Sandarr Dunereaver" },
        },
    },
    [349] = { key = "maraudon", -- Maraudon
        floors = {
            { name = "Caverns of Maraudon", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449676, 449680, 449681, 449682,
                    449683, 449684, 449685, 449686,
                    449687, 449677, 449678, 449679,
                },
                boxes = {
                    { 550, -827.5, -10000, 1200, 147.5, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Zaetar's Grave", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449688, 449692, 449693, 449694,
                    449695, 449696, 449697, 449698,
                    449699, 449689, 449690, 449691,
                },
                boxes = {
                    { -208.3, -1158.8, -10000, 883.3, 478.8, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.362, y = 0.0984, boss = "Noxxion" },
            { floor = 1, x = 0.1667, y = 0.3443, boss = "Razorlash" },
            { floor = 1, x = 0.5096, y = 0.5307, boss = "Tinkerer Gizlock" },
            { floor = 1, x = 0.3784, y = 0.7049, boss = "Lord Vyletongue" },
            { floor = 2, x = 0.2459, y = 0.1434, boss = "Celebras the Cursed" },
            { floor = 2, x = 0.4085, y = 0.4877, boss = "Landslide" },
            { floor = 2, x = 0.4139, y = 0.8176, boss = "Rotgrip" },
            { floor = 2, x = 0.2582, y = 0.7889, boss = "Princess Theradras" },
            { floor = 1, x = 0.243, y = 0.708, boss = "Meshlok the Harvester" },
        },
    },
    [2994] = { key = "alcaz-prison", -- Alcaz Prison
        layout = "art1", credit = "Map: Santiago Reyes, Atlas de Azeroth: Forever (sreyesmaps.com)",
        floors = {
            { name = "Main Unit", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\AlcazPrison1" },
            { name = "Maximum Security Unit", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\AlcazPrison2" },
        },
        pins = {
            { floor = 1, x = 0.642, y = 0.338, boss = "Overseer Wrex" },
            { floor = 1, x = 0.355, y = 0.714, boss = "Tidemistress Ca'zass" },
            { floor = 1, x = 0.247, y = 0.173, boss = "The Questioner" },
            { floor = 2, x = 0.39, y = 0.715, boss = "Katerina the Cleaner" },
            { floor = 2, x = 0.661, y = 0.714, boss = "Blazeroar" },
        },
    },
    [109] = { key = "sunken-temple", -- Sunken Temple
        floors = {
            { name = "The Temple of Atal'Hakkar", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    452514, 452518, 452519, 452520,
                    452521, 452522, 452523, 452524,
                    452525, 452515, 452516, 452517,
                },
                boxes = {
                    { -718.5, -252.3, -10000, -255.2, 442.8, 1e+06, 0, 0, 1, 1 },
                    { -718.5, -252.3, -1e+06, -255.2, 442.8, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.2432, y = 0.459, boss = "Avatar of Hakkar" },
            { floor = 1, x = 0.7609, y = 0.459, boss = "Jammal'an the Prophet" },
            { floor = 1, x = 0.6708, y = 0.877, boss = "Shade of Eranikus" },
            { floor = 1, x = 0.4477, y = 0.8515, boss = "Hazzas" },
            { floor = 1, x = 0.4614, y = 0.8446, boss = "Morphaz" },
            { floor = 1, x = 0.6402, y = 0.4585, boss = "Spawn of Hakkar" },
            { floor = 1, x = 0.7669, y = 0.3609, boss = "Ogom the Wretched" },
            { floor = 1, x = 0.499, y = 0.455, boss = "Atal'alarion" },
            { floor = 1, x = 0.472, y = 0.419, boss = "Dreamscythe" },
            { floor = 1, x = 0.526, y = 0.419, boss = "Weaver" },
        },
    },
    [230] = { key = "blackrock-depths", -- Blackrock Depths
        floors = {
            { name = "Detention Block", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    447638, 447642, 447643, 447644,
                    447645, 447646, 447647, 447648,
                    447649, 447639, 447640, 447641,
                },
                boxes = {
                    { 248.6, -884.7, -10000, 1186.7, 522.3, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Shadowforge City", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    447650, 447654, 447655, 447656,
                    447657, 447658, 447659, 447660,
                    447661, 447651, 447652, 447653,
                },
                boxes = {
                    { 495.3, -934.7, -10000, 1500, 572.3, 1e+06, 0, 0, 1, 1 },
                    { 495.3, -934.7, -38, 1500, 572.3, 1e+06, 0, 0, 1, 1 },
                    { 495.3, -934.7, -43, 1500, 572.3, 1e+06, 0, 0, 1, 1 },
                    { 495.3, -934.7, -49, 1500, 572.3, 1e+06, 0, 0, 1, 1 },
                    { 495.3, -934.7, -55, 1500, 572.3, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.474, y = 0.9221, boss = "High Interrogator Gerstahn" },
            { floor = 1, x = 0.556, y = 0.6701, boss = "Lord Roccor" },
            { floor = 1, x = 0.535, y = 0.5735, boss = "Houndmaster Grebmar" },
            { floor = 1, x = 0.4978, y = 0.6458, boss = "Ring of Law" },
            { floor = 2, x = 0.5492, y = 0.9488, boss = "Pyromancer Loregrain" },
            { floor = 1, x = 0.5642, y = 0.3115, boss = "Lord Incendius" },
            { floor = 2, x = 0.6025, y = 0.6598, boss = "Warder Stilgiss" },
            { floor = 1, x = 0.6352, y = 0.2111, boss = "Fineous Darkvire" },
            { floor = 1, x = 0.2514, y = 0.5348, boss = "Bael'Gar" },
            { floor = 2, x = 0.3634, y = 0.8238, boss = "General Angerforge" },
            { floor = 2, x = 0.3648, y = 0.6516, boss = "Golem Lord Argelmach" },
            { floor = 2, x = 0.5057, y = 0.7048, boss = "Hurley Blackbreath" },
            { floor = 2, x = 0.4582, y = 0.5647, boss = "Phalanx" },
            { floor = 2, x = 0.5255, y = 0.6254, boss = "Ribbly Screwspigot" },
            { floor = 2, x = 0.4772, y = 0.6571, boss = "Plugger Spazzring" },
            { floor = 2, x = 0.5383, y = 0.4857, boss = "Ambassador Flamelash" },
            { floor = 2, x = 0.5383, y = 0.248, boss = "The Seven" },
            { floor = 2, x = 0.7964, y = 0.1189, boss = "Magmus" },
            { floor = 2, x = 0.9098, y = 0.1189, boss = "Emperor Dagran Thaurissan" },
        },
    },
    [429] = { key = "dire-maul", -- Dire Maul
        floors = {
            { name = "Gordok Commons", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449508, 449512, 449513, 449514,
                    449515, 449516, 449517, 449518,
                    449519, 449509, 449510, 449511,
                },
                boxes = {
                    { 200, -387.5, -10000, 1050, 887.5, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Capital Gardens", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449520, 449524, 449525, 449526,
                    449527, 449528, 449529, 449530,
                    449531, 449521, 449522, 449523,
                },
                boxes = {
                    { -150, 125, -10000, 200, 650, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Court of the Highborne", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449532, 449536, 449537, 449538,
                    449539, 449540, 449541, 449542,
                    449543, 449533, 449534, 449535,
                },
                boxes = {
                    { -150, 231.2, -10000, 175, 718.8, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Prison of Immol'Thar", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449544, 449548, 449549, 449550,
                    449551, 449552, 449553, 449554,
                    449555, 449545, 449546, 449547,
                },
                boxes = {
                    { -250, 325, -10000, 250, 1075, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Warpwood Quarter", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449556, 449560, 449561, 449562,
                    449563, 449564, 449565, 449566,
                    449567, 449557, 449558, 449559,
                },
                boxes = {
                    { -281.7, -900, -10000, 251.7, -100, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "The Shrine of Eldretharr", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449568, 449572, 449573, 449574,
                    449575, 449576, 449577, 449578,
                    449579, 449569, 449570, 449571,
                },
                boxes = {
                    { -200, -862.5, -10000, 450, 112.5, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Dire Maul", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    450146, 450150, 450151, 450152,
                    450153, 450154, 450155, 450156,
                    450157, 450147, 450148, 450149,
                },
                boxes = {
                    { 0, 0, -1e+06, 0, 0, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 6, x = 0.5751, y = 0.7439, boss = "Zevrim Thornhoof" },
            { floor = 6, x = 0.5369, y = 0.7152, boss = "Hydrospawn" },
            { floor = 5, x = 0.4385, y = 0.4816, boss = "Lethtendris" },
            { floor = 6, x = 0.5669, y = 0.2889, boss = "Alzzin the Wildshaper" },
            { floor = 2, x = 0.3361, y = 0.5369, boss = "Tendris Warpwood" },
            { floor = 2, x = 0.2036, y = 0.7766, boss = "Illyanna Ravenoak" },
            { floor = 3, x = 0.3388, y = 0.4508, boss = "Magister Kalendris" },
            { floor = 4, x = 0.3497, y = 0.5758, boss = "Immol'thar" },
            { floor = 4, x = 0.623, y = 0.2316, boss = "Prince Tortheldrin" },
            { floor = 1, x = 0.6954, y = 0.7602, boss = "Guard Mol'dar" },
            { floor = 1, x = 0.612, y = 0.6926, boss = "Stomper Kreeg" },
            { floor = 1, x = 0.4945, y = 0.7807, boss = "Guard Fengus" },
            { floor = 1, x = 0.2664, y = 0.5717, boss = "Guard Slip'kik" },
            { floor = 1, x = 0.3183, y = 0.5061, boss = "Captain Kromcrush" },
            { floor = 1, x = 0.3195, y = 0.3037, boss = "Cho'Rush the Observer" },
            { floor = 1, x = 0.3195, y = 0.2295, boss = "King Gordok" },
            { floor = 4, x = 0.306, y = 0.652, boss = "Lord Hel'nurath" },
        },
    },
    [2974] = { key = "blackmaw-hold", -- Blackmaw Hold
        layout = "art1", credit = "Map: Santiago Reyes, Atlas de Azeroth: Forever (sreyesmaps.com)",
        floors = {
            { name = "Blackmaw Grove", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\BlackmawHold1" },
            { name = "Festering Grotto", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\BlackmawHold2" },
            { name = "Depths of the Fallen Grove", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\BlackmawHold3" },
            { name = "Depths of the Elders", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\BlackmawHold4" },
            { name = "Depths of the Burrow", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\BlackmawHold5" },
            { name = "Depths of Forbidden Magic", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\BlackmawHold6" },
        },
        pins = {
            { floor = 1, x = 0.424, y = 0.7, boss = "Impaan the Imprisoner" },
            { floor = 1, x = 0.589, y = 0.842, boss = "Moontouched Wanderer" },
            { floor = 1, x = 0.711, y = 0.773, boss = "Bonesnout the Unbroken" },
            { floor = 2, x = 0.715, y = 0.269, boss = "Withermaw" },
            { floor = 3, x = 0.585, y = 0.35, boss = "Unbound Spirit" },
            { floor = 4, x = 0.447, y = 0.363, boss = "Elder Shaman Bloodmane" },
            { floor = 5, x = 0.558, y = 0.347, boss = "Blackmaw Behemoth" },
            { floor = 6, x = 0.638, y = 0.586, boss = "Varrox Bleakhoof" },
        },
    },
    [229] = { key = "blackrock-spire", -- Blackrock Spire
        floors = {
            { name = "Tazz'Alor", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    447662, 447666, 447667, 447668,
                    447669, 447670, 447671, 447672,
                    447673, 447663, 447664, 447665,
                },
                boxes = {
                    { -286.8, -876.3, -10000, 304.4, 10.6, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Skitterweb Tunnels", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    447674, 447678, 447679, 447680,
                    447681, 447682, 447683, 447684,
                    447685, 447675, 447676, 447677,
                },
                boxes = {
                    { -286.8, -876.3, 10, 304.4, 10.6, 1e+06, 0, 0, 1, 1 },
                    { -286.8, -876.3, -10000, 304.4, 10.6, 1e+06, 0, 0, 1, 1 },
                    { -286.8, -876.3, 8, 304.4, 10.6, 1e+06, 0, 0, 1, 1 },
                    { -286.8, -876.3, -6, 304.4, 10.6, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Hordemar City", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    447686, 447690, 447691, 447692,
                    447693, 447694, 447695, 447696,
                    447697, 447687, 447688, 447689,
                },
                boxes = {
                    { -286.8, -876.3, -10000, 304.4, 10.6, 1e+06, 0, 0, 1, 1 },
                    { -286.8, -876.3, 20, 304.4, 10.6, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Hall of Blackhand", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    447698, 447702, 447703, 447704,
                    447705, 447706, 447707, 447708,
                    447709, 447699, 447700, 447701,
                },
                boxes = {
                    { -286.8, -876.3, -10000, 304.4, 10.6, 1e+06, 0, 0, 1, 1 },
                    { -286.8, -876.3, 44, 304.4, 10.6, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Halycon's Lair", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    447710, 447714, 447715, 447716,
                    447717, 447718, 447719, 447720,
                    447721, 447711, 447712, 447713,
                },
                boxes = {
                    { -286.8, -876.3, -10000, 304.4, 10.6, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Chamber of Battle", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    447722, 447726, 447727, 447728,
                    447729, 447730, 447731, 447732,
                    447733, 447723, 447724, 447725,
                },
                boxes = {
                    { -286.8, -876.3, -10000, 304.4, 10.6, 1e+06, 0, 0, 1, 1 },
                    { -286.8, -876.3, 77, 304.4, 10.6, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 3, x = 0.3866, y = 0.5902, boss = "Highlord Omokk" },
            { floor = 2, x = 0.5533, y = 0.6926, boss = "Shadow Hunter Vosh'gajin" },
            { floor = 1, x = 0.5246, y = 0.5451, boss = "War Master Voone" },
            { floor = 2, x = 0.6207, y = 0.7414, boss = "Mother Smolderweb" },
            { floor = 4, x = 0.4549, y = 0.5574, boss = "Urok Doomhowl" },
            { floor = 5, x = 0.5396, y = 0.8443, boss = "Quartermaster Zigris" },
            { floor = 5, x = 0.3798, y = 0.8402, boss = "Halycon" },
            { floor = 5, x = 0.3948, y = 0.793, boss = "Gizrul the Slavener" },
            { floor = 6, x = 0.5751, y = 0.6004, boss = "Overlord Wyrmthalak" },
            { floor = 6, x = 0.3033, y = 0.2664, boss = "Pyroguard Emberseer" },
            { floor = 6, x = 0.3661, y = 0.3811, boss = "Solakar Flamewreath" },
        },
    },
    [289] = { key = "scholomance", -- Scholomance
        floors = {
            { name = "The Reliquary", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448178, 448182, 448183, 448184,
                    448185, 448186, 448187, 448188,
                    448189, 448179, 448180, 448181,
                },
                boxes = {
                    { 104.3, -68.6, -10000, 317.7, 251.4, 1e+06, 0, 0, 1, 1 },
                    { 104.3, -68.6, 127, 317.7, 251.4, 1e+06, 0, 0, 1, 1 },
                    { 104.3, -68.6, 110, 317.7, 251.4, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Chamber of Summoning", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448190, 448194, 448195, 448196,
                    448197, 448198, 448199, 448200,
                    448201, 448191, 448192, 448193,
                },
                boxes = {
                    { 44.3, -128.6, -10000, 337.7, 311.4, 1e+06, 0, 0, 1, 1 },
                    { 44.3, -128.6, 104, 337.7, 311.4, 1e+06, 0, 0, 1, 1 },
                    { 44.3, -128.6, 95, 337.7, 311.4, 1e+06, 0, 0, 1, 1 },
                    { 44.3, -128.6, 90, 337.7, 311.4, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "The Upper Study", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448202, 448206, 448207, 448208,
                    448209, 448210, 448211, 448212,
                    448213, 448203, 448204, 448205,
                },
                boxes = {
                    { 34.3, -113.6, -10000, 307.7, 296.4, 1e+06, 0, 0, 1, 1 },
                    { 34.3, -113.6, 87, 307.7, 296.4, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Headmaster's Study", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448214, 448218, 448219, 448220,
                    448221, 448222, 448223, 448224,
                    448225, 448215, 448216, 448217,
                },
                boxes = {
                    { -66.3, -174.1, -10000, 287.7, 356.9, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.651, y = 0.602, boss = "Kirtonos" },
            { floor = 2, x = 0.604, y = 0.177, boss = "Jandice Barov" },
            { floor = 2, x = 0.483, y = 0.262, boss = "Rattlegore" },
            { floor = 3, x = 0.191, y = 0.316, boss = "Instructor Malicia" },
            { floor = 3, x = 0.503, y = 0.748, boss = "Doctor Theolen Krastinov" },
            { floor = 3, x = 0.81, y = 0.32, boss = "Lorekeeper Polkelt" },
            { floor = 4, x = 0.237, y = 0.322, boss = "The Ravenian" },
            { floor = 4, x = 0.506, y = 0.823, boss = "Lord Alexei Barov" },
            { floor = 4, x = 0.822, y = 0.322, boss = "Lady Illucia Barov" },
            { floor = 4, x = 0.502, y = 0.331, boss = "Darkmaster Gandling" },
        },
    },
    [329] = { key = "stratholme", -- Stratholme
        floors = {
            { name = "Crusader's Square", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448322, 448326, 448327, 448328,
                    448329, 448330, 448331, 448332,
                    448333, 448323, 448324, 448325,
                },
                boxes = {
                    { 3339, -3617.7, -10000, 3809.4, -2912, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "The Gauntlet", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448334, 448338, 448339, 448340,
                    448341, 448342, 448343, 448344,
                    448345, 448335, 448336, 448337,
                },
                boxes = {
                    { 3499, -3967.7, -10000, 4169.5, -2962, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.6052, y = 0.3135, boss = "Hearthsinger Forresten" },
            { floor = 1, x = 0.5, y = 0.1783, boss = "Timmy the Cruel" },
            { floor = 1, x = 0.2049, y = 0.8217, boss = "Balnazzar" },
            { floor = 1, x = 0.735, y = 0.2049, boss = "The Unforgiven" },
            { floor = 2, x = 0.7459, y = 0.4693, boss = "Baroness Anastari" },
            { floor = 2, x = 0.5724, y = 0.4611, boss = "Nerub'enkan" },
            { floor = 2, x = 0.6749, y = 0.2275, boss = "Maleki the Pallid" },
            { floor = 2, x = 0.5669, y = 0.1619, boss = "Magistrate Barthilas" },
            { floor = 2, x = 0.4563, y = 0.1988, boss = "Ramstein the Gorger" },
            { floor = 1, x = 0.5581, y = 0.6841, boss = "Postmaster Malown" },
            { floor = 1, x = 0.2993, y = 0.408, boss = "Malor the Zealous" },
            { floor = 1, x = 0.0428, y = 0.51, boss = "Cannon Master Willey" },
            { floor = 1, x = 0.2723, y = 0.75, boss = "Archivist Galford" },
            { floor = 2, x = 0.3866, y = 0.2008, boss = "Baron Rivendare" },
            { floor = 2, x = 0.6493, y = 0.4886, boss = "Stonespine" },
            { floor = 1, x = 0.5403, y = 0.7098, boss = "Stratholme Courier" },
            { floor = 1, x = 0.805, y = 0.1618, boss = "Balzaphon" },
            { floor = 1, x = 0.558, y = 0.684, boss = "Ezra Grimm" },
            { floor = 1, x = 0.127, y = 0.483, boss = "Crimson Hammersmith" },
            { floor = 1, x = 0.574, y = 0.652, boss = "Skul" },
        },
    },
    [531] = { key = "ahnqiraj-temple", -- Ahn'Qiraj Temple
        floors = {
            { name = "The Hive Undergrounds", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    450110, 450114, 450115, 450116,
                    450117, 450118, 450119, 450120,
                    450121, 450111, 450112, 450113,
                },
                boxes = {
                    { -9511, 138.1, -10000, -7659.3, 2915.6, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "The Temple Gates", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    450122, 450126, 450127, 450128,
                    450129, 450130, 450131, 450132,
                    450133, 450123, 450124, 450125,
                },
                boxes = {
                    { -8703.5, 1538.1, -10000, -8051.8, 2515.6, 1e+06, 0, 0, 1, 1 },
                    { -8703.5, 1538.1, 0, -8051.8, 2515.6, 0, 0, 0, 1, 1 },
                } },
            { name = "Vault of C'Thun", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    450134, 450138, 450139, 450140,
                    450141, 450142, 450143, 450144,
                    450145, 450135, 450136, 450137,
                },
                boxes = {
                    { -8720.2, 1738.1, -10000, -8335.1, 2315.6, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 2, x = 0.4579, y = 0.522, boss = "The Prophet Skeram" },
            { floor = 1, x = 0.2845, y = 0.4974, boss = "Silithid Royalty" },
            { floor = 1, x = 0.4456, y = 0.3359, boss = "Battleguard Sartura" },
            { floor = 1, x = 0.623, y = 0.219, boss = "Fankriss the Unyielding" },
            { floor = 1, x = 0.7215, y = 0.179, boss = "Viscidus" },
            { floor = 1, x = 0.4353, y = 0.5036, boss = "Princess Huhuran" },
            { floor = 1, x = 0.6066, y = 0.6974, boss = "Twin Emperors" },
            { floor = 1, x = 0.302, y = 0.819, boss = "Ouro" },
            { floor = 3, x = 0.5707, y = 0.6251, boss = "C'thun" },
        },
    },
    [469] = { key = "blackwing-lair", -- Blackwing Lair
        floors = {
            { name = "Dragonmaw Garrison", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    447770, 447774, 447775, 447776,
                    447777, 447778, 447779, 447780,
                    447781, 447771, 447772, 447773,
                },
                boxes = {
                    { -7727.1, -1344.1, -10000, -7394.1, -844.6, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Halls of Strife", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    447782, 447786, 447787, 447788,
                    447789, 447790, 447791, 447792,
                    447793, 447783, 447784, 447785,
                },
                boxes = {
                    { -7777.1, -1379.1, 420, -7344.1, -729.6, 1e+06, 0, 0, 1, 1 },
                    { -7777.1, -1379.1, -10000, -7344.1, -729.6, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Crimson Laboratories", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    447794, 447798, 447799, 447800,
                    447801, 447802, 447803, 447804,
                    447805, 447795, 447796, 447797,
                },
                boxes = {
                    { -7757.1, -1369.1, 445, -7324.1, -719.6, 1e+06, 0, 0, 1, 1 },
                    { -7757.1, -1369.1, -10000, -7324.1, -719.6, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "Nefarian's Lair", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    447806, 447810, 447811, 447812,
                    447813, 447814, 447815, 447816,
                    447817, 447807, 447808, 447809,
                },
                boxes = {
                    { -7637.1, -1419.1, -10000, -7204.1, -769.6, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.4193, y = 0.6024, boss = "Razorgore the Untamed" },
            { floor = 1, x = 0.3328, y = 0.2754, boss = "Vaelastrasz the Corrupt" },
            { floor = 3, x = 0.5058, y = 0.6175, boss = "Broodlord Lashlayer" },
            { floor = 3, x = 0.4644, y = 0.4295, boss = "Firemaw" },
            { floor = 3, x = 0.3491, y = 0.2096, boss = "Ebonroc" },
            { floor = 4, x = 0.3554, y = 0.3712, boss = "Flamegor" },
            { floor = 4, x = 0.3942, y = 0.7265, boss = "Chromaggus" },
            { floor = 4, x = 0.7037, y = 0.7246, boss = "Nefarian" },
        },
    },
    [409] = { key = "molten-core", -- Molten Core
        floors = {
            { name = "Molten Core", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448058, 448062, 448063, 448064,
                    448065, 448066, 448067, 448068,
                    448069, 448059, 448060, 448061,
                },
                boxes = {
                    { 459.9, -1395.6, -10000, 1303.1, -130.8, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.6586, y = 0.375, boss = "Lucifron" },
            { floor = 1, x = 0.6943, y = 0.2368, boss = "Magmadar" },
            { floor = 1, x = 0.3309, y = 0.4853, boss = "Gehennas" },
            { floor = 1, x = 0.3151, y = 0.6896, boss = "Garr" },
            { floor = 1, x = 0.5584, y = 0.8526, boss = "Shazzrah" },
            { floor = 1, x = 0.5239, y = 0.7763, boss = "Baron Geddon" },
            { floor = 1, x = 0.8283, y = 0.8255, boss = "Sulfuron Harbinger" },
            { floor = 1, x = 0.6887, y = 0.5764, boss = "Golemagg the Incinerator" },
            { floor = 1, x = 0.8415, y = 0.6528, boss = "Majordomo Executus" },
            { floor = 1, x = 0.5623, y = 0.534, boss = "Ragnaros" },
        },
    },
    [533] = { key = "naxxramas", -- Naxxramas
        floors = {
            { name = "The Construct Quarter", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    252466, 252470, 252471, 252472,
                    252473, 252474, 252475, 252476,
                    252477, 252467, 252468, 252469,
                },
                boxes = {
                    { 2886.6, -3734.1, -10000, 3615.8, -2640.3, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "The Arachnid Quarter", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    252478, 252482, 252483, 252484,
                    252485, 252486, 252487, 252488,
                    252489, 252479, 252480, 252481,
                },
                boxes = {
                    { 2886.6, -4234.1, -10000, 3615.8, -3140.3, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "The Military Quarter", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    252490, 252494, 252495, 252496,
                    252497, 252498, 252499, 252500,
                    252501, 252491, 252492, 252493,
                },
                boxes = {
                    { 2336, -3787, -10000, 3136, -2587, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "The Plague Quarter", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    252502, 252506, 252507, 252508,
                    252509, 252510, 252511, 252512,
                    252513, 252503, 252504, 252505,
                },
                boxes = {
                    { 2336.6, -4287.4, -10000, 3136.8, -3087, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "The Lower Necropolis", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    252514, 252518, 252519, 252520,
                    252521, 252522, 252523, 252524,
                    252525, 252515, 252516, 252517,
                },
                boxes = {
                    { 2311.3, -4400.1, -10000, 3691.2, -2330.3, 1e+06, 0, 0, 1, 1 },
                } },
            { name = "The Upper Necropolis", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    255178, 255182, 255183, 255184,
                    255185, 255186, 255187, 255188,
                    255189, 255179, 255180, 255181,
                },
                boxes = {
                    { 3379.2, -5522.3, -10000, 3816.5, -4866.4, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 2, x = 0.3069, y = 0.4699, boss = "Anub'Rekhan" },
            { floor = 2, x = 0.4417, y = 0.3609, boss = "Grand Widow Faerlina" },
            { floor = 2, x = 0.6865, y = 0.153, boss = "Maexxna" },
            { floor = 4, x = 0.3461, y = 0.5645, boss = "Noth the Plaguebringer" },
            { floor = 4, x = 0.4982, y = 0.457, boss = "Heigan the Unclean" },
            { floor = 4, x = 0.7602, y = 0.2835, boss = "Loatheb" },
            { floor = 3, x = 0.4275, y = 0.4599, boss = "Instructor Razuvious" },
            { floor = 3, x = 0.6751, y = 0.5961, boss = "Gothik the Harvester" },
            { floor = 3, x = 0.3013, y = 0.7682, boss = "The Four Horsemen" },
            { floor = 1, x = 0.5412, y = 0.4169, boss = "Patchwerk" },
            { floor = 1, x = 0.6158, y = 0.5315, boss = "Grobbulus" },
            { floor = 1, x = 0.4629, y = 0.4383, boss = "Gluth" },
            { floor = 1, x = 0.2659, y = 0.1458, boss = "Thaddius" },
            { floor = 6, x = 0.5651, y = 0.675, boss = "Sapphiron" },
            { floor = 6, x = 0.3653, y = 0.2233, boss = "Kel'Thuzad" },
        },
    },
    [249] = { key = "onyxias-lair", -- Onyxia's Lair
        floors = {
            { name = "Onyxia's Lair", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    448070, 448074, 448075, 448076,
                    448077, 448078, 448079, 448080,
                    448081, 448071, 448072, 448073,
                },
                boxes = {
                    { -223.8, -371.7, -10000, 98.2, 111.4, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.6724, y = 0.3099, boss = "Onyxia" },
        },
    },
    [509] = { key = "ruins-of-ahnqiraj", -- Ruins of Ahn'Qiraj
        floors = {
            { name = "Ruins of Ahn'Qiraj", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    449748, 449752, 449753, 449754,
                    449755, 449756, 449757, 449758,
                    449759, 449749, 449750, 449751,
                },
                boxes = {
                    { -9908.3, 522.9, -1e+06, -8233.3, 3035.4, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.5635, y = 0.3574, boss = "Kurinnaxx" },
            { floor = 1, x = 0.584, y = 0.4913, boss = "General Rajaxx" },
            { floor = 1, x = 0.3286, y = 0.3605, boss = "Moam" },
            { floor = 1, x = 0.6979, y = 0.6205, boss = "Buru the Gorger" },
            { floor = 1, x = 0.6168, y = 0.9051, boss = "Ayamiss the Hunter" },
            { floor = 1, x = 0.4291, y = 0.6959, boss = "Ossirian the Unscarred" },
        },
    },
    [3001] = { key = "the-shapers-terrace", -- The Shaper's Terrace
        layout = "art1", credit = "Map: Santiago Reyes, Atlas de Azeroth: Forever (sreyesmaps.com)",
        floors = {
            { name = "Shaper's Terrace", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\ShapersTerrace1" },
            { name = "Prismatic Talus", w = 3000, h = 2000,
                art = "Interface\\AddOns\\KuroKit\\Media\\Dungeons\\ShapersTerrace2" },
        },
        pins = {
            { floor = 1, x = 0.114, y = 0.446, boss = "Titanosaur" },
            { floor = 1, x = 0.404, y = 0.659, boss = "Venomridge" },
            { floor = 1, x = 0.578, y = 0.74, boss = "Thunderhoof" },
            { floor = 1, x = 0.87, y = 0.562, boss = "Direhorn Matriarch" },
            { floor = 1, x = 0.131, y = 0.66, boss = "Cinder" },
            { floor = 1, x = 0.4, y = 0.674, boss = "Bolt" },
            { floor = 1, x = 0.122, y = 0.113, boss = "Snowtalon" },
            { floor = 1, x = 0.535, y = 0.229, boss = "Vitrix" },
            { floor = 1, x = 0.758, y = 0.621, boss = "Nanaya" },
        },
    },
    [309] = { key = "zulgurub", -- Zul'Gurub
        floors = {
            { name = "Zul'Gurub", w = 1002, h = 668, tw = 256, th = 256, cols = 4, rows = 3,
                tiles = {
                    515607, 515611, 515612, 515613,
                    515614, 515615, 515616, 515617,
                    515618, 515608, 515609, 515610,
                },
                boxes = {
                    { -12560.4, -2570.8, -1e+06, -11308.3, -693.8, 1e+06, 0, 0, 1, 1 },
                } },
        },
        pins = {
            { floor = 1, x = 0.3656, y = 0.7856, boss = "High Priestess Jeklik" },
            { floor = 1, x = 0.5403, y = 0.5762, boss = "High Priest Venoxis" },
            { floor = 1, x = 0.4706, y = 0.8132, boss = "High Priestess Mar'li" },
            { floor = 1, x = 0.6571, y = 0.6864, boss = "Bloodlord Mandokir" },
            { floor = 1, x = 0.6953, y = 0.3135, boss = "High Priest Thekal" },
            { floor = 1, x = 0.3099, y = 0.1657, boss = "Jin'do the Hexxer" },
            { floor = 1, x = 0.5091, y = 0.3826, boss = "Hakkar" },
        },
    },
}
