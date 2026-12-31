#pragma once
#include "Geometrie.hpp"
// Im Lenkkranzraum, alle Maße außer der Ärmellänge in Millimetern.
// X läuft zur Außenseite der Hand, Z zum Fahrer, Y am Kranz entlang.
namespace Konfektion {
struct Naht {
 V p,n;
 C farbe;
 UV uv;
 float stoff,biegung;
};
float glatt(float t){
 t=std::clamp(t,0.f,1.f);
 return t*t*(3-2*t);
}
float ecke(float x,float k){
 return std::copysign(std::pow(abs(x),k),x);
}
struct Schnitt {
 V p;
 float w,h;
};
struct Zug {
 vector<Schnitt> bahn;
 Schnitt operator()(float t)const{
  int m=int(bahn.size())-1;
  t=std::clamp(t,.0f,1.f)*m;
  int i=min(m-1,int(t));
  float u=t-i;
  auto a=bahn[max(0,i-1)],b=bahn[i],c=bahn[i+1],d=bahn[min(m,i+2)];
  auto spline=[u](auto a,auto b,auto c,auto d){
   return b+((c-a)+((a*2.f-b*5.f+c*4.f-d)+(b*3.f-a-c*3.f+d)*u)*u)*(u*.5f);
  };
  return {spline(a.p,b.p,c.p,d.p),spline(a.w,b.w,c.w,d.w),spline(a.h,b.h,c.h,d.h)};
 }
 V achse(float t)const{
  return ((*this)(t+.001f).p-(*this)(t-.001f).p).unit();
 }
};
// Jede Stoffbahn hat eigene UV-Ränder. Die Normale folgt den Falten,
// die zweite UV-Koordinate speichert Material und Fingerbeweglichkeit.
template<class F> void bahn(int links,int quer,int lang,F schnitt,const string& name="handschuh"){
 auto& fl=(*mesh)[name];
 int base=int(fl.verts.size());
 auto spiegel=[links](V p){return V(p.x*links,p.y,p.z);};
 int orientation=1;
 for(int y=0;y<=lang;y++)for(int x=0;x<=quer;x++){
  float u=float(x)/quer,t=float(y)/lang;
  auto q=schnitt(u,t);
  V a=schnitt(u+.00031f,t).p-schnitt(u-.00031f,t).p;
  V b=schnitt(u,min(1.f,t+.00031f)).p-schnitt(u,max(0.f,t-.00031f)).p;
  V n=(a*120.f).cross(b*120.f).unit();
  if(n.length()<.8f)n=q.n.unit();
  if(n.dot(q.n)<0.f)n=-n;
  if(x==quer/2 && y==lang/2)orientation=n.dot(a.cross(b))*links<0.f?-1:1;
  fl.add(spiegel(q.p)*.001f,spiegel(n),q.farbe,q.uv);
  fl.uv2.push_back({q.stoff,q.biegung});
 }
 for(int y=0;y<lang;y++)for(int x=0;x<quer;x++){
  int a=base+(quer+1)*y+x,b=a+1,c=b+quer+1,d=c-1;
  if(orientation>0)std::swap(b,d);
  fl.indices.insert(fl.indices.end(),{a,b,c,a,c,d});
 }
}
void hand(int s){
 model(s<0?"hand_l":"hand_r");
 auto kranz=[](V q){
  float t=glatt((62.f-q.z)/47.f);
  q.x-=t*q.y*q.y/374.f;
  return q;
 };
 // Vom Fingeransatz über die Mittelhand zur Manschette.
 Zug ruecken{{{{28,-2,-4},6,31},{{30,-2,3},10.8,40.5},
  {{30.5,-1,14},13.2,45},{{26,-.5,26},17.1,45.4},
  {{20,-2,37},21.8,43.6},{{16,-6,45},23,42},
  {{15,-12,53.8},23,37.7},{{17,-20,61},22.8,34.4},
  {{22,-29,70},23.7,30.1},{{25,-32,75.2},21.8,28.7}}};
 auto panel=[&](float u,float t){
  auto p=ruecken(t);
  float a=tau*u,c=cos(a),h=sin(a);
  float w=ecke(c,.743f);
  V n{c,h,0};
  float band=std::pow(max(0.f,c),2.f);
  float druck=.93f*band*sin(29.f*t+h*2.7f)*glatt((t-.43f)*7.f);
  V q=p.p+V((p.w+druck)*w,p.h*ecke(h,.813f),1.1*h);
  float naht=abs(c-.435f);
  float albedo=(.906f+.1f*band)*(1-.287f*glatt(1-naht*16));
  return Naht{kranz(q),n,(c>.389f?C(0x32383c):C(0x292f33))*albedo,{u*.98f,t*.413f},1.f,0.f};
 };
 bahn(s,36,22,panel);
 // Aufgesetztes, abgerundetes Rückenteil mit elastischen Biesen.
 auto schutz=[&](float u,float v){
  float t=.204f+.608f*v;
  float width=.143f*(.74f+.26f*std::pow(max(0.f,sin(v*pi)),.372f));
  auto p=panel((2*u-1)*width,t);
  float rand=min(min(u,1-u),min(v,1-v));
  float kante=glatt(rand*28.f);
  float rippen=glatt(1.f-abs(std::remainder(v*4.85f+.31f*cos(u*pi),1.f))*4.2f);
  float f=glatt((v-.12f)*10)*glatt((.74f-v)*10)*rippen;
  p.p=p.p+p.n*(.41f+1.93f*kante+f*1.12f);
  p.farbe=C(0x343b3e)*(.63f+.34f*kante+.071f*f);
  p.uv={u*.301f,v*.296f};
  p.stoff=2.f;
  return p;
 };
 bahn(s,22,32,schutz);
 // Einzelne Finger mit gekrümmtem Endglied und flachem Leder am Griff.
 for(int i=0;i<4;i++){
  float y=31.4f-i*20.8f;
  float r=i==3?.887f:i==2?.985f:i==1?1.034f:1.f;
  float tipp=i==3?6.f:i==2?1.f:i==0?1.7f:0.f;
  Zug finger{{{{23,y,35},6.7,9.3},{{29.1,y,28.2},13.9,12.4},
    {{32.5,y,17.4},12.4,11.8},{{31.4,y,4.2},10.8,11.1},
    {{29.4,y,-7.2},10.9,10.6},{{24.6,y,-19.8},10.5,10.1},
    {{12.3,y,-27.9},10.4,10.2},{{.4,y,-30.1},9.45,9.8},
    {{-11.9f+tipp*.51f,y,-27.7},9.8,9.5},{{-20.8f+tipp,y,-21.6f-tipp*.5f},8.9,9.2},
    {{-24.8f+tipp*1.2f,y,-17.5f-tipp},6.72,6.7},{{-26.4f+tipp*1.2f,y,-15.3f-tipp},.6,.6}}};
  bahn(s,14,24,[&](float u,float t){
   auto p=finger(t);
   auto d=finger.achse(t);
   float a=u*tau,c=cos(a),h=sin(a);
   V n{-d.z,.0f,d.x};
   float falte=glatt(1.f-abs(t-.349f)*27.f)+glatt(1.f-abs(t-.624f)*32.f);
   float saum=.43f*glatt(1-abs(c-.103f)*10);
   V q=p.p+n*((p.w-falte*.63f+saum)*ecke(c,.868f)*r)+Y*(p.h*r*ecke(h,.855f));
   q.y+=(i-1.6f)*(.823f-1.53f*t);
   q.x-=(1-r)*4.86f;
   return Naht{kranz(q),n*c+Y*h,(c<.022f?C(0x25292c):C(0x384043))*(.96f-.149f*falte-.219f*saum),
    {u*.314f,t*.526f},1.f,glatt((t-.203f)/.635f)};
  });
  // Segmentierter Schutz der Knöchel
  bahn(s,10,12,[&](float u,float t){
   float v=.075f+.253f*t;
   auto p=finger(v);
   auto d=finger.achse(v);
   float a=(u-.5f)*(1.53f+.41f*sin(t*pi));
   float c=cos(a),h=sin(a);
   V n{-d.z,0,d.x};
   float innen=glatt(9*min(min(u,1-u),min(t,1-t)));
   V q=p.p+n*(p.w*ecke(c,.868f)*r+1.5f+2.42f*innen)+Y*(p.h*r*ecke(h,.855f));
   q.y+=(i-1.6f)*(.823f-1.53f*v);
   q.x-=(1-r)*4.86f;
   return Naht{kranz(q),n*c+Y*h,C(0x30363b)*(.76f+.24f*innen),{u*.086f,t*.133f},4.f,glatt((v-.203f)/.635f)};
  });
 }
 // Daumenballen, Grundglied und einwärts gerollte Spitze. Die Wicklung
 // endet oberhalb der Lenkradtasten und liegt auf der Innenseite an.
 Zug daumen{{{{17,-25,59},9.2,12.4},{{10,-18,51},18.7,20.6},
   {{.4,-9,42.4},19.8,20.3},{{-13.2,1.6,36.3},16.6,17.4},
   {{-22.1,14.4,32.2},13.8,14.1},{{-25.3,25.4,24.3},13.5,12.9},
   {{-27.9,32.1,13.2},12.4,12.1},{{-28.7,35.9,5.6},10.8,11.4},
   {{-27.9,38.1,.2},7.5,7.8},{{-27.5,39.7,-2.4},.56,.63}}};
 auto ballen=[&](float u,float t){
  auto p=daumen(t);
  auto d=daumen.achse(t);
  V r=d.cross(V(.83,.94,.13)).unit(),o=d.cross(r);
  float a=tau*u+.218f*t,c=cos(a),h=sin(a);
  float band=glatt(1-abs(t-.498f)*31.f)+.68f*glatt(1-abs(t-.668f)*37.f);
  V n=r*c+o*h;
  V q=p.p+r*(ecke(c,.894f)*(p.w-.73f*band))+o*(ecke(h,.866f)*p.h);
  float bend=-glatt((t-.186f)/.674f);
  return Naht{kranz(q),n,(c>.516f?C(0x32383d):C(0x393e42))*(1-.225f*band),
   {u*.422f,t*.593f},1.f,bend};
 };
 bahn(s,22,32,ballen);
 // Auf dem Daumen ist die Kappnaht aus der Fahrerperspektive sichtbar.
 for(float line:{.543f,.832f}){
  bahn(s,6,37,[&](float u,float t){
   auto p=ballen(line+.034f*cos(t*pi),.132f+.787f*t);
   auto v=ballen(line+.034f*cos(t*pi)+.001f,.132f+.787f*t);
   float a=tau*u;
   V n=p.n*cos(a)+(v.p-p.p).unit()*sin(a);
   p.p=p.p+p.n*.453f+n*.793f;
   p.n=n;p.farbe=C(0x1e2224);
   p.uv={u,t};p.stoff=6.f;
   return p;
  });
 }
}
void gloves(){hand(-1);hand(1);}
void sleeve(){
 model("aermel");
 // Der Arm reicht vom Handgelenk bis zur Ellenbeuge. Die Z-Achse wird
 // pro Pose auf die Länge des Unterarms skaliert.
 Zug jacke{{{{0,0,-.071},23.7,23.5},{{0,0,-.016},30.2,29.3},{{0,0,.048},32.3,32.1},{{0,0,.096},34,32.2},
    {{0,0,.123},36,33.8},{{0,0,.156},42,37.9},{{0,0,.21},44,41.7},{{0,0,.27},49.1,45.1},
    {{0,0,.315},53,48.5},{{0,0,.369},51.3,47.6},{{0,0,.429},55.6,52.8},
    {{0,0,.496},59.6,56.9},{{0,0,.565},59.2,56.9},{{0,0,.649},62.6,59.7},
    {{0,0,.73},65.7,62.2},{{0,0,.821},69,65.8},{{0,0,.92},73,69},{{0,0,1.08},77.3,72.8}}};
 auto mantel=[&](float u,float v){
  auto p=jacke(v);
  float a=tau*u,c=cos(a),h=sin(a),z=p.p.z;
  float roll=glatt((z-.137f)/.159f);
  float b=12.19f*z+.73f*cos(2*a+.94f)+.52f*sin(a+1.4f);
  float welle=sin(5.2f*b-1.6f*c)+.518f*sin(8.7f*b+c*1.38f);
  float k=1.f+roll*(.053f*welle+.041f*sin(3*a+z*13.4f)+.046f*cos(5*a+z*4.3f));
  float knick=std::pow(max(0.f,cos(a*3+z*7.2f)),4.f)*.052f*roll;
  float saum=glatt(1-abs(c-.314f)*16.f);
  V q(p.w*c*(k-knick),p.h*h*(k-knick),1000*z);
  q.y-=8.34f*sin(z*pi);
  q.z+=roll*(10.7f*sin(2*a+z*3)+8.7f*sin(3*a))+3.f*c;
  float l=.943f+roll*.06f*welle-.112f*saum;
  C farbe=z<.125f?C(0x282e32):C(0x263645);
  return Naht{q,V(c,h,0),farbe*l,{u,z},z<.125f?1.f:3.f,0.f};
 };
 bahn(1,40,90,mantel,"uniformstoff");
 struct Saum{float mitte,breite,dicke;int farbe;float art;};
 for(auto b:{Saum{.18,.075,2.1,0x1b2533,3},Saum{.23,.041,1.15,0x115060,3},
             Saum{.556,.034,1.1,0x9ca8a7,5},Saum{.096,.074,2.8,0x20262b,2}}){
  bahn(1,40,10,[&](float u,float v){
   auto p=mantel(u,b.mitte+b.breite*(v-.5f));
   float kanten=glatt(min(v,1-v)*6.f);
   float lift=b.dicke*(.14f+1.31f*kanten)+.77f;
   p.p=p.p+p.n*lift;
   p.farbe=C(b.farbe)*(.53f+.47f*kanten);
   p.stoff=b.art;
   p.uv.v=v;
   return p;
  },"uniformstoff");
 }
}
}
