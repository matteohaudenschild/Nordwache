// Gehört nur zum lokalen Bauwerkzeug. Dieser Code ist kein Teil des Updaters.
using System;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Linq;
namespace Nordwache
{
    internal static class Freigabe {
        private static readonly UTF8Encoding utf8=new UTF8Encoding(false);
        private static string SchluesselPfad {
            get {
                var folder=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Nordwache","Freigabe");
                Directory.CreateDirectory(folder);
                return Path.Combine(folder,"Windows-v1.dpapi");
            }
        }
        static readonly byte[] Kontext=Encoding.UTF8.GetBytes("Nordwache / Windows / 1");
        static RSACryptoServiceProvider Laden(bool initialisieren) {
            var csp=new CspParameters(24){Flags=CspProviderFlags.CreateEphemeralKey};
            var key=new RSACryptoServiceProvider(3072,csp);
            key.PersistKeyInCsp=false;
            var pfad=SchluesselPfad;
            if(File.Exists(pfad)){
                byte[] blob=ProtectedData.Unprotect(File.ReadAllBytes(pfad),Kontext,DataProtectionScope.CurrentUser);
                try{key.ImportCspBlob(blob);}finally{Array.Clear(blob,0,blob.Length);}
            }else if(initialisieren){
                var privat=key.ExportCspBlob(true);
                try{
                    byte[] data=ProtectedData.Protect(privat,Kontext,DataProtectionScope.CurrentUser);
                    using(var fs=new FileStream(pfad,FileMode.CreateNew,FileAccess.Write,FileShare.None))
                        fs.Write(data,0,data.Length);
                } finally{Array.Clear(privat,0,privat.Length);}
            }else throw new InvalidOperationException("Der private Schlüssel fehlt. Erstelle diese Version im ursprünglichen Windows-Konto.");
            return key;
        }
        public static int Main(string[] args) {
            try{
                if(args.Length==2 && args[0]=="init"){
                    string path=Path.GetFullPath(args[1]);
                    using(var key=Laden(!File.Exists(path))){
                        var pub=Convert.ToBase64String(key.ExportCspBlob(false));
                        if(File.Exists(path)){
                            if(File.ReadAllText(path).Trim()!=pub)throw new InvalidOperationException("Schlüssel und Projekt passen nicht zusammen.");
                        }else File.WriteAllText(path,pub+"\n",utf8);
                    }
                    Console.WriteLine("Lokaler Freigabeschlüssel bereit.");
                }else if(args.Length==3 && args[0]=="zeichnen"){
                    string dir=args[1];
                    Version v=Vertrauen.VersionLesen(args[2]);
                    string body=Vertrauen.Kopf(v);
                    foreach(var name in Vertrauen.Dateien){
                        string pfad=Path.Combine(dir,name);
                        if(name.EndsWith(".exe") && Vertrauen.ExeVersion(pfad)!=v)throw new InvalidDataException("Versionskonflikt in "+name+". Bitte das Spiel neu bauen.");
                        body+=name+"|"+new FileInfo(pfad).Length+"|"+Vertrauen.Hash(pfad)+"\n";
                    }
                    using(var key=Laden(false)){
                        if(Convert.ToBase64String(key.ExportCspBlob(false))!=Vertrauen.Ressource("Vertrauen"))
                            throw new InvalidOperationException("Kein passender Schlüssel für dieses Projekt.");
                        var signatur=key.SignData(utf8.GetBytes(body),"SHA256");
                        byte[] daten=utf8.GetBytes(body+Convert.ToBase64String(signatur)+"\n");
                        Vertrauen.Lesen(daten);
                        File.WriteAllBytes(Path.Combine(dir,Vertrauen.Siegel),daten);
                    }
                    Console.WriteLine("Freigabe für Sicherheit Nord Simulator "+v+" signiert.");
                }else if(args.Length==3 && args[0]=="packen"){
                    Paket.Verpacken(args[1],args[2],Paket.Still);
                    Console.WriteLine(Vertrauen.Hash(args[2])+"  "+Path.GetFileName(args[2]));
                }else if(args.Length==3 && args[0]=="pruefen"){
                    var temp=Paket.Neu(Path.GetTempPath(),"Nordwache-Pruefung-");
                    try{
                        var status=Paket.Entpacken(args[1],temp,Vertrauen.VersionLesen(args[2]),Paket.Still);
                        Console.WriteLine("Signatur und alle Dateien von Version "+status.Stand+" geprüft.");
                    }finally{Paket.Aufraeumen(temp);}
                }else throw new ArgumentException("Erwartet init, zeichnen, packen oder pruefen.");
                return 0;
            }catch(Exception e){Console.Error.WriteLine(e.Message);return 1;}
        }
    }
}
