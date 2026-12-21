# The Heroes Get The Glory, I Get What's Left Behind

Ein gemütliches Incremental-Aufräumspiel im Isekai-Stil (inspiriert von *Sort Them Ducks* und *Leaf it Alone*).

Der Isekai-Held ist gerade durch den Dungeon gestürmt, hat alle Monster umgehauen und ein riesiges Chaos hinterlassen.
Du räumst auf, damit **Göttin Lumina** den Dungeon wieder mit frischen Monstern für den nächsten Helden bestücken kann.

## 3D-Testversion

Das Spiel startet jetzt in einer **3D-Testversion**: ein begehbarer Dungeon-Raum, in dem du als Dungeon-Hüterin mit dem Besen herumläufst.

- **Laufen:** WASD oder Pfeiltasten, alternativ die Maustaste (bzw. den Finger) gedrückt halten, dann läuft sie zum Mauszeiger.
- **Putzen:** Alles im gestrichelten Kreis um dich herum wird automatisch weggeputzt.
- **Zoomen:** Mausrad oder Trackpad-Geste.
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
