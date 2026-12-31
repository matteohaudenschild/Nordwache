using System;
using System.IO;
using System.Net;
using System.Text;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Diagnostics;
using System.Globalization;
using System.Reflection;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace Nordwache
{
    internal sealed class Taste:Button
    {
        internal bool Akzent;
        bool innen,gedrueckt;
        internal Taste(string text,bool aktiv) {
            SetStyle(ControlStyles.UserPaint|ControlStyles.OptimizedDoubleBuffer|ControlStyles.AllPaintingInWmPaint,true);
            Text=text;Akzent=aktiv;FlatStyle=FlatStyle.Flat;FlatAppearance.BorderSize=0;
            Cursor=Cursors.Hand;TabStop=true;UseVisualStyleBackColor=false;
            BackColor=Fenster.Grund;
        }
        protected override void OnMouseEnter(EventArgs e){innen=true;Invalidate();base.OnMouseEnter(e);}
        protected override void OnMouseLeave(EventArgs e){innen=false;gedrueckt=false;Invalidate();base.OnMouseLeave(e);}
        protected override void OnMouseDown(MouseEventArgs e){gedrueckt=true;Invalidate();base.OnMouseDown(e);}
        protected override void OnMouseUp(MouseEventArgs e){gedrueckt=false;Invalidate();base.OnMouseUp(e);}
        protected override void OnGotFocus(EventArgs e){Invalidate();base.OnGotFocus(e);}
        protected override void OnLostFocus(EventArgs e){Invalidate();base.OnLostFocus(e);}
        protected override void OnPaint(PaintEventArgs e){
            var g=e.Graphics;g.SmoothingMode=SmoothingMode.AntiAlias;
            g.Clear(BackColor);
            Color bg=!Enabled?Color.FromArgb(21,41,52):
                Akzent?(gedrueckt?Color.FromArgb(56,188,171):innen?Color.FromArgb(143,240,222):Fenster.Mint):
                (gedrueckt?Color.FromArgb(19,63,72):innen?Color.FromArgb(31,68,82):Color.FromArgb(18,43,57));
            Color fg=!Enabled?Color.FromArgb(112,139,150):Akzent?Fenster.Grund:Fenster.Hell;
            var border=Focused&&ShowFocusCues?Fenster.Hell:Akzent&&Enabled?bg:Color.FromArgb(54,85,101);
            using(var path=new GraphicsPath()){
                float l=1,t=1,b=Height-2,r=Width-2,d=12;
                path.AddArc(l,t,d,d,180,90);path.AddArc(r-d,t,d,d,270,90);
                path.AddArc(r-d,b-d,d,d,0,90);path.AddArc(l,b-d,d,d,90,90);path.CloseFigure();
                using(var brush=new SolidBrush(bg))g.FillPath(brush,path);
                using(var pen=new Pen(border,Focused&&ShowFocusCues?2f:1f))g.DrawPath(pen,path);
            }
            TextRenderer.DrawText(g,Text,Font,ClientRectangle,fg,TextFormatFlags.NoPadding|TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter|TextFormatFlags.NoPrefix|TextFormatFlags.SingleLine);
        }
    }

    internal sealed class Fenster:Form
    {
        internal static readonly Color Grund=Color.FromArgb(8,23,34),Mint=Color.FromArgb(98,228,205),Hell=Color.FromArgb(244,247,244);
        static readonly Color Blass=Color.FromArgb(180,203,211),Kante=Color.FromArgb(42,66,79);
        const int W=724,H=500;
        readonly string dir;
        readonly float zoom;
        readonly Image titel;
        readonly Taste online,import,teilen,kopieren,spielen;
        readonly bool direkt;
        Version aktuell;
        VersionImNetz neu;
        string status="Spiel aktualisieren",info="Prüfe, ob es auf GitHub eine neue Version gibt, oder wähle eine Update-ZIP von diesem PC aus.";
        bool arbeit,fehler;
        string ort;
        int prozent=-1;
        string schritt="";
        bool aktiv=true;
        internal Fenster(string ordner,bool teilenJetzt){
            dir=ordner;direkt=teilenJetzt;
            Text="Sicherheit Nord Simulator  •  Teilen & Updates";
            StartPosition=FormStartPosition.CenterScreen;
            FormBorderStyle=FormBorderStyle.FixedSingle;
            MaximizeBox=false;MinimizeBox=true;
            AutoScaleMode=AutoScaleMode.None;
            DoubleBuffered=true;BackColor=Grund;ForeColor=Hell;
            Icon=Icon.ExtractAssociatedIcon(Application.ExecutablePath);
            using(var gr=CreateGraphics())zoom=Math.Max(.72f,Math.Min(2f,Math.Min(gr.DpiX/96f,Math.Min((Screen.PrimaryScreen.WorkingArea.Height-72f)/H,(Screen.PrimaryScreen.WorkingArea.Width-36f)/W))));
            ClientSize=new Size(Z(W),Z(H));
            using(var stream=typeof(Fenster).Assembly.GetManifestResourceStream("Titel"))
            using(var bild=Image.FromStream(stream))titel=new Bitmap(bild);
            try{aktuell=Vertrauen.ExeVersion(Path.Combine(dir,"Nordwache.exe"));}
            catch(Exception){aktuell=Assembly.GetExecutingAssembly().GetName().Version;aktiv=false;
                status="Spiel fehlt im Ordner";info="Entpacke die ganze ZIP. Nordwache.exe und das Update-Programm müssen zusammen in einem Ordner liegen.";fehler=true;}
            online=Knopf("Updates suchen",32,314,322,52,true,async delegate {if(neu!=null)await Aktualisieren(null,neu);else await Suche(false);});
            import=Knopf("Update-ZIP auswählen",368,314,324,52,false,async delegate {await Importieren();});
            teilen=Knopf("ZIP erstellen",32,415,185,48,false,async delegate {await Teilen();});
            kopieren=Knopf("Link kopieren",229,415,178,48,false,async delegate {await Suche(true);});
            spielen=Knopf("Spiel starten",474,415,218,48,false,delegate{Starten();});
            FormClosing+=delegate(object sender,FormClosingEventArgs e){
                if(arbeit && e.CloseReason==CloseReason.UserClosing)e.Cancel=true;
            };
            Shown+=async delegate {if(direkt && aktiv)await Teilen();};
            KeyPreview=true;
            KeyDown+=delegate(object sender,KeyEventArgs e){if(e.KeyCode==Keys.Escape && !arbeit)Close();};
            Schalten(false);
        }
        int Z(float n){return (int)Math.Round(n*zoom);}
        Taste Knopf(string name,int x,int y,int w,int h,bool akzent,EventHandler click){
            var t=new Taste(name,akzent);
            t.SetBounds(Z(x),Z(y),Z(w),Z(h));
            t.Font=new Font("Segoe UI",zoom*(h==52?16:15),FontStyle.Bold,GraphicsUnit.Pixel);
            t.Click+=click;
            Controls.Add(t);return t;
        }
        void Textblock(Graphics g,string inhalt,int x,int y,int w,int h,float size,Color c,bool fett=false,bool mono=false){
            using(var font=new Font(mono?"Consolas":"Segoe UI",size*zoom,fett?FontStyle.Bold:FontStyle.Regular,GraphicsUnit.Pixel)){
                var flags=TextFormatFlags.NoPrefix|TextFormatFlags.NoPadding|TextFormatFlags.WordBreak|TextFormatFlags.EndEllipsis;
                TextRenderer.DrawText(g,inhalt,font,new Rectangle(Z(x),Z(y),Z(w),Z(h)),c,flags);
            }
        }
        protected override void OnPaint(PaintEventArgs e){
            base.OnPaint(e);
            var g=e.Graphics;g.SmoothingMode=SmoothingMode.AntiAlias;g.InterpolationMode=InterpolationMode.HighQualityBicubic;
            var top=new Rectangle(0,0,Z(W),Z(164));
            if(titel!=null)g.DrawImage(titel,new Rectangle(Z(229),0,Z(495),Z(164)),0,(int)(titel.Height*.361),titel.Width,(int)(titel.Width*164f/495f),GraphicsUnit.Pixel);
            using(var brush=new LinearGradientBrush(top,Grund,Color.Transparent,0f)){
                brush.InterpolationColors=new ColorBlend(4){Colors=new[]{Grund,Grund,Color.FromArgb(101,Grund),Color.FromArgb(16,Grund)},Positions=new[]{0f,.347f,.735f,1f}};
                g.FillRectangle(brush,top);
            }
            using(var pen=new Pen(Kante,1f)){g.DrawLine(pen,0,Z(164),Width,Z(164));g.DrawLine(pen,Z(32),Z(392),Z(692),Z(392));}
            using(var pen=new Pen(Mint,Math.Max(1f,zoom*2f))){
                Point[] shield={new Point(Z(34),Z(32)),new Point(Z(43),Z(29)),new Point(Z(52),Z(32)),new Point(Z(51),Z(41)),new Point(Z(43),Z(49)),new Point(Z(35),Z(41))};
                g.DrawPolygon(pen,shield);
                g.DrawLines(pen,new[]{new Point(Z(39),Z(38)),new Point(Z(42),Z(41)),new Point(Z(47),Z(35))});
            }
            Textblock(g,"TEILEN & UPDATES",65,30,260,26,15,Mint,true,true);
            Textblock(g,"SICHERHEIT NORD",31,54,387,38,28,Hell,true);
            Textblock(g,"SIMULATOR",31,87,363,33,23,Mint,true);
            Textblock(g,"Version "+aktuell.ToString(3)+"    /    Windows x64",34,118,340,35,15,Blass);
            Textblock(g,status,32,186,654,38,25,fehler?Color.FromArgb(255,195,135):Hell,true);
            Textblock(g,info,33,229,657,65,16,Blass);
            if(prozent>=0) {
                using(var rest=new SolidBrush(Kante))g.FillRectangle(rest,Z(33),Z(289),Z(659),Z(4));
                using(var voll=new SolidBrush(Mint))g.FillRectangle(voll,Z(33),Z(289),Z(6.59f*prozent),Z(4));
            }
        }
        void Schalten(bool busy){
            arbeit=busy;
            foreach(var t in new[]{online,import,teilen,kopieren,spielen})t.Enabled=aktiv&&!busy;
            online.Text=neu==null?"Updates suchen":"Version "+neu.Stand+" installieren";
            teilen.Text=ort==null?"ZIP erstellen":"Ordner öffnen";
            if(!aktiv)spielen.Enabled=online.Enabled=import.Enabled=teilen.Enabled=false;
            Invalidate();
        }
        void Meldung(string titelText,string text,bool warnung=false) {
            prozent=-1;status=titelText;info=text;fehler=warnung;schritt="";Invalidate();
        }
        void Fehler(Exception e){
            if(e is WebException){
                var w=(WebException)e;
                var r=w.Response as HttpWebResponse;
                if(r!=null)using(r){
                    if(r.StatusCode==HttpStatusCode.NotFound){
                        Meldung("Keine öffentliche Version gefunden","Möglicherweise ist das Projekt privat oder noch nicht veröffentlicht. Du kannst weiterhin spielen oder eine Update-ZIP auswählen.",true);return;
                    }
                    if((int)r.StatusCode==429 || r.StatusCode==HttpStatusCode.Forbidden){
                        Meldung("GitHub ist gerade nicht verfügbar","Versuche es später erneut oder verwende die ZIP. Dein Spiel bleibt unverändert.",true);return;
                    }
                }
                Meldung("GitHub nicht erreichbar","Prüfe die Internetverbindung. Spielen und die Installation aus einer ZIP funktionieren auch offline.",true);
            } else if(e is UnauthorizedAccessException) Meldung("Kein Schreibzugriff","Verschiebe den vollständigen Spielordner zum Beispiel nach Dokumente und versuche es erneut.",true);
            else if(e is FileNotFoundException) Meldung("Eine Datei fehlt","Entpacke alle Dateien aus dem ursprünglichen ZIP-Archiv in denselben Ordner.",true);
            else if(e is System.Security.Cryptography.CryptographicException) Meldung("Ungültige Signatur","Dieses Paket konnte nicht bestätigt werden. Verwende die unveränderte ZIP.",true);
            else Meldung("Vorgang angehalten",e.Message,true);
        }
        Paket.Fortschritt Anzeige(int von,int bis){
            int zuletzt=-1;
            return delegate(int anteil,string text){
                int jetzt=von+(bis-von)*anteil/100;
                if(jetzt==zuletzt)return;
                zuletzt=jetzt;
                if(!IsDisposed&&IsHandleCreated)BeginInvoke((Action)delegate{
                    if(!arbeit)return;
                    schritt=text;prozent=jetzt;info=schritt+"   ·   "+jetzt+" %";Invalidate();
                });
            };
        }

        async Task Suche(bool link) {
            Schalten(true);Meldung("GitHub wird geprüft","Suche die neueste stabile Version von "+GitHub.Repo+" …");
            try{
                var resultat=await Task.Run(()=>GitHub.Pruefen());
                neu=resultat.Stand>aktuell?resultat:null;
                if(link){
                    Clipboard.SetText(GitHub.Direkt);
                    Meldung("Downloadlink kopiert","Der Link führt immer zur neuesten öffentlichen Windows-ZIP. Aktuell ist das Version "+resultat.Stand+".");
                }else if(neu==null){
                    Meldung("Du bist auf dem neuesten Stand","Installiert ist Version "+aktuell+". Auf GitHub steht Version "+resultat.Stand+" bereit.");
                }else{
                    string groesse=(resultat.Datei.size/1048576d).ToString("0.#",CultureInfo.GetCultureInfo("de-DE"));
                    Meldung("Version "+neu.Stand+" ist verfügbar","Download "+groesse+" MB. Die bisherige Version wird im Spielordner gesichert. Spielstände und Einstellungen bleiben erhalten.");
                }
            }catch(Exception e){Fehler(e);}
            finally{Schalten(false);}
        }
        async Task Importieren(){
            using(var f=new OpenFileDialog{Title="Update für Sicherheit Nord Simulator auswählen",Filter="Spielpaket (*.zip)|*.zip",CheckFileExists=true,Multiselect=false,RestoreDirectory=true}){
                if(f.ShowDialog(this)!=DialogResult.OK)return;
                await Aktualisieren(f.FileName,null);
            }
        }
        async Task Aktualisieren(string lokal,VersionImNetz release){
            Schalten(true);
            string zwischen=null,download=null;
            try{
                if(Paket.SpielLaeuft(dir))throw new IOException("Schließe zuerst das Spiel und versuche es noch einmal.");
                zwischen=Paket.Neu(dir,".nw-update-");
                if(release!=null){
                    Meldung("Version "+release.Stand+" wird geladen","Verbinde mit GitHub …");
                    download=Path.Combine(dir,".nw-download-"+Guid.NewGuid().ToString("N")+".zip");
                    var transfer=Anzeige(0,66);
                    await Task.Run(()=>GitHub.Laden(release,download,transfer));
                    lokal=download;
                }
                Meldung("Paket wird geprüft","Inhalt und Signatur werden vor der Installation überprüft.");
                var fort=Anzeige(release==null?0:66,88);
                var paket=await Task.Run(()=>Paket.Entpacken(lokal,zwischen,release==null?null:release.Stand,fort));
                if(paket.Stand<=aktuell){
                    Meldung("Keine Änderung nötig","Die ZIP enthält Version "+paket.Stand+". Auf diesem PC ist bereits Version "+aktuell+" installiert.");
                    return;
                }
                if(release==null && MessageBox.Show(this,"Version "+paket.Stand+" ist geprüft. Möchtest du Version "+aktuell+" ersetzen und die bisherige Version im Spielordner sichern?","Update installieren",MessageBoxButtons.YesNo,MessageBoxIcon.Question,MessageBoxDefaultButton.Button2)!=DialogResult.Yes) {
                    Meldung("Update abgebrochen","Die installierte Version bleibt unverändert.");return;
                }
                Meldung("Update wird installiert","Die aktuelle Version wird gesichert.");
                var install=Anzeige(88,100);
                string alt=await Task.Run(()=>Paket.Installieren(dir,zwischen,paket.Stand,install));
                aktuell=paket.Stand;
                neu=null;ort=null;
                Meldung("Version "+aktuell+" ist installiert","Du kannst jetzt spielen. Die vorherige Version liegt im Spielordner unter „"+Path.GetFileName(alt)+"“.");
            }catch(Exception e){Fehler(e);}
            finally{
                if(download!=null)try{File.Delete(download);}catch(IOException){}catch(UnauthorizedAccessException){}
                Paket.Aufraeumen(zwischen);
                Schalten(false);
            }
        }
        async Task Teilen(){
            if(ort!=null){
                try{Process.Start(new ProcessStartInfo(Path.GetDirectoryName(ort)){UseShellExecute=true});}
                catch(Exception e){Fehler(e);}
                ort=null;Schalten(false);return;
            }
            using(var f=new SaveFileDialog{Title="Spiel als ZIP weitergeben",Filter="ZIP-Archiv (*.zip)|*.zip",DefaultExt="zip",FileName="Sicherheit-Nord-Simulator-"+aktuell+"-Windows-x64.zip",OverwritePrompt=true,AddExtension=true,RestoreDirectory=true,InitialDirectory=Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments)}){
                if(f.ShowDialog(this)!=DialogResult.OK){if(direkt)Close();return;}
                Schalten(true);
                Meldung("Spiel wird verpackt","Nur die freigegebenen Dateien kommen in die ZIP.");
                try{
                    string ziel=f.FileName;
                    var fort=Anzeige(0,100);
                    await Task.Run(()=>Paket.Verpacken(dir,ziel,fort));
                    ort=ziel;
                    Meldung("ZIP zum Teilen erstellt","„"+Path.GetFileName(ort)+"“ ist fertig. Deine Spielstände und Einstellungen sind nicht enthalten.");
                } catch(Exception e){Fehler(e);}
                finally{Schalten(false);}
            }
        }
        void Starten(){
            try{
                if(Paket.SpielLaeuft(dir)){Close();return;}
                var name=Path.Combine(dir,"Nordwache.exe");
                if(Vertrauen.ExeVersion(name)!=aktuell)throw new IOException("Die Spieldatei wurde verändert. Öffne das Update-Programm erneut.");
                Process.Start(new ProcessStartInfo(name){WorkingDirectory=dir,UseShellExecute=false});
                Close();
            }catch(Exception e){Fehler(e);}
        }
        protected override void Dispose(bool disposing){
            if(disposing && titel!=null)titel.Dispose();
            base.Dispose(disposing);
        }
    }

    internal static class Programm
    {
        [STAThread]
        public static void Main(string[] args){
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
            string basis=Path.GetFullPath(AppDomain.CurrentDomain.BaseDirectory);
            bool zuerst;
            string id;
            using(var hash=System.Security.Cryptography.SHA256.Create())
                id=Vertrauen.Hex(hash.ComputeHash(Encoding.UTF8.GetBytes(basis.ToUpperInvariant()))).Substring(0,24);
            using(var einmal=new Mutex(true,@"Local\Nordwache_Release_"+id,out zuerst)){
                if(!zuerst){MessageBox.Show("Das Update-Programm ist für diesen Ordner bereits geöffnet.","Sicherheit Nord Simulator");return;}
                try{Application.Run(new Fenster(basis,args.Length==1 && args[0]=="--teilen"));}
                catch(Exception e){MessageBox.Show("Das Programm konnte nicht starten. "+e.Message,"Sicherheit Nord Simulator",MessageBoxButtons.OK,MessageBoxIcon.Error);}
                finally{einmal.ReleaseMutex();}
            }
        }
    }
}
