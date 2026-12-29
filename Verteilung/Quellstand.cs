using System;
using System.IO;
using System.Text;
using System.Linq;
using System.Diagnostics;
using System.Text.RegularExpressions;

namespace Nordwache
{
    internal static partial class Verwaltung {
        static readonly string git=Path.Combine(ausgabe,"Tools","Git","cmd","git.exe");
        static string Git(string args){
            var pi=Prozess(git,args,projekt);
            pi.RedirectStandardOutput=true;
            pi.RedirectStandardError=true;
            pi.StandardOutputEncoding=utf8;
            pi.StandardErrorEncoding=utf8;
            pi.EnvironmentVariables["GIT_TERMINAL_PROMPT"]="0";
            using(var t=Process.Start(pi)){
                var lesen=t.StandardOutput.ReadToEndAsync();
                var fehler=t.StandardError.ReadToEndAsync();
                t.WaitForExit();
                if(t.ExitCode!=0)throw new IOException("Git meldet einen Fehler. "+fehler.Result.Trim());
                return lesen.Result.TrimEnd();
            }
        }
        static bool QuellstandAnzeigen(){
            if(Git("branch --show-current")!="main")throw new IOException("Wechsle zuerst auf den Zweig main.");
            var status=Git("-c core.quotepath=false status --short");
            Titel("QUELLSTAND   /   main");
            Zeile("Letzter lokaler Commit   "+Git("log -1 --oneline"));
            if(status!=""){
                Zeile("Lokal geänderte Dateien");
                Console.WriteLine(status);
                Zeile("Mit ?? markierte Dateien sind nicht im Git-Projekt und bleiben lokal.");
                Zeile("Neue Spielinhalte vorher mit Git hinzufügen.");
                Zeile("Alle Änderungen an erfassten Dateien werden als neuer Stand gesichert.");
            }
            Zeile("Die Git-Historie von main geht an "+GitHub.Repo+".");
            return Frage("Zum Einbeziehen des Quellcodes CODE eingeben").ToUpperInvariant()=="CODE";
        }
        static string QuellstandSenden(string tag){
            string status=Git("status --short --untracked-files=no");
            if(status!=""){
                var dateien=Git("-c core.quotepath=false diff --name-only HEAD").Split('\n');
                if(dateien.Any(f=>Regex.IsMatch(f,@"(?i)(^|/)(\.env($|\.)|export_credentials\.cfg$)|\.(dpapi|exe|dll|pfx|pem|key|save|log|zip)$")))
                    throw new InvalidDataException("Im Git-Stand befinden sich unpassende Dateien. Prüfe die Dateiliste.");
                Git("-c user.name=Nordwache -c user.email=noreply@localhost commit -a -m "+Q("Sicherheit Nord Simulator "+tag));
            }
            var sha=Git("rev-parse HEAD");
            if(!Regex.IsMatch(sha,@"\A[0-9a-f]{40}\z"))throw new InvalidDataException("Ungültiger Git-Stand.");
            var remote="https://github.com/"+GitHub.Repo+".git";
            // Git nutzt gh für genau diesen Push. Es wird keine globale Konfiguration ersetzt.
            var helper=gh.Replace('\\','/');
            if(helper.IndexOf('\'')>=0)throw new IOException("Der Werkzeugpfad enthält ein Hochkomma. Bitte nutze Git direkt.");
            Git("-c credential.helper= -c "+Q("credential.helper=!'"+helper+"' auth git-credential")+" push "+Q(remote)+" HEAD:refs/heads/main");
            var online=CLI("api repos/"+GitHub.Repo+"/commits/main --jq .sha");
            if(online!=sha)throw new IOException("Der Quellstand auf GitHub stimmt noch nicht mit dem lokalen Stand überein.");
            Zeile("Quellstand bestätigt. "+sha.Substring(0,8));
            return sha;
        }
    }
}
