using System;
using System.IO;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace Nordwache
{
    internal static class Vertrauen
    {
        internal const string Archiv = "Nordwache-Windows-x64.zip";
        internal const string Ordner = "Nordwache/";
        internal const string Siegel = "Nordwache.manifest";
        internal const long MaxPaket = 1536L * 1024 * 1024;
        internal const int MaxManifest = 8192;
        internal static readonly string[] Dateien = {
            "Spielanleitung.txt","Lizenzen.txt","Nordwache-Update.exe","Nordwache.exe"
        };
        internal static string Ressource(string resource) {
            using (var stream = typeof(Vertrauen).Assembly.GetManifestResourceStream(resource))
            using (var reader = new StreamReader(stream, Encoding.UTF8, true)) return reader.ReadToEnd().Trim();
        }
        internal static string Ziel { get { return Ressource("Repository"); } }
        internal static Version VersionLesen(string input) {
            Version v;
            if (input == null || !Regex.IsMatch(input, @"\A(0|[1-9][0-9]{0,4})\.(0|[1-9][0-9]{0,4})\.(0|[1-9][0-9]{0,4})\z")
                || !Version.TryParse(input, out v) || v.Major>65534 || v.Minor>65534 || v.Build>65534)
                throw new InvalidDataException("Diese Versionsnummer ist ungültig.");
            return v;
        }
        internal static string Hex(byte[] value) {
            return BitConverter.ToString(value).Replace("-","").ToLowerInvariant();
        }
        internal static string Hash(string file) {
            using (var sha=SHA256.Create())
            using (var data=File.OpenRead(file)) return Hex(sha.ComputeHash(data));
        }
        internal static string Kopf(Version v) { return "Nordwache-Windows-x64/1\n"+v.ToString(3)+"\n"; }
        internal sealed class Info {
            internal Version Stand;
            internal long[] Laenge=new long[Dateien.Length];
            internal string[] Pruefsumme=new string[Dateien.Length];
        }
        internal static Info Lesen(byte[] data) {
            if (data.Length>MaxManifest) throw new InvalidDataException("Die Signaturdatei ist zu groß.");
            var lines=new UTF8Encoding(false,true).GetString(data).Split('\n');
            if (lines.Length!=Dateien.Length+4 || lines[lines.Length-1]!="" || lines[0]!="Nordwache-Windows-x64/1")
                throw new InvalidDataException("Die ZIP enthält keine gültige Freigabe für Sicherheit Nord Simulator.");
            var message=Encoding.UTF8.GetBytes(string.Join("\n",lines,0,Dateien.Length+2)+"\n");
            byte[] signature;
            try { signature=Convert.FromBase64String(lines[Dateien.Length+2]); }
            catch (FormatException) { throw new InvalidDataException("Die Paket-Signatur ist beschädigt."); }
            using (var rsa=new RSACryptoServiceProvider(new CspParameters(24){Flags=CspProviderFlags.CreateEphemeralKey})) {
                rsa.PersistKeyInCsp=false;
                rsa.ImportCspBlob(Convert.FromBase64String(Ressource("Vertrauen")));
                if (signature.Length!=rsa.KeySize/8 || !rsa.VerifyData(message,"SHA256",signature))
                    throw new InvalidDataException("Die Signatur stimmt nicht. Bitte verwende eine unveränderte ZIP.");
            }
            Info result=new Info{Stand=VersionLesen(lines[1])};
            long total=0;
            for (int i=0;i<Dateien.Length;i++) {
                string[] fields=lines[i+2].Split('|');
                if (fields.Length!=3 || fields[0]!=Dateien[i] || !long.TryParse(fields[1],out result.Laenge[i]) ||
                    result.Laenge[i]<=0 || result.Laenge[i]>MaxPaket || !Regex.IsMatch(fields[2],@"\A[a-f0-9]{64}\z"))
                    throw new InvalidDataException("Die Dateiliste ist ungültig.");
                total+=result.Laenge[i];
                result.Pruefsumme[i]=fields[2];
            }
            if (total>MaxPaket) throw new InvalidDataException("Das Update ist zu groß.");
            return result;
        }
        internal static Version ExeVersion(string file) {
            var info=System.Diagnostics.FileVersionInfo.GetVersionInfo(file);
            // Die technische Produktkennung wird auch vom signierten Updater 2.x geprüft.
            if(info.ProductName!="Nordwache") throw new InvalidDataException("Die Spieldateien gehören nicht zu Sicherheit Nord Simulator.");
            return new Version(info.FileMajorPart,info.FileMinorPart,info.FileBuildPart);
        }
    }
}
