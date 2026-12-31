// Eigenes Schilder- und Materialatelier für Nordwache
#define NOMINMAX
#include <windows.h>
#include <gdiplus.h>
#include <cmath>
#include <string>
#include <random>
#include <algorithm>
#include <vector>
#include <iostream>
using namespace Gdiplus;
using namespace std;
constexpr double tau=6.283185307179586;
CLSID png;
mt19937 rnd(32008);
float rf(float a=0,float b=1){return a+(b-a)*float(rnd())/float(rnd.max());}
Color color(int h,int alpha=255){return Color(alpha,(h>>16)&255,(h>>8)&255,h&255);}
struct Canvas{
 Bitmap b; Graphics g; int w,h;
 Canvas(int w,int h,int bg=-1):b(w,h,PixelFormat32bppARGB),g(&b),w(w),h(h){
  g.SetSmoothingMode(SmoothingModeAntiAlias);
  g.SetTextRenderingHint(TextRenderingHintAntiAliasGridFit);
  g.Clear(bg<0?Color(0,0,0,0):color(bg));
 }
 void save(wstring name){if(b.Save((L"art/"+name+L".png").c_str(),&png,nullptr)!=Ok)throw runtime_error("PNG schreiben");}
 void line(int c,float thick,float a,float b,float x,float y,int alpha=255){
  Pen p(color(c,alpha),thick);g.DrawLine(&p,a,b,x,y);
 }
 void fill(int c,float x,float y,float a,float b,int alpha=255){
  SolidBrush br(color(c,alpha));g.FillRectangle(&br,x,y,a,b);
 }
 void ellipse(int c,float x,float y,float a,float b,int alpha=255){
  SolidBrush br(color(c,alpha));g.FillEllipse(&br,x-a,y-b,2*a,2*b);
 }
 void ring(int c,float width,float x,float y,float a,float b){
  Pen p(color(c),width);g.DrawEllipse(&p,x-a,y-b,2*a,2*b);
 }
 void bez(int c,float w,float a,float b,float x,float y,float u,float v,float l,float m){
  Pen p(color(c),w);g.DrawBezier(&p,a,b,x,y,u,v,l,m);
 }
 void poly(int c,vector<PointF> pts,int alpha=255){SolidBrush br(color(c,alpha));g.FillPolygon(&br,pts.data(),(int)pts.size());}
 void label(wstring txt,int c,float x,float y,float w,float h,const wchar_t* name=L"Arial",int st=FontStyleBold,float angle=0,bool arabic=false){
  auto state=g.Save();
  Font font(name,100,st,UnitPixel);
  SolidBrush brush(color(c));StringFormat fmt(StringFormat::GenericTypographic());
  if(arabic)fmt.SetFormatFlags(StringFormatFlagsDirectionRightToLeft);
  fmt.SetAlignment(StringAlignmentCenter);fmt.SetLineAlignment(StringAlignmentCenter);
  RectF area;g.MeasureString(txt.c_str(),-1,&font,PointF(0,0),&fmt,&area);
  g.TranslateTransform(x,y);g.RotateTransform(angle);
  g.ScaleTransform(w/max(1.f,area.Width),h/max(.1f,area.Height));
  g.DrawString(txt.c_str(),-1,&font,PointF(0,0),&fmt,&brush);
  g.Restore(state);
 }
 void logo(float x,float y,float h){
  fill(0xe83139,x-h*.83f,y-h*.635f,h*1.66f,h*.192f);
  label(L"SICHERHEIT",0xffffff,x,y-h*.13f,h*3.48f,h*.74f,L"Arial Black",FontStyleRegular);
  fill(0xe83139,x-h*.83f,y+h*.175f,h*1.66f,h*.192f);
  label(L"NORD",0xffffff,x,y+h*.564f,h*.96f,h*.443f,L"Arial Black",FontStyleRegular);
 }
 void crest(float x,float y,float s,int c){
  auto state=g.Save();g.TranslateTransform(x,y);g.ScaleTransform(s,s);
  ring(c,3,0,0,121,121);
  for(int m:{-1,1}){
   auto st=g.Save();g.ScaleTransform(float(m),1);
   bez(c,6,-75,26,-32,23,-7,44,40,81);
   bez(c,2,-72,23,-36,12,13,51,40,81);
   line(c,7,30,58,16,76);ellipse(c,43,83,5,5);
   bez(c,7,0,32,1,16,-2,-18,0,-41);
   for(int i=0;i<5;i++){
    float a=i*13;
    bez(c,5,0,-39,8,-70+a*.42,36+a*.19,-76+a*.62,23+22*sin(.74*i),-79+a*1.25);
   }
   for(int i=0;i<6;i++)line(c,3,0,-36+i*11,6,-43+i*11);
   g.Restore(st);
  }
  g.Restore(state);
 }
};
// Tangentennormalen mit positivem Y für die GLB-Studie. Der Spielshader
// legt in B die Abschattung ab. Im GLB wird dort stattdessen die dritte
// Komponente des normierten Vektors gebraucht. V wächst beim Wechsel
// nach Blender in die entgegengesetzte Richtung.
void studioRelief(const wchar_t* name,int w,int h,const vector<unsigned>& field){
 vector<unsigned> normals(field.size());
 for(size_t i=0;i<field.size();++i){
  auto v=field[i];
  int x=(v>>16)&255u,y=(v>>8)&255u;
  float u=(x-127.5f)/127.5f,t=(127.5f-y)/127.5f;
  float s=127.5f/sqrtf(u*u+t*t+1.f);
  auto map=[&](float a){return unsigned(clamp(int(128.f+s*a),0,255));};
  normals[i]=0xff000000u|(map(u)<<16)|(map(t)<<8)|map(1.f);
 }
 Bitmap b(w,h,4*w,PixelFormat32bppARGB,(BYTE*)normals.data());
 if(b.Save(name,&png,nullptr)!=Ok)throw runtime_error("Normalen fuer die Fahrzeugstudie fehlen");
}
#include "Flotte.hpp"
#include "Tasten.hpp"
void signs(){
 int blue=0x005666,night=0x102837,ivory=0xf5ebca,yellow=0xf5c15f;
 {Canvas p(1024,432);p.logo(512,205,284);p.save(L"logo");}
 {Canvas p(1024,432,blue);p.logo(512,205,260);p.save(L"marke");}
 {Canvas p(1024,512,blue);p.logo(490,234,225);p.save(L"heck");}
 {Canvas p(1024,256,0xf2f5ee);
  p.fill(0x28549e,0,0,110,256);p.ring(0xffcd48,6,56,60,30,30);p.label(L"D",0xffffff,55,184,60,100);
  p.label(L"SN",0x13181c,285,130,258,245);p.ellipse(0x225370,485,67,34,34);p.ring(0xd14140,6,485,175,40,40);
  p.label(L"NW 21",0x13181c,769,130,435,245);
  p.fill(0xf2f5ee,114,0,320,256);p.fill(0xf2f5ee,531,0,493,256);
  p.label(L"B",0x13181c,306,130,147,245);p.label(L"KT 43",0x13181c,769,130,435,245);p.save(L"kenn_kt");
  p.fill(0xf2f5ee,531,0,493,256);p.label(L"EL 73",0x13181c,769,130,435,245);p.save(L"kenn_zivil");}
 {Canvas p(512,512,0x18443d);p.crest(256,256,1.9f,0xe7be61);p.save(L"wappen");}
 {Canvas p(1024,608,0x00613c);
  p.label(L"لا إله إلا الله محمد رسول الله",0xffffff,512,242,721,318,L"Arial",FontStyleBold,0,true);
  p.bez(0xffffff,14,231,402,310,432,565,412,785,416);p.line(0xffffff,12,692,389,692,448);
  p.bez(0xffffff,10,783,416,786,436,778,441,704,440);p.save(L"fahne");}
 {Canvas p(1536,256,0xcac5b9);
  p.label(L"سفارة المملكة العربية السعودية",0x483e30,768,86,1098,162,L"Arial",FontStyleBold,0,true);
  p.label(L"BOTSCHAFT DES KÖNIGREICHS SAUDI-ARABIEN",0x493f33,768,191,1390,95);
  p.save(L"botschaft");}
 {Canvas p(1024,144,night);p.fill(0x119489,0,0,12,144);p.label(L"EMPFANG",ivory,308,70,442,97);p.label(L"RECEPTION",0x96acae,759,74,320,66);p.save(L"empfang");}
 {Canvas p(1024,160,night);p.fill(blue,0,0,294,160);p.logo(150,76,68);p.label(L"TORWACHE",0xf4f5ec,662,78,532,115);p.save(L"wache");}
 {Canvas p(256,512,night);p.fill(0x009481,0,0,256,16);p.label(L"34",ivory,128,134,173,201);
  p.line(0x778481,2,24,248,232,248);p.label(L"ANMELDUNG",0xffffff,127,302,214,44);p.label(L"VISITORS",0xa9bbc0,127,360,149,35);
  p.poly(0xf5b86b,{{107,410},{149,410},{128,446}});p.save(L"tor");}
 {Canvas p(1024,256,0xecf1f0);p.label(L"KONTOR",night,508,104,869,177,L"Arial Black",0);p.label(L"KURIERDIENST",0xbd5329,507,209,655,62);p.save(L"kurier");}
 {Canvas p(512,384,0xe3e5e3);p.fill(0x136b75,0,0,512,90);p.label(L"BESUCH",0xffffff,260,44,235,65);
  p.ellipse(0x5c7583,104,187,45,48);p.ellipse(0x5c7583,104,288,78,58);for(int i=0;i<4;i++)p.fill(0x425366,226,137+i*38,rf(95,242),15);
  for(int i=0;i<55;i+=2)p.fill(night,220+4.4f*i,302,rf(3,8),50);p.save(L"pass");}
 // Nummern und Farben der Spielausweise. Auf dem hellen Feld links
 // erscheint im Material das zugehörige Porträt aus der Besucherkontrolle.
 for(int i=14;i<=16;i++){
  Canvas p(672,480,0xf2f5f2);
  p.fill(0x125968,0,0,672,109);
  p.fill(0x118581,0,105,672,7);
  p.label(L"BESUCH",0xffffff,180,59,263,73);
  p.label(L"TORWACHE",0xbee9e6,542,61,163,38);
  p.fill(0xa6bfcb,43,143,216,252);
  p.fill(0x125968,43,415,216,10);
  p.label(L"TAGESAUSWEIS",0x306872,459,175,300,42);
  p.label(wstring(L"G-")+to_wstring(i),night,458,263,293,124,L"Arial Black",FontStyleRegular);
  p.line(0xa6bfcb,3,308,340,604,340);
  p.label(L"GÜLTIG AM BESUCHSTAG",0x354856,460,380,308,35);
  p.label(L"BITTE ZURÜCKGEBEN",0x355969,459,420,277,28);
  p.save(wstring(L"besuch")+to_wstring(i));
 }
 {Canvas p(512,512,0x103246);p.fill(0x00767a,0,0,512,125);p.label(L"WACHRUNDE",0xffffff,256,61,420,74);
  for(int i=0;i<3;i++){Pen a(color(0x8fe7ce),17);int r=57+46*i;p.g.DrawArc(&a,156-r,300-r,r*2,r*2,-45,90);}
  p.ellipse(0xffffff,156,300,17,17);p.label(L"NFC",0xdce9e8,402,438,114,64);p.save(L"leser");}
 // Die Konturen der Ziffern und das P sind als skalierbare Pfade gezeichnet.
 {Canvas p(512,512,0xf5f6ef);
  GraphicsPath frame;
  for(int i=0;i<4;i++)frame.AddArc(REAL(i==1||i==2?456:13),REAL(i>=2?456:13),43.f,43.f,REAL(180+90*i),90.f);
  frame.CloseFigure();
  SolidBrush blueSign(color(0x07549b)),light(color(0xfafbf6));
  p.g.FillPath(&blueSign,&frame);
  GraphicsPath letter;
  letter.AddLine(165,414,165,94);letter.AddLine(165,94,274,94);
  letter.AddBezier(274,94,410,94,408,289,275,289);
  letter.AddLine(275,289,221,289);letter.AddLine(221,289,221,414);
  letter.CloseFigure();letter.StartFigure();
  letter.AddLine(221,144,272,144);letter.AddBezier(272,144,334,144,334,238,272,238);
  letter.AddLine(272,238,221,238);letter.CloseFigure();
  p.g.FillPath(&light,&letter);
  p.save(L"park");
  p.g.Clear(color(0xf5f6ef));p.g.FillPath(&blueSign,&frame);
  p.poly(0xfcfcf6,{{256,47},{472,440},{40,440}});
  constexpr int black=0x141819;
  p.ellipse(black,273,197,22,22);
  p.poly(black,{{245,216},{267,218},{282,244},{290,273},{335,290},{327,308},{270,288},{264,261},{254,299},{296,324},{311,379},{284,379},{274,343},{221,315},{210,302},{226,250},{200,271},{184,304},{166,296},{185,255}});
  p.poly(black,{{218,315},{243,329},{190,379},{153,379}});
  for(int n=-2;n<=2;n++){
   float dx=70.f*n;
   p.poly(black,{{237+dx,392},{275+dx,392},{279+dx*1.12f,425},{233+dx*1.12f,425}});
  }
  p.save(L"ueberweg");}
 {Canvas p(1024,1024,0xf7f8f2);
  p.ring(0xca1828,114,512,512,443,443);
  Pen digit(color(0x141819),67.f);
  GraphicsPath two,zero;
  SolidBrush ink(color(0x141819));
  two.AddBezier(243,448,243,284,491,281,491,448);
  two.AddBezier(491,448,491,514,442,541,357,626);
  two.AddLine(357,626,495,626);two.AddLine(495,626,495,693);
  two.AddLine(495,693,243,693);two.AddLine(243,693,243,632);
  two.AddBezier(243,632,373,506,424,473,424,443);
  two.AddBezier(424,443,424,373,310,371,310,448);
  two.CloseFigure();p.g.FillPath(&ink,&two);
  zero.AddArc(566.f,357.f,182.f,181.f,180.f,180.f);
  zero.AddArc(566.f,479.f,182.f,181.f,0.f,180.f);
  zero.CloseFigure();p.g.DrawPath(&digit,&zero);
  p.save(L"tempo");}
 {Canvas p(256,256,night);p.ring(0xb2b399,5,128,128,112,112);p.label(L"SN",ivory,128,115,148,121);p.fill(0xec4341,65,161,126,12);p.save(L"lenker");}
 // Der alte Platzhalter verbrauchte 57 Werte. Die nachfolgenden
 // Zufallsmuster der übrigen Materialien bleiben unverändert.
 rnd.discard(57);
 {constexpr int pitch=80;
  Canvas p(int(Tasten::w*pitch),int(Tasten::h*pitch),0x2b3136);
  Tasten::each([&](float x,float y,float width,const wstring& text){
   auto surface=text==L"Esc"?0xbb3430:text==L"↵"||y==3.5f&&x>13?0x00737e:0x343b42;
   p.fill(surface,x*pitch,y*pitch,width*pitch,pitch);
   if(text==L" ")return;
   float n=float(text.size());
   p.label(text,0xf5f8f6,(x+width*.5f)*pitch,(y+.5f)*pitch,min(50.f*width,n*22.f),n<3.f?38.f:28.f,L"Segoe UI");
  });
  p.save(L"display");}
}
void ornaments(){
 Canvas p(512,512);
 for(int j=-1;j<2;j++)for(int i=-1;i<2;i++){
  float x=i*512+256,y=j*512+256;
  auto point=[&](double angle,double r){return PointF(x+float(sin(angle)*r),y+float(cos(angle)*r));};
  auto join=[&](PointF a,PointF b,float w){p.line(0xe4e5e1,w,a.X,a.Y,b.X,b.Y);};
  for(int k=0;k<16;k++){
   double a=k*tau/16,dt=tau/32;
   auto r=point(a,53),q=point(a-dt,108),l=point(a+dt,108),h=point(a,204);
   join(r,q,7);join(r,l,7);join(q,h,8);join(l,h,8);
   join(h,point(a+dt,246),7);join(h,point(a-dt,246),7);join(point(a,204),point(a,263),7);
   join(point(a,53),point(a+2*dt,53),7);
   if(k%2==0){
    join(point(a+dt,246),point(a+dt*2,220),6);
    join(point(a-dt,246),point(a-dt*2,220),6);
    join(point(a,263),point(a+2*dt,283),7);join(point(a,263),point(a-2*dt,283),7);
    join(point(a,53),point(a+dt*4,53),6);
   }
  }
  for(int k=0;k<4;k++){
   double a=k*tau/4+tau/8,dt=tau/32;
   join(point(a,263),point(a+dt,304),7);join(point(a,263),point(a-dt,304),7);
   join(point(a,263),point(a,326),7);join(point(a,326),point(a+dt,304),7);join(point(a,326),point(a-dt,304),7);
   join(point(a,326),point(a+.104,330),7);join(point(a,326),point(a-.104,330),7);
  }
 }
 for(int i:{0,512}){p.line(0xf1f0eb,17,0,i,512,i);p.line(0xf1f0eb,17,i,0,i,512);}
 p.save(L"stern");
}
void surface(wstring name,int mode){
 int n=1024;
 Canvas p(n,n,0xffffff);BitmapData data;Rect rect{0,0,n,n};
 p.b.LockBits(&rect,ImageLockModeWrite,PixelFormat32bppARGB,&data);
 vector<float> noise(n*n,0);
 for(int scale=256;scale>=1;scale/=2){
  int period=n/scale;vector<float> r(period*period);
  for(auto &a:r)a=rf(-1,1);
  for(int y=0;y<n;y++)for(int x=0;x<n;x++){
   float dy=y%scale/float(scale),dx=x%scale/float(scale);
   auto f=[&](int i,int j){return r[(y/scale+j)%period*period+(x/scale+i)%period];};
   float val=(1-dy)*((1-dx)*f(0,0)+dx*f(1,0))+dy*((1-dx)*f(0,1)+dx*f(1,1));
   noise[y*n+x]+=val*(scale<4?18:5);
  }
 }
 for(int y=0;y<n;y++)for(int x=0;x<n;x++){
  int pebble=0;
  if(mode==1 || mode==2){
   int w=mode==1?256:512,h=mode==1?128:512;
   int u=(x+(mode==1?(y/h%2)*128:0))%w,v=y%h;
   int d=min(min(u,v),min(w-u,h-v));
   pebble+=d<2?-80:(d<5?(v<5||u<5?14:-22):0);
   pebble+=int(10*sin(3.8*((x-u+n)%n/w)+12.4*(y/h)));
  }
  if(mode==3)pebble=rf(-18,20)+(rf()<.009?rf(-38,24):0);
  int c=clamp(int(220+noise[y*n+x]+pebble),0,255);
  int col=mode==4?Color(255,c,clamp(c+int(noise[y*n+x]*.24),0,255),c).GetValue():Color(255,c,c,c).GetValue();
  ((int*)((char*)data.Scan0+y*data.Stride))[x]=col;
 }
 p.b.UnlockBits(&data);p.save(name);
}
void flora(){
 // Aufgelöste Zweige und eigene, gefiederte Blattflächen mit Mittelrippe.
 Canvas p(1024,1024);
 auto branch=[&](auto &recur,float x,float y,float a,float l,float w,int k)->void{
  float vx=cos(a),vy=sin(a),u=x+vx*l,v=y+vy*l;
  if(u<43||u>981||v<42){u=clamp(u,54.f,971.f);v=max(57.f,v);}
  p.line(0x80715b,w,x,y,u,v);
  if(k>0)for(int j=-1;j<2;j++){
   float offset=j==0?1:rf(.51,.89),t=a+.61*j+rf(-.39,.33);
   recur(recur,x+(u-x)*offset,y+(v-y)*offset,t,l*rf(.572,.84),w*.61,k-1);
  }
  if(k<=1){
   float base=rf(.76,1.14);
   for(int j=0;j<(k==0?7:4);j++){
    float q=rf(.24,1.385),a1=a+(j%2?1:-1)*rf(.26,1.63);
    float px=x+(u-x)*q+rf(-11,11),py=y+(v-y)*q+rf(-11,11);
    float r=rf(14.f,31.f),b=rf(.22,.686),h=cos(a1)*r,g=sin(a1)*r;
    int m=clamp(int(rf(112,229)*base),75,236);
    auto leaf=[&](int side,int light){
     auto pt=[&](float t,float v){return PointF(px+t*h+side*g*b*v,py+t*g-side*h*b*v);};
     int c=(light<<16)+(min(255,light+10)<<8)+int(light*.87);
     p.poly(c,{pt(0,0),pt(.22,.41),pt(.39,.465),pt(.54,.42),pt(.78,.28),pt(1.13,.061),pt(.81,.021)});
    };
    leaf(1,m);leaf(-1,clamp(m+int(rf(-25,29)),54,247));
    p.line(0xdadaac,.92,px,py,px+h*.835f,py+g*.835f,117);
   }
  }
 };
 for(int j=0;j<5;j++){
  float t=-1.582f+float(j-2)*.283f;
  branch(branch,508,990,t,rf(197,255),rf(4,7),5);
 }
 p.save(L"laub");
 Canvas q(256,256);
 for(int j=120;j>0;j--)q.ellipse(0x0d1013,128,128,j,j,int(1+6*pow((120-j)/120.f,1.1)));
 q.save(L"shade");
}
void kioske(){
 Canvas atlas(1024,2048);
 const wchar_t* names[]={L"CAFÉ   LINDEN",L"BUCHHANDLUNG",L"SPÄTKAUF",L"APOTHEKE",L"RADWERK",L"BLUMEN  •  HAUS",L"STADTGALERIE",L"HOTEL  AM  KANAL",L"UFERSTRASSE",L"PARKALLEE",L"FORUM",L"BÄCKEREI",L"STADTPARK",L"KANALBOGEN",L"WESTEND",L"MUSEUM"};
 int palette[]={0x294638,0x752923,0x165290,0x9b2623,0x353942,0x70795e,0x202c38,0x354548,0x224165,0x224165,0x793d29,0x445033,0x295a45,0x1c4868,0x29445e,0x203142};
 for(int i=0;i<16;i++){
  float y=i*128.f;
  atlas.fill(palette[i],0,y,1024,128);
  int f=(i==0||i==7||i==11)?0xffe6af:0xfff9ea;
  if(i==8||i==9||i>=12){
   atlas.line(f,3,12,y+10,1012,y+10);atlas.line(f,3,12,y+118,1012,y+118);
   for(int x:{12,1012})atlas.line(f,3,x,y+9,x,y+119);
  }
  atlas.label(names[i],f,512,y+63,min(822.f,float(wcslen(names[i]))*76),88,(i==0||i==7||i==11)?L"Georgia":L"Arial");
  for(int j=0;j<154;j++)atlas.ellipse(0x1b201c,rf(0,1024),y+rf(1,127),rf(.25,1.75),rf(.52,1.6),37);
 }
 atlas.save(L"laeden");
 Canvas haltestelle(512,512,0x22584c);
 haltestelle.ellipse(0xfde252,256,256,243,243);
 haltestelle.ring(0x296e50,19,256,256,212,212);
 haltestelle.label(L"H",0x206140,254,246,233,324);
 haltestelle.save(L"halt");
 Canvas p(256,256);
 for(int j=0;j<48;j++){
   float q=rf(0,tau),r=rf(13,71);
   p.line(0x292720,rf(.5,5),128,128,128+cos(q)*r,128+sin(q)*r,119);
 }
 for(int j=65;j>0;j--){
   int c=j>44?0x8c8270:(j>34?0x454239:0x151515);
   p.ellipse(c,128+rf(-5,5),128+rf(-4,4),j*rf(.78,1.04),j*rf(.81,1.11),32);
 }
 p.save(L"einschlag");
}
// Kanaldeckel und Gullys besitzen ein eigenes UV-Feld statt vieler
// winziger Dreiecke pro Straße.
void metall(){
 Canvas m(512,512);
 m.ellipse(0x171f25,256,256,250,250);
 m.ring(0x656969,6,256,256,246,246);
 m.ellipse(0x505054,256,256,235,235);
 for(int j=-7;j<=7;++j)for(int i=-7;i<=7;++i){
  if(i*i+j*j>39)continue;
  int x=256+i*29,y=256+j*29;
  m.line(0x292c2e,8,x+1,y+9,x+9,y-6);
  m.line(0x8c8881,5,x-3,y+8,x+5,y-7);
  m.line(0x696b69,4,x-2,y+7,x+5,y-7);
 }
 m.ring(0x2a2a27,5,256,256,192,192);
 m.ring(0x8e877e,3,256,256,196,196);
 for(int i=0;i<36;i++){
  float t=tau*i/36.f,x=cos(t)*214+256,y=sin(t)*214+256;
  m.ellipse(0x858581,x,y+2,11,11);
  m.ellipse(0x1d2123,x,y,10,10);
 }
 m.ellipse(0x434646,256,256,89,89);
 m.ring(0x64645f,4,256,256,87,87);
 m.label(L"BERLIN",0x96928a,256,243,125,34);
 m.label(L"K  400",0x797771,256,279,78,19);
 for(int i=0;i<22098;++i){
  float x=rf(12,500),y=rf(12,500);float r=rf(.39,2.4);
  if((x-256)*(x-256)+(y-256)*(y-256)<61000)m.ellipse(i%2?0x2a231b:0xc0ad99,x,y,r,r*.79,rf(11,54));
 }
 m.save(L"schacht");
 Canvas g(256,256,0x353434);
 g.fill(0x6a6865,6,6,244,244);
 g.fill(0x363739,13,13,230,230);
 for(int j=0;j<9;++j){
  int x=20+j*24;
  g.fill(0x797876,x,18,18,220);
  g.fill(0x0d1318,x+1,19,16,217);
  g.line(0x21272a,4,x+3,19,x+3,236);
 }
 for(int y:{67,123,180}){
  g.fill(0x595c5c,13,y,230,13);
  g.line(0x90928f,2,13,y+1,242,y+1);
 }
 for(int i=0;i<7156;++i)g.ellipse(i%2?0x272622:0xa48d76,rf(0,256),rf(0,256),rf(.23,1.8),rf(.3,1.4),42);
 g.save(L"rost");
}
#include "Kronen.hpp"
#include "Spuren.hpp"
#include "Scheibenfilm.hpp"
#include "Lackspur.hpp"
#include "Optik.hpp"
#include "Tischkarten.hpp"
int main(){
 ULONG_PTR token;GdiplusStartupInput input;
 GdiplusStartup(&token,&input,nullptr);
 CLSIDFromString(L"{557cf406-1a04-11d3-9a73-0000f81ef32e}",&png);
 Tischkarten::build();
 NasseStrasse::maps();
 Scheibenfilm::build();
 Leuchten::bake();
 // Gleiche Wortmarke auf Ladebild und Fahrzeugen.
 {
  Canvas boot(768,432);
  boot.logo(384,185,99);
  boot.label(L"S I M U L A T O R",0x6ee5d5,384,305,217,28);
  boot.save(L"start");
 }
 // Strahlen und feine Querbrüche eines begrenzten Treffers im Verbundglas.
 {
  Canvas q(384,384);
  mt19937 engine(258);
  auto pick=[&](float a,float b){return a+(b-a)*float(engine())/float(engine.max());};
  q.ellipse(0x06212e,192,192,20,20,135);
  q.ring(0xcee7ed,4,192,192,18,18);
  for(int j=0;j<21;j++){
   float t=(j+pick(-.24,.24))*tau/21;
   float x=192,y=192;
   int count=(int)pick(4,13);
   for(int i=0;i<count;i++){
    float a=t+pick(-.32,.32),r=pick(6,15);
    float xx=x+r*cos(a),yy=y+r*sin(a);
    float w=(i<2?4.f:1.f)+1.4f*(count-i)/count;
    q.line(0x132432,w+1,x,y,xx,yy,109);
    q.line(0xe4f7ff,w,x-1,y-1,xx-1,yy-1,230-10*i);
    if(pick(0,1)<.47){
     float f=a+pick(.62,2.1);
     q.line(0xd0eeff,1.6f,xx,yy,xx+cos(f)*r,yy+sin(f)*r,189);
    }
    x=xx;y=yy;
   }
  }
  q.ellipse(0x06121d,192,192,10,10,215);
  q.save(L"glasbruch");
 }
 Lackspur::bake();
 Kronen::bake();
 fuhrpark();signs();ornaments();surface(L"stein",0);surface(L"pflaster",1);surface(L"platte",2);surface(L"asphalt",3);surface(L"rasen",4);flora();kioske();metall();
 GdiplusShutdown(token);cout<<"Texturen fertig\n";
}
