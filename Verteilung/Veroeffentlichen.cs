using System;
using System.IO;
using System.Linq;
using System.Diagnostics;
using System.Text;
using System.Web.Script.Serialization;
using System.Collections.Generic;

namespace Nordwache
{
    internal static partial class Verwaltung
    {
        static readonly JavaScriptSerializer json=new JavaScriptSerializer{MaxJsonLength=12*1024*1024};
        static string CLI(string args,bool optional=false,string eingabe=null){
            var pi=Prozess(gh,args,ausgabe);
            pi.RedirectStandardOutput=true;
            pi.RedirectStandardError=true;
            pi.StandardOutputEncoding=utf8;
            pi.StandardErrorEncoding=utf8;
            pi.RedirectStandardInput=eingabe!=null;
            pi.EnvironmentVariables["GH_PROMPT_DISABLED"]="1";
            using(var t=Process.Start(pi)){
                var lesen=t.StandardOutput.ReadToEndAsync();
                var fehler=t.StandardError.ReadToEndAsync();
                if(eingabe!=null){
                    var data=utf8.GetBytes(eingabe);
                    t.StandardInput.BaseStream.Write(data,0,data.Length);
                    t.StandardInput.Close();
                }
                t.WaitForExit();
                if(t.ExitCode==0)return lesen.Result.Trim();
                if(optional)return null;
                string msg=fehler.Result.Trim();
                throw new IOException(msg.Length==0?"GitHub konnte den Vorgang nicht ausführen.":msg);
            }
        }
        static void DateiFuerGitHub(string pfad,string anzeige){
            var input=new Dictionary<string,string> {
                {"message","Sicherheit Nord Simulator für Windows bereitstellen"},
                {"content",Convert.ToBase64String(File.ReadAllBytes(pfad))}
            };
            CLI("api --method PUT repos/"+GitHub.Repo+"/contents/"+anzeige+" --input - --silent",false,json.Serialize(input));
        }
        static void Publizieren(){
            Titel("GITHUB   /   VERÖFFENTLICHEN");
            var v=Stand();
            string tag="v"+v,repo=GitHub.Repo,owner=repo.Split('/')[0];
            Zeile("Ziel         "+repo);
            Zeile("Version      "+tag);
            Zeile("Dateien      Windows-ZIP und SHA-256-Prüfsumme");
            Zeile("Ein Git-Quellstand lässt sich zusätzlich hochladen.");
            Zeile("Schlüssel und Spielstände gehören nicht zum Spielpaket.");
            Zeile("Vor dem Hochladen wird die Sichtbarkeit angezeigt.");
            if(Frage("ZIP prüfen und mit GitHub verbinden? [j/N]").ToLowerInvariant()!="j")return;
            Kontrolle();
            string pruefwert=Vertrauen.Hash(archiv);
            if(!File.Exists(gh))throw new FileNotFoundException("Tools\\GitHub\\gh.exe fehlt.");
            var user=CLI("api user --jq .login",true);
            if(string.IsNullOrEmpty(user)){
                Zeile("Melde dich als "+owner+" über den Browser an.");
                Ausfuehren(gh,"auth login --hostname github.com --web --git-protocol https --skip-ssh-key",ausgabe);
                user=CLI("api user --jq .login");
            }
            if(!string.Equals(user,owner,StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("Angemeldet als "+user+". Bitte bei GitHub CLI das Konto "+owner+" verwenden.");
            string name=CLI("api repos/"+repo+" --jq .full_name",true);
            bool neu=name==null;
            bool privat;
            if(neu) {
                Zeile("Unter diesem Namen ist kein Repository erreichbar.");
                Zeile("1   Öffentlich. Jeder mit dem Link kann spielen und Updates abrufen.");
                Zeile("2   Privat. Nur eingeladene Personen haben Zugriff. Manuelle ZIP-Updates.");
                string sicht=Frage("Neues Repository anlegen? [1/2, leer für Abbruch]");
                if(sicht!="1" && sicht!="2")return;
                privat=sicht=="2";
            } else {
                if(!string.Equals(name,repo,StringComparison.OrdinalIgnoreCase))
                    throw new InvalidOperationException("Das Ziel wurde umbenannt. Bitte prüfe die Repository-Adresse.");
                string wert=CLI("api repos/"+repo+" --jq .visibility");
                if(wert!="public" && wert!="private")throw new InvalidOperationException("Sichtbarkeit des Projekts unbekannt.");
                privat=wert=="private";
                if(CLI("release view "+tag+" --repo "+repo+" --json tagName --jq .tagName",true)!=null ||
                   CLI("api repos/"+repo+"/git/ref/tags/"+tag+" --jq .ref",true)!=null)
                    throw new InvalidOperationException(tag+" ist bereits als Release, Entwurf oder Tag vorhanden. Vorhandene Stände werden nicht ersetzt.");
                string last=CLI("api repos/"+repo+"/releases/latest --jq .tag_name",true);
                if(last!=null && last.StartsWith("v") && Vertrauen.VersionLesen(last.Substring(1))>=v)
                    throw new InvalidOperationException("Die letzte Veröffentlichung auf GitHub ist mindestens so neu wie dein Paket.");
            }
            string art=privat?"PRIVAT":"ÖFFENTLICH";
            Titel("SICHERHEIT NORD SIMULATOR  /  "+art);
            Zeile((neu?"Neues Projekt  ":"Projekt  ")+repo);
            Zeile("Freigabe "+tag+"   •   "+(new FileInfo(archiv).Length/1048576d).ToString("0.#")+" MiB");
            if(!privat)Zeile("Das Spiel einschließlich der abgebildeten Namen und Logos wird öffentlich.");
            bool mitCode=false;
            if(Directory.Exists(Path.Combine(projekt,".git"))){
                Zeile("1   Spiel und aktueller Quellstand aus dem lokalen Git-Projekt");
                Zeile("2   Nur Spielpaket und Prüfsumme");
                var modus=Frage("Was veröffentlichen? [1/2, leer für Abbruch]");
                if(modus!="1" && modus!="2")return;
                mitCode=modus=="1";
                if(mitCode && !QuellstandAnzeigen())return;
            }
            string hinweis=Frage("Kurze Versionsnotiz, optional");
            if(hinweis.Length>500)throw new ArgumentException("Versionsnotiz zu lang.");
            if(Frage("Zum Hochladen JA eingeben").ToUpperInvariant()!="JA")return;
            var proj=Path.Combine(ausgabe,"Projekte","Nordwache-GitHub");
            if(neu){
                if(!mitCode && (!File.Exists(Path.Combine(proj,"README.md"))||!File.Exists(Path.Combine(proj,"Vorschau.png"))))
                    throw new IOException("Die vorbereitete GitHub-Startseite fehlt.");
                CLI("repo create "+repo+(privat?" --private":" --public")+" --description "+Q("Sicherheit Nord Simulator – inoffizieller, fiktiver Objektschutz-Simulator für Windows"));
            }
            string sichtbarkeit=CLI("api repos/"+repo+" --jq .visibility");
            if(sichtbarkeit!=(privat?"private":"public"))
                throw new InvalidOperationException("Die Sichtbarkeit hat sich geändert. Kein Spiel hochgeladen.");
            var gitZiel=mitCode?QuellstandSenden(tag):"";
            if(neu && !mitCode) {
                DateiFuerGitHub(Path.Combine(proj,"README.md"),"README.md");
                DateiFuerGitHub(Path.Combine(proj,"Vorschau.png"),"Vorschau.png");
            }
            string notiz="## Sicherheit Nord Simulator "+v+"\n\n";
            if(hinweis.Length>0)notiz+=hinweis.Replace("@","＠")+"\n\n";
            notiz+="Lade **Nordwache-Windows-x64.zip** herunter und entpacke alle Dateien. Starte dann **Nordwache.exe**. "+
                "Wenn du bereits die Update-Verwaltung hast, kannst du dort die neue ZIP direkt auswählen.\n\nDie Spielstände bleiben lokal. Dies ist ein inoffizielles, fiktives Spiel.\n";
            string notes=Path.Combine(Path.GetTempPath(),"Nordwache-"+Guid.NewGuid().ToString("N")+".md");
            try{
                File.WriteAllText(notes,notiz,utf8);
                Zeile("Übertrage Dateien in einen Entwurf …");
                string sum=Vertrauen.Hash(archiv);
                if(sum!=pruefwert || File.ReadAllText(archiv+".sha256").Trim()!=sum+"  "+Vertrauen.Archiv)
                    throw new IOException("Die ZIP wurde seit der Prüfung verändert.");
                Ausfuehren(gh,"release create "+tag+" "+Q(archiv)+" "+Q(archiv+".sha256")+" --repo "+repo+" --draft --title "+Q("Sicherheit Nord Simulator "+v)+" --notes-file "+Q(notes)+(mitCode?" --target "+gitZiel:""),ausgabe);
                string data=CLI("api repos/"+repo+"/releases?per_page=30");
                var draft=json.Deserialize<VersionImNetz[]>(data).SingleOrDefault(x=>x.draft && x.tag_name==tag);
                if(draft==null||!draft.draft||draft.tag_name!=tag||draft.assets==null||draft.assets.Length!=2)
                    throw new IOException("Der Entwurf ist unvollständig. Prüfe ihn in GitHub Releases.");
                foreach(string file in new[]{archiv,archiv+".sha256"}){
                    var asset=draft.assets.Single(a=>a.name==Path.GetFileName(file));
                    if(asset.state!="uploaded" || asset.size!=new FileInfo(file).Length ||
                       !string.Equals(asset.digest,"sha256:"+Vertrauen.Hash(file),StringComparison.OrdinalIgnoreCase))
                        throw new IOException("Die Datei auf GitHub passt nicht zur lokalen Datei. Der Entwurf bleibt unveröffentlicht.");
                }
                if(CLI("api repos/"+repo+" --jq .visibility")!=sichtbarkeit)
                    throw new IOException("Die Sichtbarkeit hat sich geändert. Der Entwurf bleibt unveröffentlicht.");
                Ausfuehren(gh,"release edit "+tag+" --repo "+repo+" --draft=false --latest",ausgabe);
                var aktuell=GitHub.Auswerten(CLI("api repos/"+repo+"/releases/latest"));
                if(aktuell.Stand!=v)throw new IOException("Das Release wurde gesendet. Prüfe auf GitHub, welche Version als aktuell markiert ist.");
                Titel("VERÖFFENTLICHT   /   "+tag);
                Zeile(privat?GitHub.Seite:GitHub.Direkt);
                if(privat)Zeile("Nur mit Anmeldung und Leserecht. Empfänger wählen die heruntergeladene ZIP im Update-Programm aus.");
            } finally {if(File.Exists(notes))File.Delete(notes);}
        }
    }
}
