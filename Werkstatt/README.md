# Modelle und Tests

Zum Bearbeiten des Spiels reichen die mitgelieferten Ressourcen und Godot 4.7.2. Öffne im Projektstamm **project.godot** und drücke **F5**. Alle folgenden Schritte sind optional. Die Befehle sind für PowerShell 7 auf Windows x64 gedacht und beginnen im Projektstamm.

## Das Dienstfahrzeug in Blender bearbeiten

[Revier21.blend](Revier21.blend) enthält den Wagen samt sechs eingebetteten Bildern, Beleuchtung und einer Studiokamera. Öffne die Datei in Blender 4.5 LTS. Die Karosserie hat eine eigene UV-Karte für die Beklebung. **F12** rendert die Studioansicht. Die Spielfassung erzeugt das Skript [Fahrzeuge.py](Fahrzeuge.py) aus den Ausgangsmodellen. Änderungen an der Studiokopie allein erscheinen daher noch nicht im Spiel.

![Dienstwagen in der Studiobeleuchtung von Blender](../docs/Modell.png)

*Studiobild aus Blender. [So sieht der Wagen im laufenden Spiel aus](../docs/Vorschau.png).*

| Änderung | Zuständige Datei |
| --- | --- |
| Beschriftung, Nummernschilder, Tacho | `cpp/Flotte.hpp`, `cpp/Skalen.hpp` |
| UV-Projektion, Räder, Anbauteile und Modellstufen | `Werkstatt/Fahrzeuge.py` |
| Scheinwerfereinsätze, Rückleuchten, Kühlergitter und Reifenprägung | `cpp/Optik.hpp` |
| Vereinfachte Fahrzeugmodelle für weite Entfernungen | `cpp/Fernwagen.hpp` |
| Cockpit, Lenkrad und Bedienelemente | `cpp/Lichter.hpp`, `cpp/Innenraum.hpp`, `code/Lenksaeule.gd` |
| Radstand, Masse, Lenkung und Bremsen | `code/Fahrwerk.gd` |
| Lack, Dellen, Glas und Nässe | `code/Fahrzeug.gdshader`, `code/Scheiben.gdshader` |
| Türen, Scheibenkontakt und Blick | `code/Verkehr.gd`, `code/Scheibenkontakt.gd`, `code/Blick.gd` |
| Lichtkegel und Regen auf Markierungen | `code/Fahrlicht.gdshader`, `code/Wasserfilm.gdshaderinc` |
| Funkgerät und Kontrollpunkte | `cpp/Handfunk.hpp`, `code/Handfunk.gd`, `code/Schicht.gd` |
| Wachraum, Bildschirme und Tastatur | `cpp/Wachplatz.hpp`, `cpp/Tasten.hpp`, `code/Wachpult.gd` |
| Bäume, Fahrräder und Stadtmobiliar | `Werkstatt/Kiez.py`, `code/Kiez.gd` |
| Baumroste, Laub und Gras | `cpp/Stadtgruen.hpp`, `code/Gras.gdshader` |
| Teich, Brunnen und Wasserstrahlen | `cpp/Garten.hpp`, `code/Becken.gdshader`, `code/Strahl.gdshader` |

## Modelldaten neu erzeugen

Die getestete Werkzeugkette besteht aus Blender 4.5.18 LTS, gltfpack 1.3, Node.js 24 und PowerShell 7. Der erste Lauf braucht Internetzugang. Beim nächsten Lauf verwendet das Skript die bereits geprüften Dateien. Die Dateipfade im Beispiel lassen sich durch eigene Pfade ersetzen.

```powershell
.\Werkstatt\Nachbauen.ps1 -Blender 'C:\Program Files\Blender Foundation\Blender 4.5\blender.exe' -Gltfpack 'C:\Tools\gltfpack.exe' -Node 'node.exe'
```

[Modelle.json](Modelle.json) benennt die benötigten CC0-Modelle von [tevy.dev](https://tevy.dev/) und ihre SHA-256-Prüfsummen. Das Skript prüft auch den verwendeten [Basis-Universal-Transcoder](https://github.com/BinomialLLC/basis_universal). [gltfpack](https://github.com/zeux/meshoptimizer/tree/master/gltf) erzeugt lesbare Geometrie und reduzierte Modellstufen. Danach extrahiert `Karten.cjs` die Materialkarten. Blender schreibt die Modelle in das lokale Spielformat.

- In `.build\Werkstatt\Ausgabe\art` liegen die drei Spielressourcen `fuhrpark.nord`, `kiez.nord` und `reifen_normal.png`. Mit dem zusätzlichen Schalter `-Uebernehmen` ersetzt das Skript diese drei Dateien im Projekt.
- Unter `.build\Werkstatt\Modelle` entstehen die Blender-Datei und zwei GLB-Fassungen. Die zusammengefasste Fassung für das Unreal-Studio heißt `Revier21_Studio.glb`.
- Nach Änderungen an den C++-Texturgeneratoren zuerst mit `Bauen.cmd --eigenstaendig` die Texturen neu erzeugen. Danach die Modelle neu aufbauen. Für einen Spieltest reicht dann F5. Für die EXE erneut bauen.

### Bewegliche Bauteile

Die Fahrzeugdaten enthalten neben der Karosserie die Drehpunkte der Räder und die Kurven der Wischer. Die Seitenfenster und Teile der Lenksäule tragen Materialkennungen für die Bewegung. Der Blender-Export berechnet auch den Abstand zum nächsten Karosseriespalt. Ändere das Format nur zusammen mit `code/Fuhrpark.gd`, `code/Fahrzeug.gdshader` und `code/Scheiben.gdshader`. Mit `Wischfeld.gd` prüfst du den Verlauf des Wischblatts. `Spaltmass.gd` bewegt die Kamera in Bruchteilen eines Pixels über die Türfugen.

## Spiegelungen nach einem Stadtumbau erneuern

[Umfeld.gd](Umfeld.gd) nimmt die Umgebung an vier Punkten der Spielwelt auf. Pro Punkt entstehen bei Tag und am Abend sechs Blickrichtungen. Die 48 Ansichten werden zu acht Bildern mit je 1152 × 768 Pixeln zusammengefügt. Nur die statische Kulisse gehört in diese Aufnahmen. Fahrzeuge und Menschen kommen erst zur Laufzeit hinzu.

Die Datei `art/umwelt.nord` liegt im Projekt. Nach einem Umbau der Häuser kannst du sie mit Godot und einem Grafiktreiber neu aufnehmen. Schließe vor dem Ersetzen das laufende Spiel. Der folgende Aufruf setzt einen ersten Projektimport mit Godot voraus.

```powershell
$env:GODOT4 = 'C:\Godot\Godot_v4.7.2-stable_win64.exe'
$ziel = New-Item -ItemType Directory -Force -Path '.build\Umfeld'
$programm = (Resolve-Path '.\Werkstatt\Umfeld.gd').Path
& $env:GODOT4 --rendering-method gl_compatibility --rendering-driver opengl3_angle --resolution 400x225 --disable-vsync --audio-driver Dummy --path . --script $programm -- $ziel.FullName bilder
if ($LASTEXITCODE) { throw 'Umgebung konnte nicht aufgenommen werden.' }
```

Prüfe die PNG-Dateien in `.build\Umfeld`. Übernimm danach die Datei mit `Copy-Item -LiteralPath '.build\Umfeld\umwelt.nord' -Destination '.\art\umwelt.nord' -Force`. Wind und Grafiktreiber können einzelne Pixel ändern. Der normale Windows-Build verwendet die mitgelieferte Aufnahme. In der Spielwelt ordnet `code/Stadtlicht.gdshaderinc` die Ansichten den Fahrzeugen zu. Für nasse Straßen und Wasser projiziert `code/Spiegelort.gdshaderinc` das jeweils letzte Spiegelbild beim Schwenken auf die Fläche.

## Fahrzeug in Unreal Engine prüfen

Die [Unreal-Projektvorlage](Unreal/Revier21.uproject) dient der Prüfung des Dienstwagens. Darin entsteht eine eigene Szene mit Fahrzeug, Boden, Licht und Kamera. Die spielbare Stadt und die Schichten laufen in Godot. Die Vorlage enthält keine lokalen Editor- oder Cache-Dateien.

```powershell
$env:UE_EDITOR = 'C:\Epic Games\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe'
.\Werkstatt\Unreal.ps1 -Oeffnen
```

Der Aufruf legt eine neue Arbeitskopie unter `.build\UE-…\Revier21` an. Das Skript importiert `Unreal\Modelle\Revier21.glb`, speichert die Karte und öffnet sie zur Prüfung in einem zweiten Editorprozess. Es prüft Dateihash, Maße, Geometrie, Materialien und Kollisionsform. Ohne `-Oeffnen` bleibt der Editor nach der Prüfung geschlossen. Die Prüfung verwendet Direct3D 11 und für diese beiden Prozesse englische Testtexte. Die Sprache der normalen Editoroberfläche bleibt unverändert.

Der Bericht `Fahrzeug.json` und die Protokolle stehen neben der kopierten `.uproject`. Öffne zum Weiterarbeiten diese Kopie. Ein weiterer Aufruf des Skripts legt eine neue an. Um eine eigene Modellfassung zu testen, ersetze vor dem Aufruf `Werkstatt\Unreal\Modelle\Revier21.glb` durch deine zusammengefasste GLB. Die Prüfung erwartet einen Wagen ähnlicher Größe und Detailstufe.

## Spiel prüfen

```powershell
$env:GODOT4 = 'C:\Godot\Godot_v4.7.2-stable_win64.exe'
.\Werkstatt\Testen.ps1
.\Werkstatt\Testen.ps1 -MitDienst -Fuhrpark -Bildschirm -Messung -Fahrtprofil -Verkehr 600 -Hindernisse -Regen
```

Der erste Aufruf testet unter anderem den Fahrzeugwechsel, Insassen, Bremswege, Kollisionen, Lenkung, Einparkhilfe, Eingaben, Speicherstände und Grafikautomatik. `Torwache.gd` prüft die Freigabe und das Schließen beider Tore sowie das Parken am Dienstende. `Kontur.gd` prüft aus allen Winkeln, ob ein runder Poller die vorderen und hinteren Stoßfängerecken berührt. Anschließend berechnet der Test 12.000 Fahrzeugpaare mit vorgegebenem Abstand und wechselnder Orientierung. Der zweite Aufruf ergänzt drei vollständige Schichten, echte Menübilder, eine Bildratenmessung und zehn simulierte Minuten Verkehr. Mit `-Fuhrpark` prüft er zusätzlich den Ein- und Ausstieg an jedem geparkten und fahrenden Auto im freien Spiel. Die Bildtests verwenden den Grafikmodus des Spiels. Mit `-Kompatibel` wählst du ausdrücklich ANGLE über Direct3D 11. Die Tests schicken simulierte Eingaben an Godot. Ein angeschlossenes Gamepad ist nicht erforderlich.

Zwei Tests vergleichen das Verhalten auf trockener und nasser Straße. `Bremsen.gd` misst den Bremsweg ab 50 km/h und die Drehung mit angezogener Handbremse. `Ausrollen.gd` prüft bei sechs Geschwindigkeiten, ob die Fahrzeuge ohne Antrieb beim Lenken Bewegungsenergie hinzugewinnen. Die Zahlen beschreiben das Spielmodell.

Vier weitere Tests prüfen den Straßenverkehr. `Mitfahrt.gd` vergleicht die Handpositionen mit den Lenkrädern der fünf Privatfahrzeuge und prüft beide Sitzplätze getrennt. `Fremdstoss.gd` lässt einen Wagen in das stehende oder geparkte Fahrzeug rutschen. Der Test vergleicht trockenen und nassen Belag, Bremsung, Überlappungen, Energie und unterschiedliche Zeitschritte. `Bildlauf.gd` prüft die Zwischenbilder von Kamera, Lenkrad, Rädern, Wischern und Fahrwerk. `Radlauf.gd` dreht die gebauten Reifen in Ein-Grad-Schritten um die Nabe und misst, ob sie gleichmäßig aufliegen. Der Test prüft auch den Wechsel der vier Detailstufen und die Wiederverwendung der Räder an den Stellplätzen.

Die Prüfungen in `Menues.gd` starten das Spiel mit Ladebildschirm. Sie testen unter anderem die Menüführung und den Wechsel zwischen Cockpit und Außenkamera. Beim Wechsel zwischen Kanal, Teich und beiden Springbrunnen prüft das Skript die Höhe der Wasserfläche und die Spiegelkamera. Weitere Prüfungen betreffen nasse Straßen, ein- und ausblendende Tonspuren und den Abbau der Szene mit wartenden Hintergrundaufträgen.

Weitere Prüfungen lassen sich anhand der Dateien im Ordner [Tests](Tests) nachvollziehen.

| Bereich | Geprüftes Verhalten |
| --- | --- |
| `Radkontakt`, `Abgleiten`, `Abstellen` | Tatsächliche Radwege nach einem Stoß, Wandkontakt, Einschlag und Federweg nach dem Aussteigen |
| `Spurtreue`, `Ampelwechsel`, `Ausweichen` | Rollbögen, Gelbentscheidung, Gegenverkehr und Rückkehr auf die Fahrspur |
| `Markierungen`, `Vorrang` | Übereinstimmung der 57 Übergänge mit den erzeugten Dreiecken, freier Gehweg und Überqueren zu Fuß |
| `Pedale`, `Rangieren`, `Beleuchtung` | Überlappende Gas- und Bremsbefehle, beide Parkhilfen und Leuchtweite |
| `Blickkontakt`, `Fahrzeugwahl`, `Anhalteweg`, `Haltezeichen` | Sichtlinie, Anhalten, Blickkontakt, Seitenscheibe, Übernahme und Weiterfahrt |
| `Schichtstart`, `Anlieferung`, `Handgeraet` | Wiederverwendung der Gäste, Lieferfahrt mit Tor und Funkgerät |
| `Spiegel`, `Fenster`, `Pult` | Abgebildete Gegenstände in Außen- und Fassadenspiegeln sowie Kamerabilder der Wache |
| `Nahlicht`, `Bildflaeche`, `Spaltmass` | Schatten im Nahbereich, Bild und Bedienelemente im gleichen Frame sowie gleichmäßige Karosseriefugen |

`-Hindernisse` versetzt im Verkehrstest drei Autos in die Fahrbahn. `-Regen` wählt dafür nasse Straßen. `-Fahrtprofil` misst den zeitlichen Abstand der Einzelbilder bei Fahrten, im Wachraum und bei Wetterwechseln. Die Auflösung der 3D-Ansicht lässt sich unabhängig von Menüs und Schrift ändern. Das Fahrprofil verwendet für den Vergleich eine feste Auflösung. Der Messlauf mit `-Messung` ist weiterhin separat verfügbar.

Auf Vulkan rechnet Godot das Licht in linearen Farbwerten. `code/Farbraum.gdshaderinc` passt die von Hand gewählten Farben und Vertexfarben daran an. Der Kompatibilitätsmodus übernimmt die sRGB-Werte direkt. Die nassen Bodenmaterialien und die Fahrbahnfarbe erhalten dasselbe Bild der Regenkamera. Bäume sind darin selbst sichtbar und dürfen das Bild nicht als Eingabe verwenden.

In Godot 4.7.2 kann das [Beenden mit wartenden Hintergrundaufträgen](https://github.com/godotengine/godot/issues/126038) hängen bleiben. Beim Abbau der Spielwelt wartet `Spiel.gd` daher auf einen letzten Auftrag mit derselben Priorität.

Die Tests laufen mit getrennten Testdaten. Die Bildratenmessung startet auf **Ausgewogen** und fordert ein Fenster mit 1152 × 648 Pixeln an. Bei kleinen Bildschirmen kann das Fenster schmaler sein. Die tatsächliche Größe steht unter „Aufbau“ in `Messung.log`. Andere Programme und die Auslastung der Grafikkarte beeinflussen die Ergebnisse. Die Protokolle stehen in `.build\Protokolle`.
