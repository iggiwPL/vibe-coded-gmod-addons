--[[ Armour and guns of simfphys vehicles, which only know health and damage themselves.

	To add a tank, add one line to each list. The first entry with a pattern found in the vehicle name wins,
	so special cases have to stand before general ones: "KV-85" before "KV-8", "Tiger II" before "Tiger".
	Patterns are plain text, lower case, letters and digits only.
	The lists are searched by JPZE100.FindBySimfphysName (sv_armor.lua).
]]

--[[ Plate thickness in mm against a level shot, so the slope of the plate is already included.
	Values are rounded from commonly published ones; those of modern tanks are estimates.
]]
JPZE100.ArmorProfiles = {
	-- Guns and light carriers whose names contain "is2" and "is3".
	{ Names = { "zis" }, Front = 10, Side = 8, Rear = 8, Top = 6 },

	{ Names = { "maus" }, Front = 350, Side = 185, Rear = 150, Top = 60 },
	{ Names = { "sturmtiger" }, Front = 220, Side = 80, Rear = 80, Top = 40 },
	{ Names = { "tigerii", "tiger2", "kingtiger", "konigstiger" }, Front = 230, Side = 80, Rear = 80, Top = 40 },
	{ Names = { "tiger" }, Front = 102, Side = 82, Rear = 82, Top = 25 },
	{ Names = { "panther" }, Front = 140, Side = 58, Rear = 46, Top = 17 },
	{ Names = { "kanonenjagdpanzer" }, Front = 90, Side = 30, Rear = 20, Top = 12 },
	{ Names = { "stugiii", "stug3", "sturmgesch" }, Front = 80, Side = 30, Rear = 50, Top = 16 },
	{ Names = { "panzer38", "ausfa38t" }, Front = 25, Side = 15, Rear = 15, Top = 10 },
	{ Names = { "panzeriii", "pz3" }, Front = 50, Side = 30, Rear = 50, Top = 16 },
	{ Names = { "panzeriv", "pz4" }, Front = 80, Side = 30, Rear = 20, Top = 12 },

	{ Names = { "isu122", "isu152" }, Front = 104, Side = 75, Rear = 60, Top = 25 },
	{ Names = { "su152" }, Front = 80, Side = 60, Rear = 60, Top = 25 },
	{ Names = { "su122", "su85", "su100" }, Front = 70, Side = 48, Rear = 60, Top = 20 },
	{ Names = { "is3" }, Front = 200, Side = 110, Rear = 60, Top = 30 },
	{ Names = { "is2" }, Front = 140, Side = 95, Rear = 80, Top = 30 },
	{ Names = { "kv85" }, Front = 95, Side = 60, Rear = 60, Top = 30 },
	{ Names = { "kv1s" }, Front = 80, Side = 60, Rear = 60, Top = 30 },
	{ Names = { "kv1", "kv2", "kv7", "kv8" }, Front = 85, Side = 75, Rear = 70, Top = 35 },
	{ Names = { "t34" }, Front = 90, Side = 52, Rear = 60, Top = 20 },
	{ Names = { "t50" }, Front = 55, Side = 37, Rear = 37, Top = 15 },
	{ Names = { "t60" }, Front = 35, Side = 15, Rear = 15, Top = 13 },
	{ Names = { "t26e" }, Front = 45, Side = 40, Rear = 15, Top = 10 },
	{ Names = { "xt26", "xt130", "t26", "bt2", "bt5", "bt7" }, Front = 20, Side = 15, Rear = 15, Top = 10 },

	{ Names = { "churchill" }, Front = 152, Side = 95, Rear = 50, Top = 20 },
	{ Names = { "valentine" }, Front = 60, Side = 60, Rear = 60, Top = 20 },
	{ Names = { "sherman", "m4a" }, Front = 93, Side = 38, Rear = 38, Top = 19 },
	{ Names = { "m3medium" }, Front = 60, Side = 38, Rear = 38, Top = 13 },
	{ Names = { "stuart" }, Front = 45, Side = 25, Rear = 25, Top = 13 },

	{ Names = { "t54", "t55" }, Front = 200, Side = 80, Rear = 45, Top = 30 },
	{ Names = { "t64" }, Front = 450, Side = 80, Rear = 45, Top = 40 },
	{ Names = { "t72" }, Front = 400, Side = 80, Rear = 45, Top = 40 },
	{ Names = { "t80" }, Front = 500, Side = 80, Rear = 45, Top = 40 },
	{ Names = { "t90" }, Front = 750, Side = 90, Rear = 45, Top = 45 },
	{ Names = { "t14" }, Front = 900, Side = 100, Rear = 50, Top = 50 },
	{ Names = { "abrams", "m1a1", "m1a2" }, Front = 600, Side = 80, Rear = 40, Top = 40 },
	{ Names = { "leopard1" }, Front = 130, Side = 40, Rear = 25, Top = 15 },
	{ Names = { "leopard2" }, Front = 800, Side = 80, Rear = 30, Top = 40 },
	{ Names = { "gepard" }, Front = 120, Side = 35, Rear = 25, Top = 15 },
	{ Names = { "radkampfwagen" }, Front = 35, Side = 15, Rear = 15, Top = 10 },
	{ Names = { "erc90", "strela", "torm1", "pantsir", "adats" }, Front = 15, Side = 10, Rear = 10, Top = 8 },
	{ Names = { "bmp" }, Front = 33, Side = 18, Rear = 16, Top = 8 },
}

--[[ What the main gun of a vehicle pierces, in mm of vertical armour at 100 m.
	Values from wwiitanks.co.uk, except:
	76 mm F-34: carried on from the 69 mm at 500 m and 61 mm at 1000 m given by Wikipedia.
	122 mm and 152 mm howitzers: estimated from the D-25 with the formula of de Marre.
	8.8 cm KwK 43 and everything after 1945: rough estimates.
]]
JPZE100.VehicleGuns = {
	{ Names = { "zis2", "zis30" }, Penetration = 143 },
	{ Names = { "tacam" }, Penetration = 77 },

	{ Names = { "maus" }, Penetration = 238 },
	{ Names = { "tigerii", "tiger2", "kingtiger", "konigstiger" }, Penetration = 230 },
	{ Names = { "tiger" }, Penetration = 161 },
	{ Names = { "panther" }, Penetration = 200 },
	{ Names = { "panzeriv", "pz4" }, Penetration = 149 },
	{ Names = { "panzeriii", "pz3" }, Penetration = 56 },

	{ Names = { "isu152", "su152" }, Penetration = 156 },
	{ Names = { "isu122", "is2", "is3" }, Penetration = 178 },
	{ Names = { "su122", "m301938" }, Penetration = 95 },
	{ Names = { "su100" }, Penetration = 191 },
	{ Names = { "su85", "kv85", "t3485" }, Penetration = 133 },
	{ Names = { "kv2" }, Penetration = 103 },
	{ Names = { "kv8" }, Penetration = 59 },
	{ Names = { "kv1", "kv7", "t34" }, Penetration = 77 },
	{ Names = { "bt2" }, Penetration = 50 },
	{ Names = { "bt5", "bt7", "t26", "t50", "ba6" }, Penetration = 59 },

	{ Names = { "sherman", "m4a" }, Penetration = 100 },
	{ Names = { "stuart" }, Penetration = 70 },

	{ Names = { "t54", "t55" }, Penetration = 191 },
	{ Names = { "bmp1", "leopard1" }, Penetration = 300 },
	{ Names = { "t64", "t72", "t80", "t90", "t14", "leopard2", "abrams", "m1a1", "m1a2" }, Penetration = 400 },
}
