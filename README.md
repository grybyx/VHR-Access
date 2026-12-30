# VHRAccess – accessibility mod for Victory Heat Rally

**English** · [Deutsch](#deutsch)

VHRAccess makes the arcade racer [Victory Heat Rally (Steam)](https://store.steampowered.com/app/1594060/Victory_Heat_Rally/) playable for blind gamers. It reads menus and dialogs aloud and guides you around the track with tones and short calls.

> **Pre-release (0.1.6).** Menus and races work in the game. The driving helpers are still being tuned.

## About the game
Victory Heat Rally by Skydevilpalm, published by Playtonic Friends, came out on October 3, 2024. It is a fast 2.5D arcade racer in the style of the 90s sprite-scaling classics: 36 stages in 12 locations, 12 drivers, a lot of drifting and boosting, a championship, Arcade GP, time attack, rally events and split screen for up to four players.

## What the mod does
- Speaks title, save slots, main menu, options, championship map, event panel, driver select, tuning, pause menu, questions and character dialogs, through SAPI, Windows OneCore voices, JAWS or NVDA, with a voice of the game's language.
- **Steering tone** from the side you should steer to. It stops when the car points the right way.
- Curve calls ("Ahead: left, long"), brake hint, road edge and barrier warnings, place, laps, time left, boost, opponents, obstacles and boost gates.
- Automatic return to the track when you are stuck, or on demand.
- Optional assists, each with its own switch: steering assist (percent) and oversteer guard.
- Spoken mod menu before the first start, later with F11 or the View button. It also explains and plays every tone.

The mod's own calls exist in English and German. With other game languages they are in English, game texts are still read in the game's language.

## Installation
1. Close the game and extract the [release ZIP](https://github.com/grybyx/VHR-Access/releases) into the game folder (where `data.win` is). In Steam: right-click the game, Manage, Browse local files.
2. Run `VHRAccess_install.exe`. It backs up `data.win` and adds the mod. It is not signed, so Windows may ask first.
3. Start the game. The mod menu opens before the game.

Run the setup again after every game update or Steam file check. `VHRAccess_uninstall.bat` restores the original file.

## Keys
| Key | Controller | Function |
| --- | --- | --- |
| F11 | View | mod menu |
| F5 | right stick click | status |
| F8 | left stick click | back to the track |
| Ctrl | – | stop speech |
| F2 / F3 / F9 | – | read screen / repeat selection / repeat last message |
| F4, Shift+F4 | – | key help, game controls |
| F6, Shift+F5 | – | next curves, nearest opponents |

## Limits and online play
- Windows and Steam version only. The mod fits one game version and may need an update after a game update.
- The first championship race was finished with the mod. Later tracks, rivals and special events have hardly been tested.
- Race helpers work for one player, not in split screen. Some result and extra screens are read in a generic way.
- The game has no online races and its leaderboards are local. With Remote Play Together the mod runs on the host's PC. Steering assist, oversteer guard and automatic return change the driving, so please mention them when you share times or results.
- Unofficial fan project, use at your own risk.

## How it works
- `gml/` – mod logic in GameMaker Language, compiled into a copy of `data.win` at build time (UndertaleModLib). The release only contains a binary patch, no game files.
- `dll/` – `VHRAccess.dll` (C, MinGW-w64): settings, mod menu, keyboard/XInput, audio ducking.
- `speech/` – `VHRAccessSpeech.exe` (C#, .NET Framework 4): SAPI, OneCore, JAWS/NVDA and the tone mixer.
- `patcher/` – diff tool and setup program (Go).
- `build.sh` – builds everything (needs `GAME_DIR` and `UTMT_DIR`).

## Links
- More accessibility mods: https://github.com/grybyx/
- Donation: https://buymeacoffee.com/blindretrogamer/

License: [GPL-3.0](LICENSE). Third-party parts: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

---

## Deutsch

VHRAccess macht das Arcade-Rennspiel [Victory Heat Rally (Steam)](https://store.steampowered.com/app/1594060/Victory_Heat_Rally/) für blinde Spieler spielbar. Der Mod liest Menüs und Dialoge vor und führt mit Tönen und kurzen Ansagen über die Strecke.

> **Vorabversion (0.1.6).** Menüs und Rennen funktionieren im Spiel. Die Fahrhilfen werden noch abgestimmt.

### Über das Spiel
Victory Heat Rally von Skydevilpalm, veröffentlicht von Playtonic Friends, erschien am 3. Oktober 2024. Es ist ein schnelles 2,5D-Arcade-Rennspiel im Stil der Sprite-Klassiker der 90er: 36 Strecken an 12 Orten, 12 Fahrer, viel Driften und Boosten, Meisterschaft, Arcade-GP, Zeitrennen, Rallye-Events und Splitscreen für bis zu vier Spieler.

### Was der Mod macht
- Liest Titel, Spielstände, Hauptmenü, Optionen, Meisterschaftskarte, Event-Tafel, Fahrerauswahl, Tuning, Pausenmenü, Fragen und Dialoge vor, über SAPI, Windows-OneCore-Stimmen, JAWS oder NVDA, mit einer Stimme der Spielsprache.
- **Lenkton** von der Seite, zu der du lenken sollst. Er verstummt, wenn das Auto richtig steht.
- Kurvenansagen („Gleich links, lang“), Bremshinweis, Warnung am Rand und an der Bande, Platz, Runden, Restzeit, Boost, Gegner, Hindernisse und Boost-Tore.
- Automatische Rückführung auf die Strecke, wenn du feststeckst, oder auf Tastendruck.
- Erleichterungen, jede einzeln schaltbar: Lenkhilfe (Prozent) und Überlenkschutz.
- Gesprochenes Mod-Menü vor dem ersten Start, später mit F11 oder der Ansicht-Taste. Dort lässt sich jeder Ton mit Erklärung anhören.

Die eigenen Ansagen gibt es auf Deutsch und Englisch. Bei anderen Spielsprachen sind sie auf Englisch, die Spieltexte werden trotzdem in der Spielsprache vorgelesen.

### Installation
1. Spiel beenden und das [Release-ZIP](https://github.com/grybyx/VHR-Access/releases) in den Spielordner entpacken (dort liegt `data.win`). In Steam: Rechtsklick auf das Spiel, Verwalten, Lokale Dateien durchsuchen.
2. `VHRAccess_install.exe` starten (Meldungen auf Englisch). Das Programm sichert `data.win` und baut den Mod ein. Es ist nicht signiert, Windows fragt deshalb eventuell nach.
3. Spiel starten. Vor dem Spiel öffnet sich das Mod-Menü.

Nach jedem Spiel-Update oder Überprüfen der Dateien in Steam das Programm erneut starten. `VHRAccess_uninstall.bat` stellt das Original wieder her.

### Tasten
| Taste | Controller | Funktion |
| --- | --- | --- |
| F11 | Ansicht | Mod-Menü |
| F5 | rechter Stick gedrückt | Status |
| F8 | linker Stick gedrückt | zurück zur Strecke |
| Strg | – | Sprache stoppen |
| F2 / F3 / F9 | – | Bildschirm vorlesen / Auswahl wiederholen / letzte Ansage wiederholen |
| F4, Umschalt+F4 | – | Tastenübersicht, Steuerung des Spiels |
| F6, Umschalt+F5 | – | nächste Kurven, nächste Gegner |

### Einschränkungen und Online-Spiel
- Nur Windows und Steam-Fassung. Der Mod passt zu einer Spielversion und braucht nach einem Spiel-Update eventuell selbst ein Update.
- Das erste Meisterschaftsrennen wurde mit dem Mod zu Ende gefahren. Spätere Strecken, Rivalen und Sonderprüfungen sind noch kaum getestet.
- Die Rennhilfen gelten für einen Spieler, nicht im Splitscreen. Einige Ergebnis- und Extra-Bildschirme werden nur allgemein vorgelesen.
- Das Spiel hat keine Online-Rennen, seine Bestenlisten sind lokal. Bei Remote Play Together läuft der Mod auf dem PC des Gastgebers. Lenkhilfe, Überlenkschutz und automatische Rückführung verändern das Fahren: Bitte dazusagen, wenn du Zeiten oder Ergebnisse teilst.
- Inoffizielles Fanprojekt, Benutzung auf eigene Gefahr.

### Links
- Weitere Zugänglichkeits-Mods: https://github.com/grybyx/
- Spenden: https://buymeacoffee.com/blindretrogamer/

Lizenz: [GPL-3.0](LICENSE). Fremdteile: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
