#pragma once
// Der Atlas trennt die getönte Oberfläche von der Lichtquelle.
// RGB ist das unbeleuchtete Bauteil. A beschreibt die Leuchtstärke hinter
// der Streuscheibe. Alle vier Kanäle bleiben auch in den Mipmaps gekoppelt.
namespace Leuchten {
struct Glas{float r,g,b,e;};
inline float sat(float x){return clamp(x,0.f,1.f);}
inline float sq(float x){return x*x;}
inline float unit(float x){return x-floor(x);}
inline float fade(float x){
 x=sat(x);return x*x*(3-2*x);
}
inline float gauss(float x){return exp(-sq(x));}
inline float stripe(float x,float w,float d=.005f){return fade((w+d-abs(x))/(2*d));}
inline unsigned pack(Glas c){
 auto channel=[](float v){return unsigned(255*sat(v)+.5f);};
 return (max(1u,channel(c.e))<<24)|(channel(c.r)<<16)|(channel(c.g)<<8)|channel(c.b);
}
Glas xenon(float u,float v,bool wide){
 float x=(u-.5f)*(wide?3.47f:4.76f),y=(v-.5f)*1.928f;
 float r=hypot(x,y),a=atan2(y,x);
 float side=max(abs(2*u-1),abs(2*v-1));
 float flutes=unit(u*(wide?31.f:18.f));
 float rim=.115f+.52f*sq(cos(5.3f*x-.24f))+.124f*flutes;
 float facets=(.205f+.794f*sat(.5f+sin(11*y-1.812f*x*x-.4f)))*(.69f+.31f*cos(17.f*x));
 float bowl=.073f+facets*(.63f+.14f*cos(3.21f*y)+.13f*flutes);
 float vent=max(stripe(unit(v*8)-.5f,.037f),stripe(flutes-.5f,.043f));
 bowl*=1-.482f*vent;
 float s=side>.94f?rim*(1-.833f*fade((side-.95f)*21)):bowl;
 float lit=.052f+.208f*bowl;
 if(r<.894f){
  float chrome=sin(26*a+.61f)*.196f+cos(3*a-.512f)*.34f+.531f;
  s=(.138f+.815f*chrome)*(.482f+.51f*cos(74*r+1.89f))+stripe(r-.809f,.018f)*.382f;
  if(r<.742f)s=.043f+.11f*sat(cos(2*a))+.432f*gauss((r-.693f)*51);
  lit=.011f+.244f*gauss((r-.814f)*21);
 }
 float bl=0;
 if(r<.646f){
  float q=r/.646f;
  float image=.38f*stripe(y+.161f+.521f*x*x,.051f)*stripe(x,.38f);
  float glare=.861f*gauss((y+.334f-.633f*x*x)*28)*gauss((x+.094f)*2.65f);
  float prism=.76f*gauss((x+.27f)*10)*gauss((y+.16f)*12);
  float core=.612f*gauss((r-.574f)*24)*sat(.721f+sin(a+.465f));
  s=.069f+.137f*q*q+.095f*sat(cos(a+.577f))+image+glare+prism+core;
  bl=.14f*sat(.81f+.45f*y)+.168f*sat(-y);
  lit=1.36f*gauss(1.45f*q)+.19f+.33f*gauss((q-.913f)*10);
 }
 float band=gauss((y+.706f-.031f*x)*48)*.309f;
 return {.881f*s+band,.958f*s+.48f*bl+band,s+bl+band,lit};
}
// Drei Lichtleiter mit reflektierender Prismenfläche, umlaufender
// Dichtung, Blinkerfeld und indirekter Beleuchtung zwischen den LEDs.
Glas rear(float u,float v){
 float x=u,y=v+.068f*(x-.5f);
 float edge=min(min(x,1-x)*2.33f,min(y,1-y));
 float ribs=unit(x*75);
 float cell=unit(x*43+(floor(y*14)*.5f));
 float prism=1-abs(cell-.5f)-abs(unit(y*14)-.5f);
 float bloom=0.,guides=0.;
 for(int i=0;i<3;i++){
  float u0=.061f+i*.049f;
  float d=y-.212f-i*.169f+.053f*x+.067f*sq(x);
  float curve=max(0.f,u0-x)*3.02f+max(0.f,x-.913f+i*.023f)*4.3f;
  float q=(d-curve)*10;
  float cut=fade((x-u0+.031f)*165)*fade((.963f-x)*175);
  guides+=stripe(q,.46f,.11f)*cut;
  bloom+=gauss(q*.875f)*cut;
 }
 float line=stripe(y-.724f,.056f,.008f)*stripe(x-.493f,.344f);
 float led=.57f+.43f*gauss((unit(x*22.4f)-.5f)*3.3f);
 float emitter=guides*(.441f+.586f*led)+bloom*.144f+.088f*prism+.044f*line;
 float bezel=fade((edge-.029f)*55);
 float lower=fade((y-.53f)*6);
 float c=(.29f+.126f*ribs+(.165f+.202f*lower)*prism+.184f*guides+.14f*bloom);
 c*=.306f+.694f*bezel;
 float spec=gauss((edge-.071f)*92)*.273f+gauss((y-.17f+.083f*x)*86)*.131f;
 spec+=line*(.076f+.16f*ribs)+.037f*sq(ribs)*bezel;
 return {c+spec,.008f+.091f*c*c+spec*.73f,.016f+.062f*c+spec*.87f,emitter*bezel};
}
// Ein zweiter Atlas für Bauteile aus Metall und Glas. Im oberen Teil liegen
// die Einlasswaben im Maßstab der Stoßfänger, unten die vier Einbauteile.
Glas inlet(float u,float v){
 float x=u*83.12f,y=v*48.f;
 float row=floor(y);
 float a=unit(x+.5f*row)-.5f,b=(unit(y)-.5f)*.8660254f;
 float h=max(abs(a),.8660254f*abs(b)+.5f*abs(a));
 float d=max(abs(b)*1.1547f,abs(a)+abs(b)*.57735f);
 float edge=fade(28.f*(d-.395f));
 float shine=.25f+.54f*sat(.5f+1.23f*b)+.16f*abs(a);
 float rib=fade((h-.269f)*10.f)*(.21f+.14f*shine);
 float wire=stripe(unit(v*69.f)-.5f,.069f,.027f);
 float dark=.031f+.013f*wire+.013f*abs(b);
 float s=dark+.058f*rib+edge*(.068f+.177f*shine)+.074f*stripe(d-.431f,.021f,.029f)*shine;
 return {s*.869f,s*.955f,s*1.038f,.04f+.43f*edge};
}
Glas emblem(float x,float y){
 float r=sqrt(x*x+y*y),a=atan2(y,x);
 float silver=.52f+.32f*cos(a-1.6f)+.21f*cos(3*a+.18f);
 float edge=fade((r-.80f)*41.f)*(.36f+.71f*silver)+.27f*stripe(r-.911f,.021f,.015f);
 float ground=.091f+.177f*sat(-y)+.26f*gauss((y+.531f+.16f*x)*17.f);
 // Zwei gekantete Flügel mit einer schmalen Schattenfuge.
 float cut=fade((.753f-r)*41.f)*fade((abs(x)-.023f)*95.f);
 float z=y+.758f*abs(x)-.197f;
 float wing=fade((.125f-abs(z))*82.f)+.81f*fade((.059f-abs(z-.314f))*49.f)*stripe(x,.487f);
 float c=ground*(1.-fade(16.f*(r-.71f)))+edge+(1.04f-.57f*fade(z*45.f))*cut*wing;
 return {c*.923f,c*.967f,c+.048f,.7f};
}
Glas pin(float x,float y){
 float r=sqrt(x*x+y*y);
 float f=.263f-.059f*y+.089f*gauss((y+.41f)*6.f);
 float edge=.19f+.32f*sat(.5f+.5f*y);
 float c=f*fade((.703f-r)*69.f)+edge*stripe(r-.85f,.076f)+.021f;
 return {.915f*c,.969f*c,1.034f*c,.165f};
}
Glas deflector(float x,float y){
 float h=max(abs(x),abs(y));
 float s=.074f+.17f*gauss((h-.964f)*49.f);
 float light=0.;
 if(h<.823f){
  float g=unit(x*2.44444f);
  float q=y*.871f+.05f;
  float silver=.202f+.509f*gauss(q*2.2f)+.232f*gauss((q-.47f)*11.f);
  float pri=.31f+.748f*stripe(g-.5f,.324f,.15f);
  light=stripe(q-.048f,.372f,.133f)*pri*stripe(x,.79f);
  s=silver*pri*stripe(x,.78f)+.235f*gauss((y+.697f)*48.f);
 }
 return {.9f*s,.968f*s,s*1.052f,light};
}
Glas catseye(float x,float y){
 float d=max(abs(x),abs(y));
 float h=unit(x*35.f+.5f*floor(y*7.f));
 float cube=1.f-abs(h-.5f)-abs(unit(y*7.f)-.5f);
 float e=fade((.939f-d)*44.f);
 float red=.21f+cube*.58f+stripe(y+.478f,.059f)*.204f;
 return {red*e+.084f,.026f*e+.018f,.033f*e+.023f,.18f*e};
}
void trim(){
 constexpr int W=1024,H=768;
 vector<unsigned> cells(W*H);
 for(int j=0;j<H;++j)for(int i=0;i<W;++i){
  float x=(i%256-127.5f)/127.5f,y=(j%256-127.5f)/127.5f;
  Glas c=j<512?inlet((i+.5f)/1024,(j+.5f)/512):
            (i<256?emblem(x,y):i<512?pin(x,y):i<768?deflector(x,y):catseye(x,y));
  cells[j*W+i]=pack(c);
 }
 Bitmap b(W,H,4*W,PixelFormat32bppARGB,(BYTE*)cells.data());
 if(b.Save(L"art/einsaetze.png",&png,nullptr)!=Ok)throw runtime_error("Fahrzeugteile schreiben");
}
// Geprägte Gummiflanke. Die Grafik des Profils auf der Lauffläche bleibt
// unabhängig davon erhalten. Die Farbkanäle codieren Steigung und Relief.
void sidewall(){
 constexpr int N=1024;
 Canvas q(N,N,0x646464);
 auto arc=[&](wstring words,double radius,double middle,double advance,double height,int fill){
  for(int j=0;j<int(words.size());j++){
   double a=middle+advance*(j-.5*(words.size()-1));
   if(words[j]==L' ')continue;
   q.label(wstring(1,words[j]),fill,512+radius*sin(a),512-radius*cos(a),
           radius*advance*.87,height,L"Arial",FontStyleBold,float(a*360/tau));
  }
 };
 for(int i=0;i<680;i++){
  double a=i*tau/680;
  q.line(0x525252,.85f,512+355*sin(a),512-355*cos(a),512+450*sin(a),512-450*cos(a));
 }
 for(int z:{318,328,336,344,354,445,452,459,465}){
  q.ring(0x333333,2,512,512,z-1,z-1);
  q.ring(0x9f9f9f,2,512,512,z,z);
 }
 arc(L"TOURING",405,0,.135,84,0xececec);
 arc(L"ALL SEASON",402,tau*.5,.105,62,0xdddddd);
 arc(L"RADIAL   TUBELESS",416,tau*.25,.052,29,0xcacaca);
 arc(L"OUTSIDE",384,tau*.25,.055,28,0xbfbfbf);
 arc(L"TRACTION",418,-tau*.25,.057,34,0xcccccc);
 arc(L"WEAR INDICATOR",388,-tau*.25,.033,21,0xc0c0c0);
 for(int j=0;j<4;j++)for(int k=0;k<6;k++){
  double a=(j+.5)*tau/4.+(k-2.5)*.0437;
  q.line(0x989898,4,512+375*sin(a),512-375*cos(a),512+434*sin(a+.06),512-434*cos(a+.06));
 }
 q.g.Flush();
 Rect rect(0,0,N,N);
 BitmapData b;
 if(q.b.LockBits(&rect,ImageLockModeRead,PixelFormat32bppARGB,&b)!=Ok)throw runtime_error("Flankenrelief lesen");
 vector<unsigned> cells(N*N);
 auto value=[&](int i,int j){return float(((BYTE*)b.Scan0)[clamp(j,0,N-1)*b.Stride+clamp(i,0,N-1)*4])/255.f;};
 for(int j=0;j<N;++j)for(int i=0;i<N;++i){
  auto grad=[&](int u,int v){return .5f+.416f*(value(i-u,j-v)-value(i+u,j+v));};
  cells[j*N+i]=pack({grad(1,0),grad(0,1),value(i,j),1.});
 }
 q.b.UnlockBits(&b);
 Bitmap m(N,N,4*N,PixelFormat32bppARGB,(BYTE*)cells.data());
 if(m.Save(L"art/flanke.png",&png,nullptr)!=Ok)throw runtime_error("Reifenflanke schreiben");
}
void bake(){
 trim();
 sidewall();
 constexpr int W=1024,H=512;
 vector<unsigned> cells(W*H);
 for(int j=0;j<H;++j)for(int i=0;i<W;++i){
  float v=(j%256+.5f)/256;
  Glas c=j<256?xenon((i%512+.5f)/512,v,i>=512):rear((i+.5f)/1024,v);
  cells[j*W+i]=pack(c);
 }
 Bitmap b(W,H,4*W,PixelFormat32bppARGB,(BYTE*)cells.data());
 if(b.Save(L"art/optik.png",&png,nullptr)!=Ok)throw runtime_error("Lichtatlas schreiben");
}
}
