using System;
using System.IO;
using System.Net;
using System.Text;
using System.Text.RegularExpressions;
using System.Linq;
using System.Web.Script.Serialization;

namespace Nordwache
{
    internal sealed class VersionImNetz {
        public string tag_name {get;set;}
        public bool prerelease {get;set;}
        public bool draft {get;set;}
        public Asset[] assets {get;set;}
        internal Version Stand;
        internal Asset Datei;
        internal sealed class Asset {
            public string name {get;set;}
            public long size {get;set;}
            public string digest {get;set;}
            public string state {get;set;}
        }
    }
    internal static class GitHub
    {
        internal static string Repo {
            get {
                var s=Vertrauen.Ziel;
                if(!Regex.IsMatch(s,@"\A[a-zA-Z0-9][a-zA-Z0-9-]{0,38}/[a-zA-Z0-9][a-zA-Z0-9._-]{0,99}\z"))
                    throw new InvalidDataException("Der GitHub-Projektname ist ungültig.");
                return s;
            }
        }
        internal static string Seite{get{return "https://github.com/"+Repo+"/releases/latest";}}
        internal static string Direkt{get{return Seite+"/download/"+Vertrauen.Archiv;}}
        static HttpWebResponse Anfrage(string url,bool api){
            var uri=new Uri(url);
            for(int i=0;i<6;i++) {
                if(uri.Scheme!=Uri.UriSchemeHttps || !uri.IsDefaultPort || !string.IsNullOrEmpty(uri.UserInfo) ||
                   (api ? uri.Host!="api.github.com" : !new[]{"github.com","release-assets.githubusercontent.com","objects.githubusercontent.com","github-releases.githubusercontent.com"}.Contains(uri.Host)))
                    throw new IOException("Das Downloadziel gehört nicht zu den freigegebenen GitHub-Adressen.");
                var req=(HttpWebRequest)WebRequest.Create(uri);
                req.AllowAutoRedirect=false;
                req.UserAgent="Sicherheit-Nord-Simulator/3.0";
                req.Accept=api?"application/vnd.github+json":"application/octet-stream";
                req.Timeout=20000;
                req.ReadWriteTimeout=35000;
                req.UseDefaultCredentials=false;
                req.AutomaticDecompression=api?DecompressionMethods.GZip|DecompressionMethods.Deflate:DecompressionMethods.None;
                var res=(HttpWebResponse)req.GetResponse();
                if(res.StatusCode==HttpStatusCode.OK)return res;
                using(res){
                    int code=(int)res.StatusCode;
                    if(code<300 || code>399 || string.IsNullOrEmpty(res.Headers["Location"]))throw new IOException("GitHub hat keine passende Datei geliefert.");
                    uri=new Uri(uri,res.Headers["Location"]);
                }
            }
            throw new IOException("Zu viele Weiterleitungen beim Download.");
        }
        internal static VersionImNetz Auswerten(string json) {
            var r=new JavaScriptSerializer {MaxJsonLength=2*1024*1024, RecursionLimit=30}.Deserialize<VersionImNetz>(json);
            if(r==null || r.draft || r.prerelease || string.IsNullOrEmpty(r.tag_name) || !r.tag_name.StartsWith("v",StringComparison.Ordinal) || r.assets==null)
                throw new InvalidDataException("Noch keine vollständige stabile Version veröffentlicht.");
            r.Stand=Vertrauen.VersionLesen(r.tag_name.Substring(1));
            var zip=r.assets.Where(a=>a!=null && a.name==Vertrauen.Archiv && a.state=="uploaded").ToArray();
            if(zip.Length!=1 || zip[0].size<1 || zip[0].size>Vertrauen.MaxPaket)
                throw new InvalidDataException("In dieser Veröffentlichung fehlt die Windows-ZIP.");
            r.Datei=zip[0];
            if(!string.IsNullOrEmpty(r.Datei.digest) && !Regex.IsMatch(r.Datei.digest,@"\Asha256:[a-fA-F0-9]{64}\z"))
                throw new InvalidDataException("Unbekannte GitHub-Prüfsumme.");
            return r;
        }
        internal static VersionImNetz Pruefen(){
            using(var res=Anfrage("https://api.github.com/repos/"+Repo+"/releases/latest",true))
            using(var input=res.GetResponseStream())
            using(var ms=new MemoryStream()){
                var buf=new byte[16384];
                int n;
                while((n=input.Read(buf,0,buf.Length))>0){
                    if(ms.Length+n>2*1024*1024)throw new InvalidDataException("Unerwartet große Antwort von GitHub.");
                    ms.Write(buf,0,n);
                }
                return Auswerten(Encoding.UTF8.GetString(ms.ToArray()));
            }
        }
        internal static void Laden(VersionImNetz r,string ziel,Paket.Fortschritt fort) {
            string url="https://github.com/"+Repo+"/releases/download/v"+r.Stand.ToString(3)+"/"+Vertrauen.Archiv;
            using(var res=Anfrage(url,false))
            using(var input=res.GetResponseStream())
            using(var f=new FileStream(ziel,FileMode.CreateNew,FileAccess.Write,FileShare.None)) {
                if(res.ContentLength>=0 && res.ContentLength!=r.Datei.size)
                    throw new InvalidDataException("Die Downloadgröße hat sich geändert. Prüfe erneut auf Updates.");
                long gesamt=0;
                var buf=new byte[128*1024];
                int n;
                while((n=input.Read(buf,0,buf.Length))>0) {
                    gesamt+=n;
                    if(gesamt>r.Datei.size)throw new InvalidDataException("Die ZIP ist größer als angekündigt.");
                    f.Write(buf,0,n);
                    fort((int)(gesamt*100/r.Datei.size),"Download von GitHub");
                }
                if(gesamt!=r.Datei.size)throw new EndOfStreamException("Download unvollständig. Bitte erneut versuchen.");
            }
            if(!string.IsNullOrEmpty(r.Datei.digest) && !string.Equals("sha256:"+Vertrauen.Hash(ziel),r.Datei.digest,StringComparison.OrdinalIgnoreCase))
                throw new InvalidDataException("Die ZIP stimmt nicht mit der GitHub-Prüfsumme überein.");
        }
    }
}
