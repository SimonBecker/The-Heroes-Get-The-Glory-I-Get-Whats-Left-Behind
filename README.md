# The Heroes Get The Glory, I Get What's Left Behind

Ein gemütliches Incremental-Aufräumspiel im Isekai-Stil (inspiriert von *Sort Them Ducks* und *Leaf it Alone*).

Der Isekai-Held ist gerade durch den Dungeon gestürmt, hat alle Monster umgehauen und ein riesiges Chaos hinterlassen.
Du räumst auf, damit **Göttin Lumina** den Dungeon wieder mit frischen Monstern für den nächsten Helden bestücken kann.

## Dungeon 1 (Startszene)

Das Spiel startet im **ersten Dungeon**. Gleich am Anfang stürmt Rüstella, die Scharlach-Ritterin, live durch den Dungeon, und du räumst als Hexe **Ysabael** hinter ihr auf.

- **Helden live:** Helden erscheinen im Beschwörungskreis im Basislager und rennen durch den ganzen Dungeon bis zu König Wabbel. Du siehst sie, sie sehen dich nicht (für Helden ist Ysabael nur ein Hintergrund-NPC). Der Dreck taucht dort auf, wo sie vorbeirennen, und sie hauen unterwegs die Monster um. Unten im Bild steht, wer gerade drin ist, auf der Karte ist es der rote Punkt. Reihenfolge: Rüstella (Glitzer und Kuchenkrümel), Haruto, der Cheat-Held (Asche und Staub), Schlabbert, der wiedergeborene Schleim (sehr viel Schleim), Ramenzo, der laute Ninja (Nudeln, Doppelgänger), Sinistro, der ewige Rivale (lila Ruß), Mandarino, der Seelenmäher (viel Schutt) und Wauzimaru, der Halbdämon (Fellknäuel).
- **Göttin Lumina in echt:** Sie schwebt im Basislager neben ihrem Siegel. Hingehen und **E** drücken: Sie sagt dir, wie sauber der Dungeon ist, erzählt vom Heldenbuch, plaudert ein bisschen und lässt den nächsten Helden rein, wenn alles glänzt. Öffnet sie eine versiegelte Tür oder ist alles sauber, kommt sie persönlich vorbei.

- **Aufbau:** drei Bereiche mit zusammen 10 Räumen und Gängen.
  - *Bereich 1:* Basislager (Putzregal, Schuttrutsche, Schleimfass, Siegel der Göttin), Eingangsgang, Vorratskammer
  - *Bereich 2:* Kreuzung, Fallenraum, Schatzkammer (mit der **Schatztruhe** für Heldenkram)
  - *Bereich 3:* Wachraum (dort hängt die **Greifzange**), Gang und der große **Bossraum** mit König Wabbel
- **Siegel der Göttin:** leuchtet heller, je sauberer der Dungeon ist (ein Edelstein pro Bereich). Ist ein Bereich zu 80 % sauber, öffnet Lumina die versiegelte Tür zum nächsten.
- **Saubere Räume** geben einen kleinen Mana-Bonus, und die Monster ziehen sichtbar wieder ein (Schleime, Golems, Fledermäuse, ein Mimic). Ist der Bossraum sauber, steht König Wabbel wieder auf.
- **Boss-Loot:** Im Bossraum (und ein bisschen im Wachraum und in der Schatzkammer) liegt Heldenkram: leere Trankflaschen, Helme, Schilde, zerbrochene Schwerter, Kuchenschachteln, Selfie-Stäbe, Schwerter in den Wänden. Den sammelst du mit der **Greifzange** (Taste 3) und bringst ihn zur Schatztruhe.
- **Geheimnisse:** Drei Wände sind hohl. Die Fußspuren der Helden führen hin, und die Wände haben feine Risse. Hinschauen und **E** drücken. In jedem Geheimraum liegt ein Fund fürs **Sammelalbum** (im Putzregal), einer davon ist der legendäre Schatz des Dungeons.
- **Karte:** klein oben rechts, groß mit **M**. Sie zeigt nur Räume, in denen du schon warst, und färbt sie golden, wenn sie sauber sind.
- **Putzen** wie im alten Testraum: Fadenkreuz auf einen Fleck, linke Maustaste halten. Falsches Werkzeug verschmiert nur. Ein Beutel fasst nur eine Sorte.
- **Verbesserungen** im Putzregal: Beutel Stufe 2 und 3, Sprühdüse, Putzschuhe, breiter Besenkopf, Abgabe-Portal an der Kreuzung, Fleckensucher (zeigt übrige Flecken auf der Karte).
- Ist der ganze Dungeon sauber, sag Lumina Bescheid (oder drück **R**), dann lässt sie den nächsten Helden durch: Er rennt live durch, neuer Dreck, die Türen bleiben offen.

Alles wird automatisch gespeichert (`user://dungeon_1.json`): sauber gemachte Flecken, Mana, Werkzeuge, Türen, Geheimräume, Album und wo du stehst.
Im Putzregal gibt es unten „Spielstand zurücksetzen“ und den Weg zum alten 3D-Prototyp.

Den Grundriss kannst du in `scripts/dungeon_data.gd` als Text-Karte ändern (ein Zeichen = ein Meter). Dort stehen auch Räume, Dreck-Mengen, Texte und Preise.

## 3D-Version (Ego-Perspektive)

In der **3D-Version** (erreichbar über das Putzregal im Dungeon) stehst du als Dungeon-Hüterin selbst im Dungeon-Raum (First-Person) und hast den Besen in der Hand.

- **Umschauen:** Einmal ins Bild klicken, dann schaust du dich mit der Maus um. **Esc** gibt die Maus wieder frei (z. B. für den Putz-Laden).
- **Laufen:** W/S oder Pfeil hoch/runter, A/D zur Seite. Alternativ die linke Maustaste gedrückt halten, dann läufst du geradeaus.
- **Drehen ohne Maus:** Pfeil links/rechts oder Q/E.
- **Putzen:** Der gestrichelte Kreis liegt dort auf dem Boden, wo du hinschaust (höchstens ein paar Schritte weit weg). Alles darin wird automatisch weggeputzt.
- **Held hereinlassen:** Knopf anklicken oder **Leertaste** drücken.
- Bei den letzten paar Teilen zeigen gelbe Pfeile, wo noch etwas liegt.

Mana, Upgrades, Helden und Speichern funktionieren genauso wie in 2D (eigener Spielstand). Über den Knopf unten im Putz-Laden kannst du jederzeit zwischen 2D und 3D wechseln.
Alles ist aus Godot-Grundformen gebaut, es werden also weder Blender noch fertige Modelle gebraucht.

## So wird gespielt (2D)

1. Die Göttin räumt Monster ein. Klick auf **„Held hereinlassen!“**.
2. Der Held stürmt durch, besiegt alle Monster und lässt Knochen, Schleim, kaputte Schwerter & Co. liegen.
3. Fahr mit der Maus (oder dem Finger) über den Dreck. Alles im Besen-Kreis wird weggeputzt und bringt **Mana**.
4. Im **Putz-Laden** kaufst du mit Mana Upgrades: größerer Besen, mehr Schrubbkraft, kleine **Putz-Schleime**, die für dich mitputzen, und mehr Mana pro Teil.
5. Ist der Raum blitzblank, gibt es einen Göttinnen-Bonus und die nächste Etage beginnt: mehr Dreck, neue Monster, neue Dreck-Arten.

Der Spielstand wird automatisch gespeichert (auch im Browser).

## Im Browser spielen

Jeder Push auf `main` wird automatisch für das Web exportiert und auf GitHub Pages veröffentlicht:
https://simonbecker.github.io/The-Heroes-Get-The-Glory-I-Get-Whats-Left-Behind/

(Dafür muss in den Repo-Einstellungen unter *Settings → Pages → Source* „GitHub Actions“ ausgewählt sein.)

## In Godot öffnen (Mac)

1. Godot 4.4 oder neuer starten (getestet mit 4.8).
2. Im Projektmanager **Importieren** und die Datei `project.godot` aus diesem Ordner wählen.
3. **F5** (bzw. ▶ oben rechts) startet das Spiel.

Selbst als Web-Version exportieren: *Projekt → Exportieren… → Web* (beim ersten Mal fragt Godot nach den Export-Vorlagen, einfach herunterladen lassen).

## Projektaufbau

| Datei | Inhalt |
| --- | --- |
| `scripts/dungeon_one.gd` | Dungeon 1: baut den Dungeon aus der Text-Karte, Putzen, Sortieren, Türen, Geheimnisse, Monster, Boss, Karte, Speichern |
| `scripts/dungeon_data.gd` | Text-Karte des Dungeons, Räume, Dreck-Mengen, Heldenkram, Fundstücke, Upgrades, Texte der Göttin |
| `scripts/main.gd` | Spielstand, Upgrades, Oberfläche, Speichern (für 2D und 3D) |
| `scripts/main_3d.gd` | Anpassungen für die 3D-Version (eigener Spielstand, Besen-Größen in Metern) |
| `scripts/dungeon_3d.gd` | 3D-Raum, Spielfigur, Kamera, Dreck, Monster, Held, Göttin, Effekte |
| `scripts/stone.gdshader` | Steinboden und Ziegelwände ohne Texturen |
| `scripts/dungeon.gd` | Raum, Dreck, Besen, Putz-Schleime, Held, Göttin, Effekte |
| `scripts/floor.gd` | Boden und Wände |
| `scripts/game_data.gd` | Dreck-Arten, Monster, Upgrade-Preise, Heldennamen, Texte der Göttin |

Alle Grafiken werden im Moment per Code gezeichnet, es gibt also noch keine Bild- oder Sounddateien.
Zahlen zum Balancing (Preise, Haltbarkeit, Mana-Wert) stehen gesammelt in `scripts/game_data.gd`.

## Spielstand zurücksetzen

Die Datei `savegame.json` im Godot-Benutzerordner löschen (*Projekt → Benutzerdatenordner öffnen*). Im Browser: Website-Daten der Seite löschen.
