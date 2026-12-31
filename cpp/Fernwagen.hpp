#pragma once
#include "Geometrie.hpp"

// Die Fernmodelle übernehmen Dachlinie, Schulterhöhe und Radstand aus den
// Blender-Modellen. Alle Teile verwenden denselben Zeichenaufruf. Auch die
// tiefen Schatten und die kleinen Rückspiegel brauchen keine Innenausstattung.
namespace Fernwagen {
constexpr auto skin="fernblech";
struct Typ {
 float w,len,hood,belt,h,glassF,roofF,roofR,glassR,roofW;
 float front,rear,r;
};
constexpr Typ types[]={
 {.895,2.045,.806,1.00,1.465,-.741,-.095,1.409,1.913,.657,-1.219,1.381,.316},
 {.875,2.163,.781,.969,1.433,-.693,-.021,1.916,2.115,.641,-1.320,1.265,.321},
 {.871,2.139,.768,.939,1.396,-.830,-.069,.807,1.517,.641,-1.308,1.202,.323},
 {.875,2.143,.915,1.047,1.581,-.706,-.057,1.770,2.071,.663,-1.282,1.264,.335},
 {.952,2.262,.913,1.164,2.371,-1.538,-.828,2.113,2.248,.838,-1.540,1.271,.328}
};
// Scharnier, Breite, Tiefe und Glashöhe aus Aussenspiegel.py.
// Im Schattenmodell bleiben Klappachse und Umriss auch am Transporter erhalten.
struct Wing { float x,z,cx,cy,rx,ry; };
constexpr Wing wing[]={
 {.882f,-.492f,.957f,1.083f,.105f,.064f},
 {.862f,-.444f,.943f,1.044f,.103f,.063f},
 {.862f,-.659f,.946f,1.023f,.102f,.056f},
 {.878f,-.481f,.961f,1.127f,.106f,.066f},
 {1.013f,-1.384f,1.124f,1.363f,.086f,.165f}
};
using Oct=std::array<V,8>;
Oct ring(float y,float w,float f,float r,float bevel,float backlift=0.f){
 return {{{-w+bevel,y,f},{w-bevel,y,f},{w,y,f+bevel},
  {w,y+backlift,r-bevel},{w-bevel,y+backlift,r},
  {-w+bevel,y+backlift,r},{-w,y+backlift,r-bevel},{-w,y,f+bevel}}};
}
void wheel(V hub,float r,int side){
 // Rundung und Felge liegen in einer Fläche mit der Reifenflanke.
 constexpr int steps=12;
 V out=X*float(side),back=hub-out*.202f;
 C rubber=0x171b1f;
 auto polar=[&](int i){float a=tau*i/steps;return Y*cos(a)+Z*(sin(a)*side);};
 for(int i=0;i<steps;i++){
  V a=polar(i),b=polar(i+1);
  quad(back+a*r,back+b*r,hub+b*r,hub+a*r,rubber,skin);
  quad(hub+a*r,hub+b*r,hub+b*(r*.672f),hub+a*(r*.672f),0x21242a,skin);
  tri(hub,hub+a*(r*.672f),hub+b*(r*.672f),i%2==0?0xb7bdc2:0x454a52,skin);
 }
}
void make(int id){
 const Typ &v=types[id];
 bool van=id==4;
 model("profil"+std::to_string(id));
 C paint(1.f,1.f,1.f,.10f),pane(.173f,.229f,.274f,.20f);
 C beam(.84f,.872f,.91f,.50f),tail(.69f,.058f,.031f,.70f);
 auto connect=[&](const Oct&a,const Oct&b,C c,bool cabin=false){
  for(int j=0;j<8;j++){
   int u=(j+1)%8;
   C col=cabin && j%2==0?pane:c;
   if(cabin && van && j!=0)col=c;
   if(col.a==pane.a){
    V p=a[u],q=a[j],s=b[j],t=b[u];
    auto on=[&](float x,float y){return (p*(1-x)+q*x)*(1-y)+(t*(1-x)+s*x)*y;};
    V m=on(.023f,.04f),n=on(.977f,.04f),o=on(.957f,.94f),r=on(.043f,.94f);
    C trim=0x171b21;
    quad(m,n,o,r,pane,skin,1,1,0,0,.775f);
    quad(p,q,n,m,trim,skin);quad(q,s,o,n,trim,skin);
    quad(s,t,r,o,trim,skin);quad(t,p,m,r,trim,skin);
   }else quad(a[u],a[j],b[j],b[u],col,skin,1,1,0,0,cabin?.86f:.91f);
  }
 };
 float w=v.w,end=v.len,edge=van?.085f:.126f;
 auto foot=ring(.162f,w-.079f,-end+.069f,end-.065f,.171f);
 auto waist=ring(.342f,w-.012f,-end,end,.148f);
 auto line=ring(v.hood-.058f,w,-end+.016f,end-.014f,edge,.035f);
 auto nose=ring(v.hood,w-.037f,-end+.074f,end-.044f,edge,.132f);
 auto belt=ring(v.belt,w-.087f,v.glassF,v.glassR,.141f,van?0.f:.066f);
 auto top=ring(v.h-.065f,v.roofW+.036f,v.roofF,v.roofR,.102f);
 auto cap=ring(v.h,v.roofW-.02f,v.roofF+.142f,v.roofR-.105f,.084f);
 connect(foot,waist,paint*.61f);connect(waist,line,paint);connect(line,nose,paint);
 connect(nose,belt,paint);connect(belt,top,paint,true);connect(top,cap,paint);
 V center=(cap[0]+cap[4])*.5f;
 for(int j=0;j<8;j++)tri(center,cap[(j+1)%8],cap[j],paint,skin);
 for(int side:{-1,1}){
  V flank=X*side;
  for(float z:{v.front,v.rear})wheel(V((w+.004f)*side,v.r,z),v.r,side);
  V a=V((w-.082f)*side,v.belt+.03f,.293f),b=V((v.roofW+.047f)*side,v.h-.068f,.32f);
  if(!van)panel((a+b)*.5f,-Z*(.097f*side),b-a,0x151b21,skin);
  else{
   V p0=V((w-.074f)*side,v.belt,-1.374f),p1=p0+Z*.736f;
   V p2=V((v.roofW+.073f)*side,1.867f,-.638f),p3=p2-Z*.49f;
   if(side>0)quad(p1,p0,p3,p2,pane,skin);
   else quad(p0,p1,p2,p3,pane,skin);
  }
  const auto& aussen=wing[id];
  float arm=aussen.x-w+.139f;
  box(V((aussen.x-.5f*arm+.045f)*side,aussen.cy-aussen.ry*.765f,aussen.z),
      V(arm,.041f,.075f),C(.095f,.115f,.15f,.4f),skin);
  box(V(aussen.cx*side,aussen.cy,aussen.z),
      V(2.f*aussen.rx+.012f,2.f*aussen.ry,.117f),C(.42f,.47f,.52f,.8f),skin);
  V u=V((w-.309f)*side,v.hood-.116f,-end-.003f);
  panel(u,-X*.36f,Y*.124f,0x151b20,skin);
  panel(u+Y*.018f-Z*.009f,-X*.305f,Y*.031f,beam,skin);
  V back=V((w-(van?.173f:.256f))*side,van?1.047f:v.hood+.065f,end-.021f);
  panel(back,X*(van?.119f:.308f),Y*(van?.548f:.154f),0x571620,skin);
  panel(back+Z*.009f,X*(van?.092f:.292f),Y*(van?.52f:.094f),tail,skin);
  panel(V(side*(w-.004f),.335f,0.f),-Z*(2.08f*side),Y*.081f,van?0x252731:0x36393e,skin);
  panel(V(0,.477f,side*(end+.012f)),flank*.495f,Y*.12f,milk,skin);
 }
 panel(V(0,.365f,-end-.005f),-X*1.126f,Y*.199f,0x17212b,skin);
 panel(V(0,v.hood-.152f,-end-.003f),-X*(van?1.067f:.651f),Y*(van?.277f:.175f),0x21242a,skin);
 panel(V(0,.224f,end-.015f),X*1.368f,Y*.076f,0x1b1c21,skin);
 // Die Materialkennung im UV2-Kanal entspricht dem Blender-Export.
 auto &s=(*mesh)[skin];
 for(size_t i=0;i<s.cols.size();++i){
  auto&c=s.cols[i];
  int type=c.a>.99f?0:int(c.a*10.f+.5f);
  if(type==8||type==4)
   s.uv[i]={std::copysign(wing[id].x,s.verts[i].x),type==8?wing[id].z:-.1f};
  else s.uv[i]={float(type),type==1?c.r:1.f};
  c.a=1;
 }
}
void build(){for(int i=0;i<5;i++)make(i);}
}
