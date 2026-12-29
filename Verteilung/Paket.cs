using System;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Security.Cryptography;
using System.Diagnostics;
using System.Collections.Generic;

namespace Nordwache
{
    internal static class Paket
    {
        internal delegate void Fortschritt(int wert,string text);
        internal static void Still(int wert,string text) {}
        static readonly string[] Alle=Vertrauen.Dateien.Concat(new[]{Vertrauen.Siegel}).ToArray();
        internal static string Neu(string basis,string prefix) {
            var dir=Path.Combine(Path.GetFullPath(basis),prefix+Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(dir);
            PruefePfad(dir);
            return dir;
        }
        static void PruefePfad(string path) {
            if((File.GetAttributes(path)&FileAttributes.ReparsePoint)!=0)
                throw new IOException("Bitte verwende einen lokalen Ordner ohne Verknüpfungen.");
        }
        internal static void Aufraeumen(string dir) {
            if(string.IsNullOrEmpty(dir) || !Directory.Exists(dir))return;
            try {
                PruefePfad(dir);
                foreach(var name in Alle)File.Delete(Path.Combine(dir,name));
                Directory.Delete(dir,false);
            } catch(IOException) {} catch(UnauthorizedAccessException) {}
        }
        static void Uebertragen(Stream quelle,Stream ziel,long soll,string hash,Action<long> tick) {
            var puffer=new byte[128*1024];
            using(var sha=SHA256.Create()){
                long sum=0;
                int n;
                while((n=quelle.Read(puffer,0,puffer.Length))>0){
                    sum+=n;
                    if(sum>soll)throw new InvalidDataException("Eine Datei ist größer als in der Freigabe angegeben.");
                    sha.TransformBlock(puffer,0,n,puffer,0);
                    ziel.Write(puffer,0,n);
                    tick(sum);
                }
                sha.TransformFinalBlock(new byte[0],0,0);
                if(sum!=soll || Vertrauen.Hex(sha.Hash)!=hash)
                    throw new InvalidDataException("Die Prüfsumme stimmt nicht. Bitte lade das vollständige Paket erneut.");
            }
        }
        internal static void Verpacken(string basis,string datei,Fortschritt fort) {
            var siegel=Path.Combine(basis,Vertrauen.Siegel);
            PruefePfad(siegel);
            if(new FileInfo(siegel).Length>Vertrauen.MaxManifest)throw new InvalidDataException("Die Freigabedatei ist ungültig.");
            var daten=File.ReadAllBytes(siegel);
            var info=Vertrauen.Lesen(daten);
            if(!datei.EndsWith(".zip",StringComparison.OrdinalIgnoreCase))throw new IOException("Bitte wähle eine ZIP-Datei als Ziel.");
            datei=Path.GetFullPath(datei);
            string temp=datei+".part-"+Guid.NewGuid().ToString("N");
            try {
                using(var fs=new FileStream(temp,FileMode.CreateNew,FileAccess.Write,FileShare.None))
                using(var zip=new ZipArchive(fs,ZipArchiveMode.Create,false)){
                    var sign=zip.CreateEntry(Vertrauen.Ordner+Vertrauen.Siegel);
                    sign.LastWriteTime=new DateTimeOffset(2025,1,1,0,0,0,TimeSpan.Zero);
                    using(var s=sign.Open())s.Write(daten,0,daten.Length);
                    long fertig=0,total=info.Laenge.Sum();
                    for(int i=0;i<Vertrauen.Dateien.Length;i++) {
                        string name=Vertrauen.Dateien[i],pfad=Path.Combine(basis,name);
                        PruefePfad(pfad);
                        var entry=zip.CreateEntry(Vertrauen.Ordner+name,CompressionLevel.Optimal);
                        entry.LastWriteTime=sign.LastWriteTime;
                        using(var f=new FileStream(pfad,FileMode.Open,FileAccess.Read,FileShare.Read|FileShare.Delete))
                        using(var outp=entry.Open())
                            Uebertragen(f,outp,info.Laenge[i],info.Pruefsumme[i],
                                n=>fort((int)((fertig+n)*99/total),"Paket wird erstellt"));
                        fertig+=info.Laenge[i];
                    }
                }
                if(File.Exists(datei)){
                    PruefePfad(datei);
                    File.Replace(temp,datei,null);
                } else File.Move(temp,datei);
                fort(100,"ZIP ist fertig");
            } finally { if(File.Exists(temp))File.Delete(temp); }
        }
        internal static Vertrauen.Info Entpacken(string pfad,string ziel,Version erwartet,Fortschritt fort) {
            if(new FileInfo(pfad).Length>Vertrauen.MaxPaket)throw new InvalidDataException("Die ZIP ist zu groß.");
            PruefePfad(ziel);
            if(Directory.EnumerateFileSystemEntries(ziel).Any())throw new IOException("Der Arbeitsordner ist belegt.");
            using(var fs=File.OpenRead(pfad))
            using(var zip=new ZipArchive(fs,ZipArchiveMode.Read,false)){
                var entry=zip.GetEntry(Vertrauen.Ordner+Vertrauen.Siegel);
                var erlaubte=new HashSet<string>(Alle.Select(n=>Vertrauen.Ordner+n),StringComparer.Ordinal);
                if(entry==null || entry.Length>Vertrauen.MaxManifest || zip.Entries.Count!=Alle.Length ||
                    zip.Entries.Any(e=>!erlaubte.Remove(e.FullName)) || erlaubte.Count>0)
                    throw new InvalidDataException("Wähle die unveränderte Windows-ZIP von Sicherheit Nord Simulator mit genau fünf Dateien.");
                var data=new byte[(int)entry.Length];
                using(var inp=entry.Open()){
                    int p=0;
                    while(p<data.Length){
                        int n=inp.Read(data,p,data.Length-p);
                        if(n==0) throw new InvalidDataException("Signaturdatei unvollständig.");
                        p+=n;
                    }
                    if(inp.ReadByte()!=-1)throw new InvalidDataException("Die Signaturdatei ist zu groß.");
                }
                var info=Vertrauen.Lesen(data);
                if(erwartet!=null && erwartet!=info.Stand)throw new InvalidDataException("Version und Freigabe stimmen nicht überein.");
                long fertig=0,total=info.Laenge.Sum();
                for(int i=0;i<Vertrauen.Dateien.Length;i++) {
                    var name=Vertrauen.Dateien[i];
                    var e=zip.GetEntry(Vertrauen.Ordner+name);
                    if(e.Length!=info.Laenge[i])throw new InvalidDataException("Die Dateigröße stimmt nicht.");
                    string ausgabe=Path.Combine(ziel,name);
                    using(var f=e.Open())
                    using(var outp=new FileStream(ausgabe,FileMode.CreateNew,FileAccess.Write,FileShare.None))
                        Uebertragen(f,outp,e.Length,info.Pruefsumme[i],
                            n=>fort((int)((fertig+n)*99/total),"Signatur und Dateien werden geprüft"));
                    if(name.EndsWith(".exe") && Vertrauen.ExeVersion(ausgabe)!=info.Stand)
                        throw new InvalidDataException("Die Programmversion weicht von der signierten Version ab.");
                    fertig+=e.Length;
                }
                using(var f=new FileStream(Path.Combine(ziel,Vertrauen.Siegel),FileMode.CreateNew,FileAccess.Write,FileShare.None))
                    f.Write(data,0,data.Length);
                fort(100,"Signatur und Dateien sind gültig");
                return info;
            }
        }
        internal static bool SpielLaeuft(string dir){
            var file=Path.GetFullPath(Path.Combine(dir,"Nordwache.exe"));
            foreach(var p in Process.GetProcessesByName("Nordwache")){
                using(p)try{
                    if(!p.HasExited && string.Equals(p.MainModule.FileName,file,StringComparison.OrdinalIgnoreCase))return true;
                }catch(InvalidOperationException){}catch(System.ComponentModel.Win32Exception){return true;}
            }
            return false;
        }
        internal static string Installieren(string basis,string staging,Version erwartet,Fortschritt fort) {
            PruefePfad(basis);
            PruefePfad(staging);
            var ist=Vertrauen.ExeVersion(Path.Combine(basis,"Nordwache.exe"));
            if(erwartet<=ist)throw new InvalidDataException("Diese Version ist bereits installiert oder älter.");
            if(SpielLaeuft(basis))throw new IOException("Bitte schließe Sicherheit Nord Simulator vor der Installation.");
            var quelle=Path.Combine(staging,Vertrauen.Siegel);
            PruefePfad(quelle);
            var signed=Vertrauen.Lesen(File.ReadAllBytes(quelle));
            if(signed.Stand!=erwartet)throw new InvalidDataException("Die Freigabe wurde geändert.");
            var sicherung=Path.Combine(basis,"Sicherung "+ist.ToString(3)+" "+DateTime.Now.ToString("yyyyMMdd-HHmmss")+"-"+Guid.NewGuid().ToString("N").Substring(0,5));
            var moved=new List<string>();
            var replaced=new List<string>();
            var locks=new List<FileStream>();
            try {
                for(int i=0;i<Alle.Length;i++){
                    var name=Alle[i];
                    string src=Path.Combine(staging,name),dst=Path.Combine(basis,name);
                    PruefePfad(src);
                    if(File.Exists(dst))PruefePfad(dst);
                    if(Directory.Exists(dst))throw new IOException("Ein Ordner blockiert die Datei "+name+".");
                    var handle=new FileStream(src,FileMode.Open,FileAccess.Read,FileShare.Read|FileShare.Delete);
                    locks.Add(handle);
                    using(var sha=SHA256.Create()){
                        var digest=Vertrauen.Hex(sha.ComputeHash(handle));
                        if(i<Vertrauen.Dateien.Length && digest!=signed.Pruefsumme[i])
                            throw new InvalidDataException("Die vorbereiteten Dateien wurden geändert.");
                    }
                }
                Directory.CreateDirectory(sicherung);
                PruefePfad(sicherung);
                try {
                    // Alles liegt auf demselben Laufwerk. Das laufende Updateprogramm
                    // kann umbenannt werden, auch wenn Windows das Überschreiben sperrt.
                    foreach(var name in Alle) {
                        var src=Path.Combine(staging,name);
                        string dst=Path.Combine(basis,name),alt=Path.Combine(sicherung,name);
                        if(File.Exists(dst)){File.Move(dst,alt);moved.Add(name);}
                        File.Move(src,dst);
                        replaced.Add(name);
                        fort(replaced.Count*100/Alle.Length,"Update wird installiert");
                    }
                    return sicherung;
                } catch(Exception fehler) {
                    var offen=new List<string>();
                    foreach(string name in Alle.Reverse())try{
                        var dst=Path.Combine(basis,name);
                        if(replaced.Contains(name))File.Move(dst,Path.Combine(staging,name));
                        if(moved.Contains(name))File.Move(Path.Combine(sicherung,name),dst);
                    }catch(Exception){offen.Add(name);}
                    if(offen.Count>0)throw new IOException("Bitte stelle die Dateien aus „"+Path.GetFileName(sicherung)+"“ wieder her. Betroffen sind "+string.Join(", ",offen)+".",fehler);
                    try{Directory.Delete(sicherung,false);}catch(IOException){}
                    throw new IOException("Installation abgebrochen. Die vorige Version ist wiederhergestellt. Schließe das Spiel und versuche es erneut.",fehler);
                }
            } finally {foreach(var f in locks)f.Dispose();}
        }
    }
}
