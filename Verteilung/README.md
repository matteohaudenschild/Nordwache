# Updates und Veröffentlichung

**Sicherheit Nord Simulator** verwendet den bisherigen technischen Paketnamen `Nordwache`, damit auch Version 2.1 das nächste Update erkennt.

Im [Windows-Download](https://github.com/matteohaudenschild/Nordwache/releases/latest/download/Nordwache-Windows-x64.zip) ist das Update-Programm bereits enthalten. Öffne im Spiel **Teilen & Updates** oder starte **Nordwache-Update.exe** direkt. Beim Spielen ist keine Verbindung zu GitHub nötig.

## Programme selbst kompilieren

Führe in einer Windows-x64-Umgebung mit .NET Framework 4.8 im Projektstamm `Verteilung\Bauen.cmd` aus. Die Programme entstehen in `.build\werkzeug`. Das Skript liest die Version aus `project.godot` und verwendet den mit Windows gelieferten Framework-Compiler. Es erstellt keine Veröffentlichung und braucht keine Anmeldung.

| Datei | Aufgabe |
| --- | --- |
| `Fenster.cs` | Fenster zum Prüfen, Installieren und Teilen |
| `GitHub.cs` | Abfrage der letzten stabilen Version und Download |
| `Paket.cs` und `Vertrauen.cs` | Dateiliste, Paketprüfung, Sicherung und Installation |
| `Freigabe.cs` | Lokale Paketfreigabe durch den Herausgeber |
| `Verwaltung.cs`, `Quellstand.cs` und `Veroeffentlichen.cs` | Windows-Build, Git und GitHub Releases |

Das Spiel lässt sich einzeln starten. Ein selbst kompilierter Build gehört zu keiner signierten Veröffentlichung. Das Update-Programm akzeptiert nur vollständige Pakete, die mit dem zu `PublicKey.txt` passenden Schlüssel freigegeben wurden. Die Paketsignatur ist unabhängig von der Windows-Herausgeberanzeige.

## Aufbau einer Veröffentlichung

Die stabile Version erhält einen Git-Tag nach dem Muster `v3.0.0`. Unter **Releases** liegen `Nordwache-Windows-x64.zip` und `Nordwache-Windows-x64.zip.sha256`. Die ZIP enthält genau diese fünf Dateien im Unterordner `Nordwache`.

- `Nordwache.exe`
- `Nordwache-Update.exe`
- `Spielanleitung.txt`
- `Lizenzen.txt`
- `Nordwache.manifest`

Die Manifestdatei enthält Version, Dateigrößen, SHA-256-Prüfsummen und die Signatur. Zum Installieren muss die Version neuer als die lokale Version sein. Die Überprüfung findet vor dem Austausch statt. Spielstände liegen im Windows-Benutzerkonto.

## Hinweise zum Herausgeberwerkzeug

`Nordwache-GitHub.exe` gehört zur lokalen Entwicklungsumgebung des Herausgebers. Es erwartet neben sich die Ordner `Projekte\Nordwache`, `Nordwache`, `Teilen`, `Tools\Git` und `Tools\GitHub`. Es veröffentlicht nur nach interaktiver Bestätigung und mit den passenden Berechtigungen. Der Herausgeber verwendet die im Verzeichnis `Verteilung` enthaltenen Quellen, die Dokumente aus dem Projekt und die lokale Godot-Werkzeugkette. Private Schlüssel und GitHub-Zugangsdaten gehören weder in die ZIP noch in das Repository.

Für einen eigenständigen Fork sind ein eigenes Ziel in `Repository.txt` und ein eigener Freigabeschlüssel erforderlich. Bestehende Installationen der Originalversion beziehen ihre Updates weiterhin aus diesem Projekt.
