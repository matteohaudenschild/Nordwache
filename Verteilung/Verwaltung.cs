// Das Werkzeug läuft nur beim Herausgeber. Spieler erhalten es nicht.
using System;
using System.IO;
using System.Diagnostics;
using System.Text;
using System.Text.RegularExpressions;
using System.Linq;
using System.Collections.Generic;
using System.Web.Script.Serialization;
using System.Net;
namespace Nordwache
{
    internal static partial class Verwaltung
    {
        static readonly string ausgabe=Path.GetFullPath(AppDomain.CurrentDomain.BaseDirectory);
        static readonly string dist=Path.Combine(ausgabe,"Nordwache");
        static readonly string projekt=Path.Combine(ausgabe,"Projekte","Nordwache");
        static readonly string code=File.Exists(Path.Combine(projekt,"Verteilung","Fenster.cs")) ?
            Path.Combine(projekt,"Verteilung") : Path.Combine(ausgabe,"Projekte","Nordwache-Release");
        static readonly string teilen=Path.Combine(ausgabe,"Teilen");
        static readonly string archiv=Path.Combine(teilen,Vertrauen.Archiv);
        static readonly string gh=Path.Combine(ausgabe,"Tools","GitHub","gh.exe");
        static readonly string csc=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows),"Microsoft.NET","Framework64","v4.0.30319","csc.exe");
        static readonly Encoding utf8=new UTF8Encoding(false);
        static string Versionsdatei{get{return Path.Combine(projekt,"project.godot");}}
        static Version Stand(){
            var m=Regex.Match(File.ReadAllText(Versionsdatei),"(?m)^config/version=\"([0-9.]+)\"");
            return Vertrauen.VersionLesen(m.Groups[1].Value);
        }
        static string Frage(string s){
            Console.ForegroundColor=ConsoleColor.Cyan;Console.Write("\n  "+s+"   ");Console.ResetColor();
            var antwort=Console.ReadLine();return (antwort??"").Trim();
        }
        static void Zeile(string s){Console.WriteLine("  "+s);}
        static void Titel(string s){
            Console.ForegroundColor=ConsoleColor.Cyan;Console.WriteLine("\n  "+s);Console.ResetColor();
            Zeile(new string('─',61));
        }
        static string Q(string value){
            if(value.IndexOf('"')>=0||value.IndexOf('\n')>=0||value.IndexOf('\r')>=0)
                throw new ArgumentException("Unerwartetes Zeichen im Argument.");
            return "\""+value+"\"";
        }
        static ProcessStartInfo Prozess(string exe,string args,string cwd){
            var pi=new ProcessStartInfo(exe,args){WorkingDirectory=cwd,UseShellExecute=false};
            pi.EnvironmentVariables["GH_NO_UPDATE_NOTIFIER"]="1";
            pi.EnvironmentVariables["GH_NO_EXTENSION_UPDATE_NOTIFIER"]="1";
            pi.EnvironmentVariables["GH_HOST"]="github.com";
            pi.EnvironmentVariables.Remove("GH_PROMPT_DISABLED");
            return pi;
        }
        static void Ausfuehren(string programm,string argumente,string cwd){
            using(var t=Process.Start(Prozess(programm,argumente,cwd))){
                t.WaitForExit();
                if(t.ExitCode!=0)throw new IOException(Path.GetFileName(programm)+" wurde mit Fehlercode "+t.ExitCode+" beendet.");
            }
        }
        static void Werkzeug(params string[] args){
            if(Freigabe.Main(args)!=0)throw new IOException("Die Freigabe wurde angehalten.");
        }
        static void Kontrolle(){
            var stand=Stand();
            if(!File.Exists(archiv) || !File.Exists(archiv+".sha256"))throw new FileNotFoundException("Erstelle zuerst ein lokales Paket.");
            if(File.ReadAllText(archiv+".sha256").Trim()!=Vertrauen.Hash(archiv)+"  "+Vertrauen.Archiv)
                throw new InvalidDataException("Der SHA-256-Wert der ZIP stimmt nicht.");
            Werkzeug("pruefen",archiv,stand.ToString(3));
        }
        static void Kopiere(string quelle,string ziel){
            if(File.Exists(ziel)){
                if((File.GetAttributes(ziel)&FileAttributes.ReparsePoint)!=0)throw new IOException("Verknüpfung am Ziel.");
                File.Replace(quelle,ziel,null);
            }else File.Move(quelle,ziel);
        }
        static void Verteilen(Version v){
            if(Paket.SpielLaeuft(dist))throw new IOException("Schließe Sicherheit Nord Simulator und das Update-Programm vor dem Erstellen.");
            if(Vertrauen.ExeVersion(Path.Combine(dist,"Nordwache.exe"))!=v)
                throw new IOException("Baue vor dem Verpacken die aktuelle Spielversion.");
            if(File.ReadAllText(Path.Combine(code,"Repository.txt")).Trim()!=Vertrauen.Ziel ||
              File.ReadAllText(Path.Combine(code,"PublicKey.txt")).Trim()!=Vertrauen.Ressource("Vertrauen"))
                throw new IOException("Die Konfiguration wurde geändert. Erstelle zuerst die Verwaltung neu.");
            Werkzeug("init",Path.Combine(code,"PublicKey.txt"));
            Directory.CreateDirectory(teilen);
            var pfad=Paket.Neu(teilen,".freigabe-");
            string version=Path.Combine(pfad,"Version.cs");
            string zip=Path.Combine(pfad,Vertrauen.Archiv);
            try{
                var stand=v.ToString(3);
                File.WriteAllText(version,"using System.Reflection;[assembly: AssemblyVersion(\""+stand+".0\")][assembly: AssemblyFileVersion(\""+stand+".0\")][assembly: AssemblyProduct(\"Nordwache\")][assembly: AssemblyTitle(\"Sicherheit Nord Simulator - Teilen und Updates\")]",utf8);
                var updater=Path.Combine(pfad,"Nordwache-Update.exe");
                string bild=Path.Combine(projekt,"docs","Vorschau.png");
                if(!File.Exists(bild))bild=Path.Combine(dist,"Vorschau.png");
                var basis="/nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 /r:System.Security.dll /r:System.IO.Compression.dll /r:System.Web.Extensions.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll /resource:PublicKey.txt,Vertrauen /resource:Repository.txt,Repository /win32manifest:Anwendung.manifest ";
                Ausfuehren(csc,basis+Q("/win32icon:"+Path.Combine(projekt,"cpp","Nordwache.ico"))+" "+Q("/resource:"+bild+",Titel")+" "+Q("/out:"+updater)+" "+Q(version)+" Vertrauen.cs Paket.cs GitHub.cs Fenster.cs",code);
                Kopiere(updater,Path.Combine(dist,"Nordwache-Update.exe"));
                foreach(string doc in new[]{"Lizenzen.txt","Spielanleitung.txt"}){
                    var name=Path.Combine(dist,doc);
                    var quelle=doc=="Lizenzen.txt" ? Path.Combine(projekt,doc) : Path.Combine(projekt,"docs",doc);
                    var content=File.ReadAllText(File.Exists(quelle)?quelle:name);
                    var aktuell=Regex.Replace(content,@"\A(Sicherheit Nord Simulator |SICHERHEIT NORD SIMULATOR\r?\n[^\r\n]*?Version )[0-9.]+",m=>m.Groups[1].Value+stand);
                    File.WriteAllText(name,aktuell,utf8);
                    if(File.Exists(quelle) && content!=aktuell) File.WriteAllText(quelle,aktuell,utf8);
                }
                Werkzeug("zeichnen",dist,stand);
                Zeile("Die Windows-ZIP wird erstellt. Das kann kurz dauern.");
                Werkzeug("packen",dist,zip);
                Werkzeug("pruefen",zip,stand);
                File.WriteAllText(zip+".sha256",Vertrauen.Hash(zip)+"  "+Vertrauen.Archiv+"\n",Encoding.ASCII);
                Kopiere(zip,archiv);Kopiere(zip+".sha256",archiv+".sha256");
                Zeile("Fertig. "+archiv);
            }finally{
                foreach(var name in new[]{version,zip,zip+".sha256",Path.Combine(pfad,"Nordwache-Update.exe")})
                    if(File.Exists(name))File.Delete(name);
                if(!Directory.EnumerateFileSystemEntries(pfad).Any())Directory.Delete(pfad,false);
            }
        }
        static void Bauen(){
            var vorher=Stand();
            var tipp=new Version(vorher.Major,vorher.Minor,vorher.Build+1);
            var text=Frage("Neue Versionsnummer, z. B. "+tipp+" (leer für Abbruch)");
            if(text=="")return;
            var neu=Vertrauen.VersionLesen(text);
            if(neu<=vorher)throw new InvalidOperationException("Gib eine höhere Version als "+vorher+" an.");
            if(Paket.SpielLaeuft(dist))throw new IOException("Schließe zuerst das Spiel.");
            Werkzeug("init",Path.Combine(code,"PublicKey.txt"));
            string alt=File.ReadAllText(Versionsdatei);
            File.WriteAllText(Versionsdatei,alt.Replace("config/version=\""+vorher+"\"","config/version=\""+neu+"\""),utf8);
            try{
                Ausfuehren(Path.Combine(Environment.SystemDirectory,"cmd.exe"),"/d /c Bauen.cmd",projekt);
                if(Vertrauen.ExeVersion(Path.Combine(dist,"Nordwache.exe"))!=neu)
                    throw new InvalidDataException("Die neue Version wurde nicht exportiert.");
            }catch{File.WriteAllText(Versionsdatei,alt,utf8);throw;}
            Verteilen(neu);
            Zeile("Das Paket liegt nur auf diesem PC. Nutze anschließend die Veröffentlichung.");
        }
        static int Main(string[] args){
            Console.OutputEncoding=Encoding.UTF8;
            ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
            try{
                if(args.Length>0){
                    if(args.Length!=1)throw new ArgumentException("Nur ein Parameter möglich.");
                    if(args[0]=="--pruefen")Kontrolle();
                    else if(args[0]=="--packen")Verteilen(Stand());
                    else if(args[0]=="--ziel")Zeile(GitHub.Seite);
                    else throw new ArgumentException("Erwartet --packen, --pruefen oder --ziel.");
                    return 0;
                }
                Console.Title="Sicherheit Nord Simulator | GitHub und Spielversionen";
                while(true){
                    Titel("SICHERHEIT NORD SIMULATOR   /   VERSIONEN UND GITHUB");
                    Zeile("Lokales Spiel    "+Stand());
                    Zeile("GitHub-Ziel      "+GitHub.Repo+"\n");
                    Zeile("1   Fertige ZIP auf GitHub veröffentlichen");
                    Zeile("2   Neue Version bauen und verpacken");
                    Zeile("3   Vorhandene ZIP prüfen");
                    Zeile("4   Ordner zum Teilen öffnen");
                    Zeile("5   Aktuellen Build erneut verpacken");
                    Zeile("0   Beenden");
                    string s=Frage("Auswahl");
                    try{
                        if(s=="1")Publizieren();
                        else if(s=="2")Bauen();
                        else if(s=="3")Kontrolle();
                        else if(s=="4")Process.Start(new ProcessStartInfo(teilen){UseShellExecute=true});
                        else if(s=="5")Verteilen(Stand());
                        else if(s=="0"||s=="")break;
                        else continue;
                    } catch(Exception e){Zeile("Angehalten. "+e.Message);}
                    Frage("Weiter mit Eingabe");
                }
                return 0;
            }catch(Exception e){Console.Error.WriteLine(e.Message);return 1;}
        }
    }
}
