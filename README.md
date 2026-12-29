# Nordwache

**Objektschutz-Simulator für Windows 10 und 11 · x64 · Deutsch · Einzelspieler**

[**Spiel herunterladen**](https://github.com/matteohaudenschild/Nordwache/releases/latest/download/Nordwache-Windows-x64.zip)  ·  [Versionen und Änderungen](https://github.com/matteohaudenschild/Nordwache/releases)  ·  [Spielanleitung](docs/Spielanleitung.txt)

![Dienstwagen vor dem Eingang der fiktiven Botschaft in Nordwache](docs/Vorschau.png)

Als **Nord 21** übernimmst du den Objektschutz bei Sicherheit Nord. Du meldest dich bei der Leitstelle, prüfst Besucher, bedienst das Tor, kontrollierst Kamerabilder und dokumentierst die Übergabe. Im freien Spiel kannst du das Viertel zu Fuß oder mit dem Dienstwagen erkunden.

## Losspielen

1. Lade die [Windows-ZIP](https://github.com/matteohaudenschild/Nordwache/releases/latest/download/Nordwache-Windows-x64.zip) herunter. Der grüne GitHub-Knopf **Code** führt zum Quellprojekt.
2. Wähle im Windows-Explorer **Alle extrahieren**. Lass alle fünf Dateien im selben Ordner.
3. Starte **Nordwache.exe**. Wähle eine Schicht und melde dich mit **R** bei der Leitstelle. Für eine Fahrt ohne Auftrag wähle **Freies Spiel** und steige mit **E** am Dienstwagen ein.

Das Spiel läuft offline. Auf langsameren Rechnern hilft die Grafikstufe „Schnell“. Bei selbst erstellten Programmen kann Windows einen unbekannten Herausgeber anzeigen.

| Taste | Funktion |
| --- | --- |
| WASD und Maus | Bewegen und umsehen |
| E | Interagieren oder ein- und aussteigen |
| Umschalt und Leertaste | Sprinten und springen |
| M | Karte öffnen, im freien Spiel ein Ziel wählen |
| C | Im Wagen die Kamera wechseln |
| F4 | Regen ein- oder ausschalten |
| F1 | Vollständige Tastenbelegung lesen |

| Am Kanal | Streife im Regen |
| --- | --- |
| [![Stadt am Kanal](docs/Kanal.png)](docs/Kanal.png) | [![Unterwegs im Regen](docs/Regen.png)](docs/Regen.png) |

## Aktualisieren und weitergeben

Ab Version 2.1 wählst du im Hauptmenü **Teilen & Updates → Update-Programm öffnen → Updates suchen**. Erst nach deiner Bestätigung installiert das Programm eine neuere Version. Es prüft das signierte Paket und sichert die bisherige Installation. Du kannst auch eine bereits heruntergeladene ZIP auswählen.

Für den Umstieg von Version 2.0 entpackst du die neue Windows-ZIP in einen eigenen Ordner. Spielstände und Einstellungen bleiben im Windows-Benutzerkonto. Mit **ZIP erstellen** verpackst du die freigegebenen Spieldateien ohne deine Spielstände. Der [Downloadlink](https://github.com/matteohaudenschild/Nordwache/releases/latest/download/Nordwache-Windows-x64.zip) führt immer zur neuesten stabilen Windows-Version.

<details>
<summary>Update-Programm ansehen</summary>

![Ansicht der Update-Verwaltung](docs/Updates.png)

</details>

## Quellprojekt starten

Klonen oder das Quellarchiv der gewünschten Version entpacken. Die fertigen Modelldaten, Materialien und Sounds sind enthalten.

```powershell
git clone https://github.com/matteohaudenschild/Nordwache.git
cd Nordwache
```

Öffne **project.godot** in **Godot 4.7.2** und starte mit **F5**. Die Szene baut sich beim Start auf. Für Skriptänderungen brauchst du keinen C++-Compiler. In [Projekt.txt](Projekt.txt) findest du eine Übersicht der Spielsysteme und C++-Generatoren.

### Windows-Build

Für die Modellgeneratoren und den Export brauchst du Windows x64, LLVM-MinGW mit `clang++.exe` und `llvm-windres.exe`, CMake ab 3.24 und Ninja im Suchpfad. Verwende den Godot-Editor und die Windows-Release-Vorlage derselben Godot-Version. Passe die beiden Beispielpfade in PowerShell an.

```powershell
$env:GODOT4 = 'C:\Godot\Godot_v4.7.2-stable_win64.exe'
$env:GODOT_WINDOWS_TEMPLATE = 'C:\Godot\templates\windows_release_x86_64.exe'
.\Bauen.cmd
.\.build\windows\Nordwache.exe --headless --log-file selbsttest.log -- --selbsttest
```

Bei einer eigenständigen Kopie landet das Spiel in `.build\windows`. Der Selbsttest spielt drei Schichten und prüft das freie Spiel. Das Protokoll endet bei Erfolg mit **Selbsttest OK**. Die Generatoren überschreiben die erzeugten Dateien in `art`. Weitere Hinweise zu [Update-Programm und Veröffentlichung](Verteilung/README.md) stehen im Unterordner `Verteilung`.

## Szenario und Quellen

Nordwache ist ein inoffizielles, fiktives Spiel ohne Verbindung zu den dargestellten Unternehmen oder diplomatischen Vertretungen. Gebäudeinneres, Stadtplan, Personen und Arbeitsabläufe sind erfunden. Das Spiel enthält simulierte Waffengewalt. Die verwendeten Materialien, Schriften, Modelle und Programme sind in [Lizenzen.txt](Lizenzen.txt) aufgeführt.
