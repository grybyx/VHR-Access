VHRAccess 0.1.6 - accessibility mod for Victory Heat Rally
==========================================================
Accessibility Mods by Grybyx: https://github.com/grybyx/
Project page: https://github.com/grybyx/VHR-Access
Donation: https://buymeacoffee.com/blindretrogamer/

English first, German below. / Deutsche Anleitung weiter unten.


ENGLISH
=======

New in version 0.1.6
--------------------
- Curve calls now start with "Ahead", and the countdown beeps come from the middle while the
  steering tone is on. The call is only a preview: start steering when the steering tone
  tells you to. (Steering at the call itself led into the inner barrier.)
- New option "Oversteer guard" (Assists, off by default): when you hold the stick too long or
  the wrong way, the car does not turn further away from the track.
- Before the start the mod says which way to steer on Go when the start is inside a curve.
- "Barrier left, steer right briefly." After the race the menu is called "Race over".
- Setup, uninstall and log collection have English names and messages. Files of older test
  versions are cleaned up. Setup never puts an old backup over an updated game.

What the mod does
-----------------
VHRAccess reads the menus, options, dialogs and race hints of Victory Heat Rally aloud and
helps you drive with tones and short calls. It speaks the language of the game with a voice
of that language. The mod's own calls exist in English and German; with any other game
language they are in English.

Installation
------------
1. Close the game. Extract this ZIP directly into the Victory Heat Rally game folder, where
   "Victory Heat Rally.exe" and "data.win" are.
   In Steam: right-click the game, Manage, Browse local files.
2. Run VHRAccess_install.exe in the game folder. It backs up the original data.win as
   data.win.vhra_original and adds the mod. Press Enter to close it. The program is not
   signed, so Windows may ask before it runs it.
3. Start the game. The mod menu opens before the game. "Save and close" starts the game.

After every game update or Steam file check, run VHRAccess_install.exe again. If it reports
an unknown game version, the mod needs an update; nothing is changed then.

Uninstall: run VHRAccess_uninstall.bat. It restores the original data.win. Then you can
delete the VHRAccess folder.

Driving, in short
-----------------
- Steering tone: steer to the side it comes from. Faster and higher means keep steering.
  When it stops, let go of the stick at once: the car keeps its direction.
- "Ahead: left, long" is a preview about two seconds before the curve. Wait for the tone.
- "Brake": the car cannot make this curve at this speed. Brake firmly for a good half second.
- Too difficult? Mod menu, Assists: steering assist 20 to 50 percent and the oversteer guard.
  Lane guidance: "Room on the road" sets how far beside the middle you may stay.
- Noise from one side: road edge, steer away from it. Low noise: barrier hit.
- Dull knocks: opponents. Higher means ahead, very low means behind, faster means closer.
All tones can be played with explanations: mod menu, Tones and volume, Play all tones.

Mod menu
--------
F11 or the View button. The game is paused while it is open. Up/down choose, left/right
change, A or Enter open or toggle, Y or F1 explain, B or Backspace back (discard on the top
level), Ctrl stops speech.

Keys in the game
----------------
  Ctrl alone   stop speech
  F2           read screen
  F3           repeat selection
  F4           key help, Shift+F4 game controls
  F5           status: place, lap, speed, boost, time
  Shift+F5     nearest opponents
  F6           next curves
  F7           speech faster, Shift+F7 slower
  F8           back to the track (the mod steers; your own steering cancels it)
  F9           repeat last message
  F10          stop speech
  F11          mod menu
  F12          mark in the log, Ctrl+F12 log the scene
Controller: View = mod menu, right stick click = status, left stick click = back to the track.
Game controls (default): A accelerate, X brake, RT drift, Y look back, Start pause.

Limits and online play
----------------------
- Pre-release. The first championship race was finished with the mod; later tracks, rivals
  and special events have hardly been tested yet.
- Windows, Steam version only. The mod fits one game version; after a game update it may
  need an update.
- The race helpers work for one player. No helpers in split screen.
- Some result and extra screens are only read in a generic way.
- The game has no online races and its leaderboards are local. With Remote Play Together the
  mod runs on the host's PC. Steering assist, oversteer guard and automatic return change the
  driving: please mention them when you share times or results.
- Unofficial fan project. Use at your own risk.

Bug reports
-----------
Run VHRAccess_collect_logs.bat. It puts a ZIP file with date and time on the desktop. Please
send it with a short note of what happened and when. F12 sets a marker while playing.

License: GPL-3.0 (VHRAccess\LICENSE.txt). Victory Heat Rally belongs to Skydevilpalm and
Playtonic Friends. The mod contains no game files, only a patch.


DEUTSCH
=======

Neu in Version 0.1.6
--------------------
- Kurvenansagen beginnen jetzt mit "Gleich", und die Countdown-Töne kommen aus der Mitte,
  solange der Lenkton an ist. Die Ansage ist nur eine Vorschau: Erst lenken, wenn der Lenkton
  es sagt. (Lenken schon bei der Ansage führte in die innere Bande.)
- Neue Option "Überlenkschutz" (Erleichterungen, standardmäßig aus): Hältst du den Stick zu
  lange oder in die falsche Richtung, dreht das Auto nicht weiter von der Strecke weg.
- Vor dem Start sagt der Mod, wohin du bei Los lenken musst, wenn der Start in einer Kurve
  liegt.
- "Bande links, kurz rechts lenken." Nach dem Rennen heißt das Menü "Rennen vorbei".
- Installation, Deinstallation und Protokollsammlung haben englische Namen und Meldungen.
  Dateien älterer Testversionen werden aufgeräumt. Nach einem Spiel-Update überschreibt das
  Programm die neue Spieldatei nie mit der alten Sicherung.

Was der Mod macht
-----------------
VHRAccess liest Menüs, Optionen, Dialoge und Hinweise von Victory Heat Rally vor und hilft
beim Fahren mit Tönen und kurzen Ansagen. Er spricht die Sprache des Spiels mit einer Stimme
dieser Sprache. Die eigenen Ansagen des Mods gibt es auf Deutsch und Englisch, bei anderen
Spielsprachen auf Englisch.

Installation
------------
1. Spiel beenden. Den Inhalt dieses ZIP direkt in den Spielordner von Victory Heat Rally
   entpacken (dort liegen "Victory Heat Rally.exe" und "data.win").
   In Steam: Rechtsklick auf das Spiel, Verwalten, Lokale Dateien durchsuchen.
2. VHRAccess_install.exe im Spielordner starten (Meldungen auf Englisch). Das Programm sichert
   die originale data.win als data.win.vhra_original und baut den Mod ein. Eingabetaste
   beendet es. Es ist nicht signiert, Windows fragt deshalb eventuell nach.
3. Spiel starten. Vor dem Spiel öffnet sich das Mod-Menü. "Speichern und schließen" startet
   das Spiel.

Nach jedem Spiel-Update oder wenn Steam die Spieldateien überprüft hat, VHRAccess_install.exe
erneut starten. Meldet es eine unbekannte Spielversion ("does not know this game version"),
braucht der Mod ein Update; am Spiel wird dann nichts verändert.

Deinstallieren: VHRAccess_uninstall.bat starten. Es stellt die originale data.win wieder her.
Danach kann der Ordner VHRAccess gelöscht werden.

Fahren in Kürze
---------------
- Lenkton: zu der Seite lenken, von der er kommt. Schneller und höher heißt weiter lenken.
  Wird er still, den Stick sofort loslassen: Das Auto behält seine Richtung.
- "Gleich links, lang" ist eine Vorschau rund zwei Sekunden vor der Kurve. Auf den Ton warten.
- "Bremsen": Das Auto schafft die Kurve bei diesem Tempo nicht. Gut eine halbe Sekunde kräftig
  bremsen.
- Zu schwer? Mod-Menü, Erleichterungen: Lenkhilfe 20 bis 50 Prozent und Überlenkschutz. Unter
  Spurführung legt "Spielraum auf der Fahrbahn" fest, wie weit du neben der Mitte bleiben
  darfst.
- Rauschen von einer Seite: Fahrbahnrand, davon weg lenken. Tiefes Rauschen: Bande getroffen.
- Dumpfes Klopfen: Gegner. Höher heißt vor dir, sehr tief hinter dir, schneller heißt näher.
Alle Töne mit Erklärung: Mod-Menü, Töne und Lautstärke, Alle Töne vorspielen.

Mod-Menü
--------
F11 oder Ansicht-Taste. Das Spiel steht still, solange es offen ist. Hoch/Runter wählen,
Links/Rechts ändern, A oder Eingabe öffnen oder umschalten, Y oder F1 erklären, B oder
Rücktaste zurück (auf der Hauptebene verwerfen), Strg stoppt die Sprache.

Tasten im Spiel
---------------
  Strg allein  Sprache stoppen
  F2           Bildschirm vorlesen
  F3           Auswahl wiederholen
  F4           Tastenübersicht, Umschalt+F4 Steuerung des Spiels
  F5           Status: Platz, Runde, Tempo, Boost, Restzeit
  Umschalt+F5  die nächsten Gegner
  F6           die nächsten Kurven
  F7           Sprechtempo schneller, Umschalt+F7 langsamer
  F8           zurück zur Strecke (der Mod lenkt, eigenes Lenken bricht ab)
  F9           letzte Ansage wiederholen
  F10          Sprache stoppen
  F11          Mod-Menü
  F12          Markierung im Protokoll, Strg+F12 Szene protokollieren
Controller: Ansicht = Mod-Menü, rechter Stick gedrückt = Status, linker Stick gedrückt =
zurück zur Strecke.
Steuerung des Spiels (Standard): A Gas, X Bremse, RT Driften, Y Rückblick, Start Pause.

Einschränkungen und Online-Spiel
--------------------------------
- Vorabversion. Das erste Meisterschaftsrennen wurde mit dem Mod zu Ende gefahren; spätere
  Strecken, Rivalen und Sonderprüfungen sind noch kaum getestet.
- Nur Windows, nur Steam-Fassung. Der Mod passt zu einer bestimmten Spielversion und braucht
  nach einem Spiel-Update eventuell selbst ein Update.
- Die Rennhilfen gelten für einen Spieler. Im Splitscreen gibt es keine.
- Einige Ergebnis- und Extra-Bildschirme werden nur allgemein vorgelesen.
- Das Spiel hat keine Online-Rennen, seine Bestenlisten sind lokal. Bei Remote Play Together
  läuft der Mod auf dem PC des Gastgebers. Lenkhilfe, Überlenkschutz und automatische
  Rückführung verändern das Fahren: Bitte dazusagen, wenn du Zeiten oder Ergebnisse teilst.
- Inoffizielles Fanprojekt. Benutzung auf eigene Gefahr.

Fehlerberichte
--------------
VHRAccess_collect_logs.bat starten. Es legt eine ZIP-Datei mit Datum und Uhrzeit auf den
Desktop. Bitte mit einem Satz schicken, was wann auffällig war. F12 setzt beim Spielen eine
Markierung.

Lizenz: GPL-3.0 (VHRAccess\LICENSE.txt). Victory Heat Rally gehört Skydevilpalm und Playtonic
Friends. Der Mod enthält keine Spieldateien, nur einen Patch.
