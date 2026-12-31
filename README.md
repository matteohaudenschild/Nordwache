# Sicherheit Nord Simulator

**Objektschutz in Berlin · Einzelspieler · Deutsch · Windows x64**

[**Spiel herunterladen**](https://github.com/matteohaudenschild/Nordwache/releases/latest/download/Nordwache-Windows-x64.zip)  ·  [Quellprojekt als ZIP](https://github.com/matteohaudenschild/Nordwache/archive/refs/heads/main.zip)  ·  [Spielanleitung](docs/Spielanleitung.txt)  ·  [Versionen](https://github.com/matteohaudenschild/Nordwache/releases)

![Dienstwagen und Eingang der Botschaft im Spiel](docs/Vorschau.png)

Als **Nord 21** übernimmst du den Dienst vor der Botschaft des Königreichs Saudi-Arabien. Wer steht auf der Terminliste? Ist die Einfahrt frei? Was gehört ins Wachbuch? In der Früh- oder Spätschicht entscheidest du am Tor, gehst auf Kontrollgang und fährst Streife. Im freien Spiel kannst du das ganze Viertel ohne Dienstaufträge erkunden.

## Deine erste Fahrt

1. Lade die [Windows-ZIP](https://github.com/matteohaudenschild/Nordwache/releases/latest/download/Nordwache-Windows-x64.zip) herunter. Wähle im Explorer **Alle extrahieren** und lass die fünf Dateien zusammen.
2. Starte **Nordwache.exe** und wähle **Freies Spiel**. Geh zum weiß-petrolfarbenen Dienstwagen. Mit **F3** kannst du ihn kontrollieren. Drücke **E** zum Einsteigen.
3. Drücke **M** und wähle zum Beispiel das Südufer. Auf dem Bildschirm im Cockpit siehst du die Route. Gib mit **W** Gas. Mit **S** bremst du und legst nach dem Anhalten den Rückwärtsgang ein.

Für den bewerteten Dienst wählst du stattdessen **Dienst antreten**. Melde dich mit **R** bei der Leitstelle und sprich mit der ersten Person am Tor. Deine Schicht wird automatisch gespeichert.

Das Spiel läuft offline unter Windows 10 und 11. Du brauchst weder ein GitHub-Konto noch einen Editor. Windows kann beim ersten Start einen unbekannten Herausgeber anzeigen. Die Paketprüfung ist unabhängig von der Windows-Herausgebersignatur.

| Tasten | Im Spiel |
| --- | --- |
| WASD und Maus | Bewegen, fahren und umsehen |
| E | Interagieren, einen fahrenden Wagen anhalten oder an der Tür einsteigen |
| T am angehaltenen Auto | Weiterfahren lassen |
| Umschalt, Leertaste und Strg | Sprinten, springen und ducken |
| Q halten und R | Funkgerät ablesen und eine Meldung absetzen |
| C zu Fuß | Vordere Autotür öffnen oder schließen |
| C und N im Wagen | Kamera wechseln und im Dienstwagen zwischen Navi und Funk umschalten |
| K | Außenspiegel beim Rangieren ein- oder ausklappen |
| 1, 2 und 3 im Wagen | Links blinken, rechts blinken und Warnblinker |
| Leertaste und H im Wagen | Handbremse und Hupe |
| M und Tab | Karte und Wachbuch |
| F1, F2 und F4 | Tastenbelegung, Anzeigen und Wetter |
| F3 | Fahrzeugkontrolle, Bericht und Pannenhilfe |
| Esc | Pause und Einstellungen |

Auch Gamepads werden unterstützt. Mit **F1** findest du die Belegung. Starte mit **Ausgewogen** und **3D-Auflösung → Auto**. Die Grafikautomatik lässt Anzeigen und Schrift in der Fensterauflösung. Unter **Einstellungen → Kamera und Leistung** kannst du Sichtfeld, Kamerabewegung, Lenkgeschwindigkeit, Controller-Vibration, VSync und Bildrate anpassen.

Auf geeigneten Grafikkarten verwendet das Spiel **Vulkan**. Beim ersten Start und nach einem Treiberwechsel kann die Vorbereitung einige Minuten dauern. Zeigt das Spiel Grafikfehler, kannst du im entpackten Ordner über PowerShell den Kompatibilitätsmodus testen.

```powershell
.\Nordwache.exe --rendering-method gl_compatibility --rendering-driver opengl3_angle
```

## Neu in Version 3.3

**Die erste Runde mit Nord 21**

Stell dich an die Fahrertür und öffne sie mit **C**. Gib ihr Platz zum Aufschwingen. Mit **E** nimmst du am Steuer Platz. Beim Rangieren greifen die Hände am Lenkrad um. In einer engen Lücke kannst du mit **K** die Außenspiegel einklappen. Sie geben auch bei einem Kontakt nach.

| Fahrertür und Innenraum | Auf der Straße bei Regen |
| --- | --- |
| [![Offene Fahrertür am Dienstwagen](docs/Tuer.png)](docs/Tuer.png) | [![Dienstwagen mit laufenden Wischern auf nasser Straße](docs/Schauer.png)](docs/Schauer.png) |

Beim Anfahren verteilt das Differenzial das Drehmoment auf die Vorderräder. Dreht eines durch, greift die Traktionsregelung ein. Das ABS regelt beim Bremsen jedes Rad einzeln. Über einem Schachtdeckel federt zuerst das Rad ein, das ihn überrollt. In Pfützen ändern sich Grip, Spritzwasser und Abrollgeräusch.

**Druckverlust nach einem harten Treffer**

Zieht der Wagen plötzlich zur Seite, halte an und drücke **F3**. Oben rechts steht das Kennzeichen deines Wagens. Vergleiche die vier Reifendrücke mit ihren Sollwerten und prüfe das Licht. Auch nach einem Fahrzeugwechsel bleiben die Schäden am betroffenen Wagen sichtbar. Mit **Prüfung eintragen** hältst du den Befund im Wachbuch fest. Die **Pannenhilfe** zeigt dir vor dem Auftrag, wie viele Spielminuten vergehen.

| Rechter Scheinwerfer nach einem Zusammenstoß | Kontrolle im Stand |
| --- | --- |
| [![Beschädigter Vorderreifen und ausgefallene Leuchte in der Spätschicht](docs/Schaden.png)](docs/Schaden.png) | [![Druck, Sollwerte und Leuchten im Fahrzeugmenü](docs/Fahrzeug.png)](docs/Fahrzeug.png) |

**Besuch und Lieferverkehr**

Vergleiche bei jedem Termin Name, Nummer und Foto. Achte auch auf die Gültigkeit. Anschließend siehst du die zugelassenen Gäste mit ihren Besucherausweisen im Foyer. Am Tresen kannst du mit **E** die Ankünfte ins Wachbuch übernehmen.

Bei der Warenannahme können zwei Papiere übereinstimmen, obwohl am Tor ein anderer Wagen steht. Vergleiche das Kennzeichen im Kamerabild mit beiden Dokumenten. Kläre eine Abweichung mit der Disposition, bevor du den Auftrag bestätigst.

| Empfang in der Botschaft | Ein Lieferwagen am Tor |
| --- | --- |
| [![Empfangstresen mit Wappen und Beschriftung](docs/Empfang.png)](docs/Empfang.png) | [![Kennzeichen, Lieferschein und Bestellung im Vergleich](docs/Lieferung.png)](docs/Lieferung.png) |

## Unterwegs im Viertel

**Ein Halt am Straßenrand**

Schau auf ein Auto und drücke **E**, sobald „anhalten“ erscheint. Der Fahrer bremst. Geh zur Seitentür. Die Scheibe fährt herunter, und die Insassen wenden sich dir zu. Mit **T** gibst du die Weiterfahrt frei. Mit **E** übernimmst du den Wagen. Die Insassen steigen aus. Bei einer Übernahme im bewerteten Dienst wechselst du ins freie Spiel. Über das Hauptmenü kannst du deine Schicht später fortsetzen.

| Am Seitenfenster | Fahrt mit Navigation |
| --- | --- |
| [![Fahrer und Beifahrer am offenen Fenster](docs/Fenster.png)](docs/Fenster.png) | [![Instrumente, Spiegel und Navigation zum Südufer](docs/Cockpit.png)](docs/Cockpit.png) |

**Rückwärts einparken**

Jedes der sechs Fahrzeugmodelle hat eigene Abmessungen, Federung und Lenkeigenschaften. Das kurveninnere Vorderrad lenkt stärker ein. Beim Rangieren helfen dir die Spiegel, Abstandssensoren vorn und hinten und die Linien der Rückfahrkamera. Beim Parken bleibt der Lenkeinschlag erhalten.

Bei Vorwärtsfahrt bremst **S** an allen vier Rädern. Lässt du **S** beim Anhalten los, bleibst du stehen. Hältst du die Taste weiter gedrückt, fährt der Wagen nach einer kurzen Pause rückwärts. Bei gleichzeitiger Eingabe von Gas und Bremse hat die Bremse Vorrang. Die **Leertaste** sperrt nur die Hinterräder. In einer Kurve kann das Heck ausbrechen.

**Kollisionen und Stadtverkehr**

Schrammst du mit einer abgerundeten Stoßfängerecke an der Wand entlang, kann der Wagen seitlich abgleiten. Triffst du ein anderes Auto, wirken Impuls und Drehung auf beide Fahrzeuge. Die Insassen werden im Gurt abgefangen. Je nach Aufprallstelle bleiben Dellen und Lackspuren zurück. Auch einzelne Leuchten können ausfallen. Bei Nässe rutschen die Wagen weiter. Ein versetzter Wagen bleibt im Weg. Die Fahrer lassen den Gegenverkehr passieren und fahren bei freier Strecke am Hindernis vorbei.

An den 57 Zebrastreifen reagieren die Fahrer auch auf dich. Stell dich am Bordstein mit Blick über die Straße auf und warte, bis die Spur frei ist. Im Viertel fahren bis zu 51 Autos auf elf Rundstrecken. In 20 davon sitzen zwei Personen. Im freien Spiel kannst du alle 327 fahrenden und geparkten Straßenfahrzeuge übernehmen. Auch hinter den Scheiben können Spielfiguren verletzt werden. Damit endet eine bewertete Schicht.

| Unterwegs im Viertel | Bremsen in der Kurve |
| --- | --- |
| [![Kompaktwagen mit zwei Personen](docs/Verkehr.png)](docs/Verkehr.png) | [![Bremsspuren des Dienstwagens](docs/Spuren.png)](docs/Spuren.png) |
| **Spätschicht bei Regen** | **Rückfahrkamera** |
| [![Scheinwerfer im Regen](docs/Regen.png)](docs/Regen.png) | [![Rangieren an der Wache](docs/Rangieren.png)](docs/Rangieren.png) |

**Am Tor und auf Kontrollgang**

In der Torwache laufen drei Kameras gleichzeitig. Schau auf einen Bildschirm und drücke **E**, um das Bild zu vergrößern. Das offene Wachbuch kannst du direkt am Schreibtisch lesen. An den Lesestellen hältst du **E**, bis das Funkgerät den Scan bestätigt. Mit **Q** holst du das Display näher heran.

Bei der Warenannahme fährt der Lieferwagen nach deiner Freigabe auf das Gelände. Nach dem Entladen setzt er mit Rückfahrlicht zurück. Lass die Spur frei und schließe das Tor erst nach der Ausfahrt.

| Besuche anmelden | Videoaufsicht |
| --- | --- |
| [![Ausweiskontrolle am Besuchertor](docs/Kontrolle.png)](docs/Kontrolle.png) | [![Drei laufende Kameras auf dem Wachpult](docs/Torwache.png)](docs/Torwache.png) |
| **Kontrollgang** | **Wachbuch am Abend** |
| [![Scanner am Außenzaun](docs/Funkgeraet.png)](docs/Funkgeraet.png) | [![Schreibtisch mit Wachbuch und Bildschirmen](docs/Abend.png)](docs/Abend.png) |

<details>
<summary>Ausflug zum Kanal und in den Stadtpark</summary>

| Am Wasser | Stadtpark |
| --- | --- |
| [![Uferpromenade](docs/Kanal.png)](docs/Kanal.png) | [![Seerosen und Schilf](docs/Teich.png)](docs/Teich.png) |
| [![Brunnen mit Ringskulptur](docs/Brunnen.png)](docs/Brunnen.png) | [![Fahrt auf der Brücke bei Regen](docs/Bruecke.png)](docs/Bruecke.png) |

</details>

## Aktualisieren und weitergeben

Der **Sicherheit Nord Simulator** hieß früher **Nordwache**. Ordner, Dateinamen und Downloadadresse bleiben gleich, damit die alte Version das Update findet. Dienststände seit 2.1 bleiben lesbar. Liegt ein alter Speicherpunkt nach dem Umbau in einer Wand oder einem Möbelstück, wählt das Spiel eine freie Position in der Nähe.

Ab Version 2.1 wählst du **Teilen & Updates → Update-Programm öffnen → Updates suchen**. Erst nach Bestätigung installiert das Programm eine neuere Version. Es prüft die Paketsignatur und sichert die bisherige Fassung. Alternativ kannst du eine bereits heruntergeladene Update-ZIP auswählen. Für Version 2.0 entpackst du die aktuelle ZIP in einen eigenen Ordner.

Zum Weitergeben kannst du den [dauerhaften Spiellink](https://github.com/matteohaudenschild/Nordwache/releases/latest/download/Nordwache-Windows-x64.zip) schicken oder im Spiel **ZIP erstellen** wählen. Deine Spielstände, Einstellungen und Fotos bleiben lokal. Wer am Projekt weiterarbeiten möchte, braucht das [Quellarchiv](https://github.com/matteohaudenschild/Nordwache/archive/refs/heads/main.zip).

<details>
<summary>Update-Programm ansehen</summary>

![Ansicht der Update-Verwaltung](docs/Updates.png)

</details>

## Am Spiel weiterarbeiten

Für die Arbeit ohne GitHub-Konto genügt die ZIP. Entpacke das [Quellprojekt](https://github.com/matteohaudenschild/Nordwache/archive/refs/heads/main.zip) oder klone das Repository.

```powershell
git clone https://github.com/matteohaudenschild/Nordwache.git
cd Nordwache
```

Öffne **project.godot** in **Godot 4.7.2** und starte mit **F5**. Die Welt baut sich beim Start aus den mitgelieferten Ressourcen auf. Für Skriptänderungen reicht Godot. Die [Projektübersicht](Projekt.txt) zeigt, wo sich die einzelnen Spielsysteme befinden.

In der [Werkstatt](Werkstatt/README.md) findest du das [Blender-Modell](Werkstatt/Revier21.blend), die gesonderte Fahrzeugstudie für Unreal Engine 5.9, die Modellgeneratoren und Tests für Fahrverhalten, Bedienung und komplette Schichten. In [Fahrwerk.gd](code/Fahrwerk.gd), [Antrieb.gd](code/Antrieb.gd) und [Bremse.gd](code/Bremse.gd) sind Ansätze aus [Godot Easy Vehicle Physics](https://github.com/DAShoe1/Godot-Easy-Vehicle-Physics/tree/c392257f54f6ca537dc10bc5badad0c060f18982) in das Fahrmodell des Spiels eingebaut. Die [MIT-Lizenz](Werkstatt/Lizenz-GEVP.txt) liegt bei.

### Windows-Build

Für die C++-Generatoren und den Export brauchst du Windows x64, LLVM-MinGW mit `clang++.exe` und `llvm-windres.exe`, CMake ab 3.24 und Ninja im Suchpfad. Verwende den Godot-Editor und die Windows-Release-Vorlage derselben Godot-Version. Passe die beiden Beispielpfade in PowerShell an.

```powershell
$env:GODOT4 = 'C:\Godot\Godot_v4.7.2-stable_win64.exe'
$env:GODOT_WINDOWS_TEMPLATE = 'C:\Godot\templates\windows_release_x86_64.exe'
.\Bauen.cmd --eigenstaendig
.\.build\windows\Nordwache.exe --headless --log-file selbsttest.log -- --selbsttest
```

Bei einer eigenständigen Kopie landet das Spiel in `.build\windows`. Der Selbsttest spielt drei Schichten und prüft das freie Spiel. Das Protokoll endet bei Erfolg mit **Selbsttest OK**. Die Generatoren überschreiben die erzeugten Dateien in `art`. Weitere Hinweise zu [Update-Programm und Veröffentlichung](Verteilung/README.md) stehen im Unterordner `Verteilung`.

## Szenario und Quellen

Sicherheit Nord Simulator ist ein inoffizielles, fiktives Spiel ohne Verbindung zu den dargestellten Unternehmen oder diplomatischen Vertretungen. Gebäudeinneres, Stadtplan, Personen und Arbeitsabläufe sind erfunden. Das Spiel enthält simulierte Waffengewalt. Die verwendeten Materialien, Schriften, Modelle und Programme sind in [Lizenzen.txt](Lizenzen.txt) aufgeführt.
