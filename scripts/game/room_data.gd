class_name RoomData
extends RefCounted
## Alle Räume des Spiels als Daten (leicht zu ändern, ohne Code anzufassen).
##
## Je Raum: Name, Zone (Aussehen), Breite, Plattformen [x, y, breite] und
## Gegnerwellen. Eine Welle ist eine Liste [art, x] bzw. [art, x, "elite"].
## Die nächste Welle erscheint, wenn die vorige besiegt ist. Neue Gegnerarten
## werden nacheinander eingeführt (Raum 1: Kokke, 2: Bazillus, 3: Spirille,
## 4: Geißel-Speier, 5: Koloss); ab Raum 6 gemischt mit resistenten Elite-Varianten.

const FLOOR_Y := 620.0
const BOSS_ROOM := 10

## Farbwelten der Körperregionen
const ZONES := {
	"artery": {"top": Color(0.15, 0.02, 0.035), "bottom": Color(0.34, 0.04, 0.06), "far": Color(0.32, 0.05, 0.07),
		"mid": Color(0.5, 0.09, 0.11), "accent": Color(1.0, 0.45, 0.4), "floor": Color(0.46, 0.07, 0.09), "motif": "vessel"},
	"capillary": {"top": Color(0.13, 0.02, 0.06), "bottom": Color(0.3, 0.04, 0.1), "far": Color(0.3, 0.05, 0.12),
		"mid": Color(0.46, 0.1, 0.18), "accent": Color(1.0, 0.5, 0.6), "floor": Color(0.42, 0.07, 0.14), "motif": "capillary"},
	"muscle": {"top": Color(0.16, 0.03, 0.03), "bottom": Color(0.36, 0.06, 0.05), "far": Color(0.36, 0.08, 0.07),
		"mid": Color(0.55, 0.14, 0.12), "accent": Color(1.0, 0.6, 0.45), "floor": Color(0.5, 0.11, 0.09), "motif": "fibers"},
	"lymph": {"top": Color(0.1, 0.04, 0.04), "bottom": Color(0.27, 0.1, 0.06), "far": Color(0.3, 0.13, 0.08),
		"mid": Color(0.45, 0.22, 0.1), "accent": Color(1.0, 0.85, 0.45), "floor": Color(0.42, 0.16, 0.08), "motif": "lymph"},
	"lung": {"top": Color(0.15, 0.03, 0.06), "bottom": Color(0.38, 0.09, 0.13), "far": Color(0.42, 0.12, 0.17),
		"mid": Color(0.6, 0.2, 0.25), "accent": Color(1.0, 0.7, 0.75), "floor": Color(0.5, 0.14, 0.18), "motif": "alveoli"},
	"gut": {"top": Color(0.12, 0.04, 0.02), "bottom": Color(0.3, 0.1, 0.05), "far": Color(0.32, 0.12, 0.06),
		"mid": Color(0.48, 0.2, 0.1), "accent": Color(1.0, 0.7, 0.4), "floor": Color(0.44, 0.16, 0.08), "motif": "villi"},
	"necrotic": {"top": Color(0.07, 0.04, 0.03), "bottom": Color(0.2, 0.08, 0.05), "far": Color(0.22, 0.1, 0.06),
		"mid": Color(0.32, 0.16, 0.08), "accent": Color(0.7, 1.0, 0.4), "floor": Color(0.32, 0.12, 0.07), "motif": "necrotic"},
	"heart": {"top": Color(0.17, 0.01, 0.03), "bottom": Color(0.42, 0.03, 0.06), "far": Color(0.45, 0.04, 0.08),
		"mid": Color(0.68, 0.08, 0.12), "accent": Color(1.0, 0.35, 0.3), "floor": Color(0.5, 0.05, 0.09), "motif": "heart"},
}

const ROOMS := [
	{"name": "Arterie – Der Eintritt", "zone": "artery", "width": 2400,
		"platforms": [[880, 470, 240], [1500, 470, 200]],
		"waves": [[["coccus", 1150]], [["coccus", 1750], ["coccus", 2050]]],
		"hint": "intro"},
	{"name": "Arterielle Gabelung", "zone": "artery", "width": 2700,
		"platforms": [[700, 470, 220], [1300, 400, 260], [2000, 470, 220]],
		"waves": [[["coccus", 1000], ["bacillus", 1500]], [["bacillus", 2050], ["coccus", 2350]]],
		"hint": "block"},
	{"name": "Kapillarnetz", "zone": "capillary", "width": 2800,
		"platforms": [[600, 470, 200], [1150, 360, 220], [1700, 470, 260], [2300, 400, 200]],
		"waves": [[["spirillum", 1100]], [["coccus", 1550], ["spirillum", 1950]], [["bacillus", 2350], ["spirillum", 2550]]],
		"hint": "dodge"},
	{"name": "Muskelfasern", "zone": "muscle", "width": 3000,
		"platforms": [[800, 470, 260], [1400, 380, 240], [2100, 470, 280]],
		"waves": [[["coccus", 1000], ["flagellate", 1350]], [["spirillum", 1800], ["flagellate", 2300]],
			[["bacillus", 2450], ["coccus", 2600], ["flagellate", 2800]]],
		"hint": "skills"},
	{"name": "Lymphknoten-Tor", "zone": "lymph", "width": 3000,
		"platforms": [[700, 450, 240], [1500, 470, 300], [2300, 400, 240]],
		"waves": [[["brute", 1300]], [["coccus", 1750], ["spirillum", 2000], ["flagellate", 2350]],
			[["brute", 2550], ["bacillus", 2350]]],
		"hint": "brute"},
	{"name": "Lymphbahn", "zone": "lymph", "width": 3200,
		"platforms": [[650, 470, 220], [1200, 360, 220], [1800, 470, 260], [2500, 380, 240]],
		"waves": [[["bacillus", 1000], ["spirillum", 1250], ["flagellate", 1500]],
			[["brute", 1900], ["coccus", 2100, "elite"], ["coccus", 1700]],
			[["spirillum", 2600], ["spirillum", 2850], ["flagellate", 2950, "elite"]]],
		"hint": "elite"},
	{"name": "Alveolen der Lunge", "zone": "lung", "width": 3300,
		"platforms": [[700, 430, 260], [1300, 470, 220], [1900, 360, 260], [2600, 450, 260]],
		"waves": [[["coccus", 1000, "elite"], ["bacillus", 1300], ["flagellate", 1550]],
			[["spirillum", 1900, "elite"], ["brute", 2100], ["flagellate", 2400]],
			[["bacillus", 2700, "elite"], ["spirillum", 2900], ["coccus", 3050]]],
		"hint": ""},
	{"name": "Bronchialtiefe", "zone": "lung", "width": 3400,
		"platforms": [[600, 470, 220], [1150, 380, 240], [1800, 470, 300], [2500, 380, 240], [3000, 470, 180]],
		"waves": [[["flagellate", 1000], ["flagellate", 1300, "elite"], ["spirillum", 1150]],
			[["brute", 1900, "elite"], ["bacillus", 2150], ["coccus", 1750]],
			[["spirillum", 2600, "elite"], ["bacillus", 2800, "elite"], ["flagellate", 3100], ["coccus", 2950]]],
		"hint": ""},
	{"name": "Darmwand", "zone": "gut", "width": 3500,
		"platforms": [[700, 450, 260], [1300, 370, 240], [1900, 470, 260], [2500, 400, 260], [3050, 470, 200]],
		"waves": [[["brute", 1100], ["flagellate", 1450, "elite"], ["coccus", 1250, "elite"]],
			[["spirillum", 1900], ["spirillum", 2100, "elite"], ["bacillus", 2300, "elite"]],
			[["brute", 2700, "elite"], ["brute", 3000], ["flagellate", 3200]]],
		"hint": ""},
	{"name": "Nekrotisches Gewebe", "zone": "necrotic", "width": 3600,
		"platforms": [[650, 460, 240], [1250, 360, 240], [1850, 470, 280], [2450, 380, 240], [3050, 450, 240]],
		"waves": [[["coccus", 1000, "elite"], ["bacillus", 1250, "elite"], ["flagellate", 1500, "elite"]],
			[["spirillum", 1900, "elite"], ["spirillum", 2150, "elite"], ["brute", 2350, "elite"]],
			[["brute", 2800, "elite"], ["bacillus", 3000, "elite"], ["flagellate", 3250, "elite"], ["coccus", 3350, "elite"]]],
		"hint": ""},
	{"name": "Das septische Herz", "zone": "heart", "width": 1800,
		"platforms": [[380, 450, 180], [1240, 450, 180]],
		"waves": [[["boss", 1250]]],
		"hint": "boss"},
]


static func count() -> int:
	return ROOMS.size()


static func get_room(i: int) -> Dictionary:
	return ROOMS[clampi(i, 0, ROOMS.size() - 1)]


static func zone(i: int) -> Dictionary:
	return ZONES[get_room(i)["zone"]]
