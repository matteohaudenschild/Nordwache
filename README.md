# Sicherheit Nord Simulator

**Objektschutz in Berlin · Einzelspieler · Deutsch · Windows x64**

[**Spiel herunterladen**](https://github.com/matteohaudenschild/Nordwache/releases/latest/download/Nordwache-Windows-x64.zip)  ·  [Quellprojekt als ZIP](https://github.com/matteohaudenschild/Nordwache/archive/refs/heads/main.zip)  ·  [Spielanleitung](docs/Spielanleitung.txt)  ·  [Versionen](https://github.com/matteohaudenschild/Nordwache/releases)

![Dienstwagen und Eingang der Botschaft im Spiel](docs/Vorschau.png)

Als **Nord 21** übernimmst du den Dienst vor der Botschaft des Königreichs Saudi-Arabien. Wer steht auf der Terminliste? Ist die Einfahrt frei? Was gehört ins Wachbuch? In der Früh- oder Spätschicht entscheidest du am Tor, gehst auf Kontrollgang und fährst Streife. Im freien Spiel kannst du das ganze Viertel ohne Dienstaufträge erkunden.

## Deine erste Fahrt

1. Lade die [Windows-ZIP](https://github.com/matteohaudenschild/Nordwache/releases/latest/download/Nordwache-Windows-x64.zip) herunter. Wähle im Explorer **Alle extrahieren** und lass die fünf Dateien zusammen.
2. Starte **Nordwache.exe** und wähle **Freies Spiel**. Geh zum weiß-petrolfarbenen Dienstwagen und drücke **E**.
3. Drücke **M** und wähle zum Beispiel das Südufer. Auf dem Bildschirm im Cockpit siehst du die Route. Gib mit **W** Gas. Mit **S** bremst du und legst nach dem Anhalten den Rückwärtsgang ein.

Für den bewerteten Dienst wählst du stattdessen **Dienst antreten**. Melde dich mit **R** bei der Leitstelle und sprich mit der ersten Person am Tor. Deine Schicht wird automatisch gespeichert.

Das Spiel läuft offline unter Windows 10 und 11. Du brauchst weder ein GitHub-Konto noch einen Editor. Windows kann beim ersten Start einen unbekannten Herausgeber anzeigen. Die Paketprüfung ist unabhängig von der Windows-Herausgebersignatur.

| Tasten | Im Spiel |
| --- | --- |
| WASD und Maus | Bewegen, fahren und umsehen |
| E | Interagieren, einen fahrenden Wagen anhalten oder an der Tür einsteigen |
| Umschalt und Leertaste | Sprinten und springen |
| C und N | Kamera wechseln und im Dienstwagen zwischen Navi und Funk umschalten |
| 1, 2 und 3 im Wagen | Links blinken, rechts blinken und Warnblinker |
| Leertaste und H im Wagen | Handbremse und Hupe |
| M und Tab | Karte und Wachbuch |
| F1, F2 und F4 | Tastenbelegung, Anzeigen und Wetter |
| Esc | Pause und Einstellungen |

Auch Gamepads werden unterstützt. Mit **F1** findest du die Belegung. Für langsamere Rechner wähle **Ausgewogen** mit eingeschalteter Grafikautomatik oder **Schnell**. Unter **Einstellungen → Kamera und Leistung** kannst du Sichtfeld, Kamerabewegung, Lenkgeschwindigkeit, VSync und Bildrate anpassen.

Auf geeigneten Grafikkarten verwendet das Spiel **Vulkan**. Beim ersten Start und nach einem Treiberwechsel kann die Vorbereitung einige Minuten dauern. Zeigt das Spiel Grafikfehler, kannst du im entpackten Ordner über PowerShell den Kompatibilitätsmodus testen.

```powershell
.\Nordwache.exe --rendering-method gl_compatibility --rendering-driver opengl3_angle
```

## Neu in Version 3.1

**Zu zweit unterwegs**

In 20 der 51 fahrenden Autos sitzt eine zweite Person. Wer fährt, greift beim Lenken an den Lenkradkranz. Beim Bremsen geben beide Oberkörper etwas nach. Wenn du das Auto übernimmst, gehen die bisherigen Insassen zum Gehweg.

**Bremsen und Lenken**

Mit **S** bremst du bei Vorwärtsfahrt an allen vier Rädern. Lässt du die Taste beim Anhalten los, bleibst du stehen. Hältst du sie weiter gedrückt, fährt der Wagen nach einer kurzen Pause rückwärts. Die **Leertaste** sperrt nur die Hinterräder. In der Kurve kann das Heck dabei ausbrechen. Beim Rangieren folgen die Räder unterschiedlich engen Bögen.

**Seitenaufprall und Haftung**

Ein rutschender Wagen kann dein Auto selbst im Stand verschieben. Auch nach dem Aussteigen bleibt es ein Hindernis. Wie weit es nach einem Stoß rutscht, hängt von Anstellwinkel, Masse, Bremse und Nässe ab. Der Einstieg ist erst nach dem Ausrollen möglich.

**Fahrzeugdetails und Sicht**

Beim Vorbeifahren spiegeln sich die Häuser im Lack und in den Scheiben. Auf nassem Asphalt und im Kanal folgen die Reflexionen dem Blickwinkel. Einbauteile wie Radnaben, Kühlergitter und Leuchten sitzen auf der Karosserie des jeweiligen Modells. Aus der Nähe erkennst du die Prägung in den Reifenflanken. Räder, Federung, Lenkrad und Scheibenwischer bewegen sich auch zwischen den Physikschritten.

**Rundgang im Stadtpark**

Vom Ufer des Teichs siehst du die Bäume zwischen Seerosen und Schilf im Wasser. An den Springbrunnen breiten sich Wellen dort aus, wo die Strahlen auftreffen. Auf dem Weg zurück zum Tor liegen Blätter auf dem Pflaster und zwischen den Streben der Baumroste.

## Unterwegs im Viertel

- **Fahrzeugwechsel**

  Schau vom Gehweg aus auf einen fahrenden Wagen. Mit **E** bittest du ihn anzuhalten. Geh an die Tür und drücke erneut **E**. Die bisherigen Insassen steigen aus. Bei Übernahme eines fremden Wagens wechselt eine bewertete Schicht ins freie Spiel.
- **Fahrgefühl**

  Ein Kompaktwagen reagiert anders als ein Transporter. Lenkung, Radstand, Masse, Federung und Reifenhaftung beeinflussen die Fahrt. Auf nassem Asphalt verlängert sich der Bremsweg. Stöße können andere Wagen verschieben und Dellen im Blech hinterlassen.
- **Cockpit**

  Die Instrumente, das Navi, die Spiegel und die Rückfahrkamera arbeiten während der Fahrt. Die Leitlinien folgen dem Einschlag der Vorderräder. Drei Sensoren warnen bei Hindernissen hinter dem Wagen.
- **Straßenverkehr**

  Bis zu 51 Fahrzeuge fahren auf elf Rundstrecken. Ampeln, abbiegende Fahrzeuge und Fußgänger an Überwegen gehören zum Stadtverkehr. Insassen sind sichtbar und können durch Glas getroffen werden. In der Schicht beendet die Verletzung einer Person die Wertung.

| Besucherkontrolle | Navigation im Cockpit |
| --- | --- |
| [![Besuch am Tor](docs/Kontrolle.png)](docs/Kontrolle.png) | [![Fahrt zum Südufer](docs/Cockpit.png)](docs/Cockpit.png) |
| **Insassen im Verkehr** | **Reifenspuren** |
| [![Fahrer und Beifahrer im Stadtverkehr](docs/Verkehr.png)](docs/Verkehr.png) | [![Dienstwagen bei einem Bremsmanöver](docs/Spuren.png)](docs/Spuren.png) |
| **Am Kanal** | **Spätschicht im Regen** |
| [![Uferpromenade](docs/Kanal.png)](docs/Kanal.png) | [![Streife im Regen](docs/Regen.png)](docs/Regen.png) |
| **Am Parkteich** | **Springbrunnen** |
| [![Schilf und Seerosen am Teich](docs/Teich.png)](docs/Teich.png) | [![Brunnen mit Ringskulptur im Stadtpark](docs/Brunnen.png)](docs/Brunnen.png) |

## Aktualisieren und weitergeben

Der **Sicherheit Nord Simulator** hieß früher **Nordwache**. Ordner, Dateinamen und Downloadadresse bleiben gleich, damit die alte Version das Update findet. Schichtstände aus Version 2.1 bleiben lesbar.

Ab Version 2.1 wählst du **Teilen & Updates → Update-Programm öffnen → Updates suchen**. Erst nach Bestätigung installiert das Programm eine neuere Version. Es prüft die Paketsignatur und sichert die bisherige Fassung. Alternativ kannst du eine bereits heruntergeladene Update-ZIP auswählen. Für Version 2.0 entpackst du die aktuelle ZIP in einen eigenen Ordner.

Zum Weitergeben kannst du den [dauerhaften Spiellink](https://github.com/matteohaudenschild/Nordwache/releases/latest/download/Nordwache-Windows-x64.zip) schicken oder im Spiel **ZIP erstellen** wählen. Deine Spielstände, Einstellungen und Fotos bleiben lokal. Wer am Projekt weiterarbeiten möchte, braucht das [Quellarchiv](https://github.com/matteohaudenschild/Nordwache/archive/refs/heads/main.zip).

<details>
<summary>Update-Programm ansehen</summary>

![Ansicht der Update-Verwaltung](docs/Updates.png)

</details>

## Am Spiel weiterarbeiten

Entpacke das [Quellprojekt](https://github.com/matteohaudenschild/Nordwache/archive/refs/heads/main.zip) oder klone das Repository.

```powershell
git clone https://github.com/matteohaudenschild/Nordwache.git
cd Nordwache
```

Öffne **project.godot** in **Godot 4.7.2** und starte mit **F5**. Die Welt baut sich beim Start aus den mitgelieferten Ressourcen auf. Für Skriptänderungen reicht Godot. Die [Projektübersicht](Projekt.txt) zeigt, wo sich die einzelnen Spielsysteme befinden.

In der [Werkstatt](Werkstatt/README.md) findest du das [Blender-Modell](Werkstatt/Revier21.blend), die gesonderte Fahrzeugstudie für Unreal Engine 5.9, die Modellgeneratoren und Tests für Fahrverhalten, Bedienung und komplette Schichten.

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
