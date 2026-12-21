extends RefCounted
## Data for the first dungeon: the map, the rooms, texts and balancing.
##
## The map is drawn as text, one character = one square meter (x to the right, z downwards = south).
## Room letters are listed in ROOMS. Other characters:
##   " "  solid rock (gets a wall where it touches a room)
##   "o"  pillar
##   "S"  secret wall: looks like a wall, the hero's footprints lead to it, E opens it
##   "1", "2"  Lumina's sealed door into area 2 / area 3

const MAP := [
	"",
	"",
	"                                      XXXXXXXXXXXXXXXXXX",
	"                                      XXXXXXXXXXXXXXXXXX",
	"                                      XXXXXXXXXXXXXXXXXX",
	"                                      XXXoXXXXXXXXXXoXXX",
	"                                      XXXXXXXXXXXXXXXXXX",
	"                                      XXXXXXXXXXXXXXXXXX pppp",
	"                                      XXXXXXXXXXXXXXXXXX pppp",
	"                                      XXXXXXXXXXXXXXXXXXSpppp",
	"                        WWWWWWWWW     XXXXXXXXXXXXXXXXXX pppp",
	"                        WWWWWWWWW     XXXXXXXXXXXXXXXXXX pppp",
	"                        WWWWWWWWWcccccXXXXXXXXXXXXXXXXXX",
	"                        WWWWWWWWWcccccXXXXXXXXXXXXXXXXXX",
	"                        WWWWWWWWWcccccXXXoXXXXXXXXXXoXXX",
	"                        WWWWWWWWW     XXXXXXXXXXXXXXXXXX",
	"                        WWWWWWWWW     XXXXXXXXXXXXXXXXXX",
	"                           222        XXXXXXXXXXXXXXXXXX",
	"                           bbb",
	"                           bbb",
	"                           bbb",
	"                           bbb",
	"                       KKKKKKKKKKK",
	"         FFFFFFFFF     KKKKKKKKKKK     TTTTTTTT",
	"         FFFFFFFFF     KKoKKKKKoKK     TTTTTTTT",
	"   ttttt FFFFFFFFF     KKKKKKKKKKK     TTTTTTTT",
	"   ttttt FFFFFFFFFbbbbbKKKKKKKKKKKbbbbbTTTTTTTT",
	"   tttttSFFFFFFFFFbbbbbKKKKKKKKKKKbbbbbTTTTTTTT",
	"   ttttt FFFFFFFFFbbbbbKKKKKKKKKKKbbbbbTTTTTTTT",
	"   ttttt FFFFFFFFF     KKKKKKKKKKK     TTTTTTTT",
	"         FFFFFFFFF     KKoKKKKKoKK     TTTTTTTT",
	"         FFFFFFFFF     KKKKKKKKKKK",
	"                       KKKKKKKKKKK",
	"                           111",
	"            VVVVVVVV       aaa",
	"            VVVVVVVV       aaa sss",
	"            VVVVVVVV       aaaSsss",
	"            VVVVVVVVaaaaaaaaaa sss",
	"            VVVVVVVVaaaaaaaaaa",
	"            VVVVVVVVaaaaaaaaaa",
	"            VVVVVVVV       aaa",
	"            VVVVVVVV       aaa",
	"                           aaa",
	"                           aaa",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBoBBBBoBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"",
	"",
]
const ORIGIN := Vector2(28, 50)  # map cell (28, 50) is the world origin (middle of the base camp)

## dirt: counts of floor dust, floor slime, slime on the walls, hero loot on the floor, swords in the walls
## dust_look: how the dust looks in this room (all of it is swept with the broom)
## monsters: who moves back in once the room is spotless
const ROOMS := {
	"B": {"name": "Basislager", "area": 1, "h": 3.2, "dirt": {"dust": 9, "slime": 6, "wall": 3}, "dust_look": ["staub", "kuchen"], "monsters": [["slime", 2]]},
	"a": {"name": "Eingangsgang", "area": 1, "h": 3.0, "dirt": {"dust": 4, "slime": 3, "wall": 2}, "dust_look": ["staub"], "monsters": [["bat", 1]]},
	"V": {"name": "Vorratskammer", "area": 1, "h": 3.0, "dirt": {"dust": 6, "slime": 4, "wall": 2}, "dust_look": ["kuchen", "staub"], "monsters": [["slime", 1], ["golem", 1]]},
	"s": {"name": "Geheimnische", "area": 1, "h": 2.6, "secret": true},
	"K": {"name": "Kreuzung", "area": 2, "h": 3.6, "dirt": {"dust": 8, "slime": 6, "wall": 3}, "dust_look": ["glitzer", "staub"], "monsters": [["golem", 1], ["slime", 2], ["bat", 1]]},
	"b": {"name": "Seitengang", "area": 2, "h": 3.0, "dirt": {"dust": 4, "slime": 3, "wall": 1}, "dust_look": ["staub", "glitzer"], "monsters": []},
	"F": {"name": "Fallenraum", "area": 2, "h": 3.2, "dirt": {"dust": 7, "slime": 4, "wall": 2}, "dust_look": ["staub"], "monsters": [["golem", 2]]},
	"T": {"name": "Schatzkammer", "area": 2, "h": 3.2, "dirt": {"dust": 5, "slime": 3, "wall": 1, "loot": 3}, "dust_look": ["glitzer"], "monsters": [["mimic", 1], ["slime", 1]]},
	"t": {"name": "Geheime Bibliothek", "area": 2, "h": 2.6, "secret": true},
	"W": {"name": "Wachraum", "area": 3, "h": 3.2, "dirt": {"dust": 6, "slime": 4, "wall": 2, "loot": 3}, "dust_look": ["staub", "kuchen"], "monsters": [["golem", 1], ["bat", 2]]},
	"c": {"name": "Gang zum Bossraum", "area": 3, "h": 3.0, "dirt": {"dust": 2, "slime": 2, "wall": 1}, "dust_look": ["glitzer"], "monsters": []},
	"X": {"name": "Bossraum", "area": 3, "h": 5.0, "dirt": {"dust": 12, "slime": 8, "wall": 4, "loot": 16, "wall_loot": 4}, "dust_look": ["glitzer", "kuchen", "staub"], "monsters": [["slime", 3], ["bat", 2]]},
	"p": {"name": "Pfannenkammer", "area": 3, "h": 2.6, "secret": true},
}
## Fixed order, so the same seed always puts the same dirt in the same place (needed for saving).
const ROOM_ORDER := ["B", "a", "V", "K", "b", "F", "T", "W", "c", "X"]
const AREA_NAMES := {1: "Bereich 1: Eingang", 2: "Bereich 2: Kreuzung", 3: "Bereich 3: Bossraum"}
const GATE_OPEN_AT := 0.8  # Lumina opens the next area once the current one is 80 % clean

## Dust looks different per room, but it is all dust: broom + Schuttrutsche.
const DUST_LOOKS := {
	"staub": {"a": Color(0.42, 0.36, 0.28), "b": Color(0.56, 0.48, 0.36), "rock": true},
	"glitzer": {"a": Color(0.95, 0.55, 0.85), "b": Color(1.0, 0.85, 0.45), "rock": false},  # Rüstella's armor-change glitter
	"kuchen": {"a": Color(0.98, 0.9, 0.75), "b": Color(0.9, 0.3, 0.38), "rock": false},  # strawberry cake crumbs
}

## Things the heroes left lying around (picked up with the Greifzange, brought to the treasure chest).
const LOOT := [
	{"id": "flasche", "name": "Leere Trankflasche"},
	{"id": "helm", "name": "Abgelegter Helm (30 Sek. getragen)"},
	{"id": "schild", "name": "Verbeulter Schild"},
	{"id": "schwert", "name": "Zerbrochenes Schwert"},
	{"id": "kuchen", "name": "Leere Erdbeerkuchen-Schachtel"},
	{"id": "selfie", "name": "Selfie-Stab"},
]

## One find per secret room. The golden pan is the one legendary item of this dungeon.
const COLLECTIBLES := {
	"s": {"id": "status", "name": "Zettel: »Status Open!«", "line": "Ein Zettel, auf dem hundertmal »Status Open!« steht. Rüstella hat die ganze Zeit die Wand angeschrien, weil sie dachte, dann geht ein Menü auf.\n(Neu im Sammelalbum!)"},
	"t": {"id": "buch", "name": "Light Novel, Band 7", "line": "»Ich wurde als Besen wiedergeboren und kehre jetzt den Dungeon der Göttin«, Band 7! Ich warte seit Monaten auf Band 8...\n(Neu im Sammelalbum!)"},
	"p": {"id": "pfanne", "name": "Die Goldene Pfanne (legendär)", "line": "DIE GOLDENE PFANNE! Der legendäre Schatz dieses Dungeons, und die Helden sind einfach dran vorbeigerannt. Damit gewinnt man jede Kochshow in allen Welten.\n(Legendärer Fund im Sammelalbum!)"},
}

const UPGRADES := [
	{"id": "bag", "name": "Beutel Stufe 2", "desc": "10 statt 6 Einheiten", "cost": 25},
	{"id": "nozzle", "name": "Sprühdüse fein", "desc": "Anti-Schleim-Spray 30 % schneller", "cost": 40},
	{"id": "shoes", "name": "Putzschuhe", "desc": "20 % schneller laufen", "cost": 60},
	{"id": "broomhead", "name": "Breiter Besenkopf", "desc": "Der Besen erwischt einen größeren Kreis", "cost": 80},
	{"id": "bag3", "name": "Beutel Stufe 3", "desc": "14 Einheiten", "cost": 140, "needs": "bag"},
	{"id": "portal", "name": "Abgabe-Portal Kreuzung", "desc": "Staub und Schleim direkt an der Kreuzung abgeben", "cost": 150},
	{"id": "finder", "name": "Fleckensucher", "desc": "Zeigt übrige Flecken auf der Karte", "cost": 200},
]

const INTRO := "Ysabael, da bist du ja! Rüstella, die Scharlach-Ritterin, ist gerade durch den GANZEN Dungeon gestürmt. Bis zum Bossraum ist alles vollgeschleimt und vollgestaubt.\n\nHol dir am Putzregal (links) Besen und Anti-Schleim-Spray: hinlaufen und E drücken. Dann zielst du mit dem Fadenkreuz auf einen Fleck und hältst die linke Maustaste. Ein Beutel fasst nur eine Sorte Dreck: Staub in die Schuttrutsche, Schleim ins Schleimfass.\n\nMein Siegel dort hinten leuchtet heller, je sauberer der Dungeon ist. Ist ein Bereich fast sauber, öffne ich die Tür zum nächsten.\n\n(Klick ins Bild, um loszulegen. WASD laufen, Maus schauen, 1 / 2 / 3 oder Mausrad wechselt das Werkzeug, M für die große Karte, Esc gibt die Maus frei.)"

## Lumina's line when Ysabael enters a room for the first time.
const ROOM_LINES := {
	"a": "Der Eingangsgang. Rüstella ist hier mit Anlauf durchgerannt. Siehst du die Schleimspritzer an den Wänden?",
	"V": "Die Vorratskammer! Hier lagern die Monster ihre Snacks. Rüstella hat natürlich nur nach Erdbeerkuchen gesucht.",
	"K": "Die große Kreuzung. Links geht es zum Fallenraum, rechts zur Schatzkammer und geradeaus zum Wachraum.",
	"b": "Ein Seitengang. Auch hier hat Rüstella gekrümelt.",
	"F": "Der Fallenraum. Alle Fallen ausgelöst, wie immer. Helden lesen nie die Warnschilder.",
	"T": "Die Schatzkammer! In die große Truhe kommt alles, was die Helden liegen lassen. Daraus mache ich neue Beute für die Truhen.",
	"W": "Der Wachraum. Sonst spielen die Skelett-Wachen hier Karten... Oh, am Waffenständer hängt die Greifzange! Damit sammelst du den Heldenkram ein.",
	"c": "Gleich kommt der Bossraum. Mach dich auf etwas gefasst.",
	"X": "Der Bossraum... und da liegt König Wabbel. Rüstella hat ihn mit einem einzigen Schlag plattgemacht. Mach sein Zimmer sauber, dann kommt er wieder zu Kräften.",
}
const SECRET_LINES := {
	"s": "Eine Geheimnische! Rüstellas Fußspuren führen genau hierher. Was hat sie hier bloß gemacht?",
	"t": "Die geheime Bibliothek! Hier verstecke ich meine Light Novels vor den Helden.",
	"p": "Hinter dem Bossraum? Da war ich ja seit Jahrhunderten nicht mehr...",
}
const GATE_LINES := {
	1: "Mein Siegel leuchtet heller! Bereich 1 ist fast sauber, ich öffne dir die Tür zur Kreuzung.",
	2: "Bereich 2 glänzt! Die Tür zum Wachraum ist offen. Dahinter wartet der Bossraum...",
}
const DELIVER_LINES := {
	"dust": [
		"Aus dem Schutt knete ich einen kleinen Golem. Ich nenne ihn Günther.",
		"Steinbrocken! Daraus wird ein Stein-Mimic, der wie eine Schatztruhe aussieht. Hihi~",
		"Sauber sortiert! Rüstella hat übrigens schon wieder drei Rüstungen liegen lassen...",
		"Glitzer im Schutt? Das war bestimmt Rüstellas Verwandlungs-Magie.",
	],
	"slime": [
		"Frischer Schleim! Daraus werden die süßesten Schleime im ganzen Dungeon~",
		"Blubb! Ich höre die neuen Schleime schon glucksen.",
		"Kein einziges Staubkorn im Fass. Du bist die Beste, Ysabael!",
	],
	"loot": [
		"Heldenkram! Daraus mache ich neue Beute für die Truhen. Die Helden freuen sich dann über ihre eigenen alten Sachen.",
		"Noch ein Selfie-Stab? Die Helden halten die Welt echt für ein Spiel.",
		"Eine leere Kuchenschachtel... Rüstella isst im Dungeon. Im DUNGEON!",
	],
}
const MONSTER_NAMES := {"slime": "Schleime", "golem": "Golems", "bat": "Fledermäuse", "mimic": "Mimics"}
const ALL_CLEAN := "Der ganze Dungeon glänzt! Mein Siegel strahlt, alle Monster sind wieder eingezogen und König Wabbel macht schon Dehnübungen.\n\nBewertung der Heldengilde: »1 Stern. Zu sauber, keine Atmosphäre.« Pff.\n\nDrück R, dann lasse ich den nächsten Helden durch."
