#pragma once
#include "Geometrie.hpp"

// Jede Straßenachse teilt sich dieselben Gussroste, Laubgruppen und Grasbüschel.
// Eine eigene Folge hält Gebäude, Verkehrswege und Fahrzeugfarben unverändert.
namespace Stadtgruen {
std::mt19937 stream(888914);
float sample(float lo=0,float hi=1){return lo+(hi-lo)*float(stream())/float(stream.max());}

void floorPatch(float x,float z,float r){
 auto &surface=(*mesh)["kies"];
 int start=int(surface.verts.size());
 V o{x,.023f,z};
 surface.add(o,Y,0x806848,{.5f,.5f});
 constexpr int n=29;
 for(int i=0;i<n;++i){
  V d=X.yaw(tau*i/n)*sample(.742f,1.076f);
  surface.add(o+d*r,Y,C(0x9b865d)*sample(.83,1.26),{.5f+.52f*d.x,.5f+.52f*d.z});
  surface.indices.insert(surface.indices.end(),{start,start+1+(i+1)%n,start+1+i});
 }
}
void lineTree(float x,float z,float s,bool lawn){
 V origin{x,.026f,z};
 float angle=sample(0,tau);
 if(lawn){
  floorPatch(x,z,.798f*s);
  place("unterholz",origin,angle,{s,.769f+s*.268f,s});
 }else{
  float width=std::clamp(s*.994f,.916f,1.37f);
  floorAt(x,z,1.593f*width,1.593f*width,0x886f55,"kies",1.56f,.0229f);
  place("baumrost",origin,0,{width,1,width});
 }
 if(sample()<.825f)place("streu",origin+Y*(lawn?.002f:.001f),angle,{s,sample(.777f,1.084f),s});
}

// Zwei Gusssegmente, ein umlaufender Rahmen und ein offener Platz für den Stamm.
// Zwischen den konzentrischen Rippen bleibt das Kiesbett sichtbar.
void grate(){
 model("baumrost");
 constexpr int n=64;
 auto point=[](float f,float u,float rise){
  V e=X.yaw(f*tau/n);
  float limit=.79f/max(abs(e.x),abs(e.z));
  return e*(.412f+(limit-.412f)*u)+Y*rise;
 };
 auto cap=[&](float a,float b,float u,float v,C col,float y){
  V x=point(a,u,y),p=point(b,u,y),q=point(b,v,y),r=point(a,v,y);
  quad(x,r,q,p,col,"stahl");
 };
 const C dark=0x292c2c,iron=0x5d5f60,lip=0x83827f;
 for(int j=0;j<n;++j){
  float a=j+(j%(n/2)==0?.055f:0.f),b=j+1-((j+1)%(n/2)==0?.055f:0.f);
  V a1=point(a,0,.017),b1=point(b,0,.017);
  V a2=point(a,1,.017),b2=point(b,1,.017);
  quad(a1,b1,b1-Y*.019,a1-Y*.019,dark,"stahl");
  quad(b2,a2,a2-Y*.018,b2-Y*.018,dark,"stahl");
  cap(a,b,.0,.013,lip,.017);
  cap(a,b,.013,.081,iron*.81,.017);
  cap(a,b,.081,.099,iron,.017);
  cap(a,b,.475,.538,iron,.017);
  cap(a,b,.907,.986,iron,.017);
  cap(a,b,.986,1.,lip,.017);
  float margin=j%4==0?.106f:.237f;
  for(int m=0;m<2;m++){
   float from=m?.538f:.099f,to=m?.907f:.475f;
   cap(a+margin,b-margin,from,to,iron*sample(.86,1.07),.0165f);
   V r=point(a+margin,from,.0165),p=point(a+margin,to,.0165);
   quad(p,r,r-Y*.0164,p-Y*.0164,dark,"stahl");
   V q=point(b-margin,from,.0165),t=point(b-margin,to,.0165);
   quad(q,t,t-Y*.0164,q-Y*.0164,dark,"stahl");
  }
  if(j%8==4){
   V core=point(float(j)+.5,.948,.018);
   cyl(core,.021,.005,0x323535,10,"stahl");
   cyl(core+Y*.0027,.012,.005,0x90938b,6,"stahl");
  }
 }
}
void blade(V p,V f,float length,float width,float rise,C color){
 V side=V(f.z,0,-f.x)*width;
 V end=p+f*length+Y*rise;
 V bend=p+f*(length*.412)+Y*(rise*.736);
 quad(p-side,p+side,bend+side*.64,bend-side*.64,color,"halm",1,.625,0,.375,.517,Y);
 auto &s=(*mesh)["halm"];
 int i=int(s.verts.size());
 s.add(bend-side*.64,Y,color,{0,.375});
 s.add(bend+side*.64,Y,color,{1,.375});
 s.add(end,Y,color*1.186f,{.6,0});
 s.indices.insert(s.indices.end(),{i,i+2,i+1});
}
void lawn(){
 model("unterholz");
 for(int n=0;n<73;n++){
  V p=X.yaw(tau*n*.381967f+sample(-.2,.2))*sample(.476,1.096)-Y*.011;
  float height=sample(.053,.151);
  C c=C(0x6a7626).mix(0xa6a047,sample(.0,.56));
  for(int i=0;i<8;i++){
   V dir=Z.yaw(sample(0,tau));
   blade(p+dir*sample(.01,.054),dir,sample(.023,.126),sample(.0045,.012),height*sample(.566,1.44),c*sample(.79,1.32));
  }
 }
}
void leaf(V p,V f,float size,C c,float curving=.007f){
 V across=V(-f.z,0,f.x)*size*.317f;
 V root=p-f*(size*.57)+Y*.002;
 V tip=p+f*(size*.538)+Y*curving;
 V mid=p+Y*(.58f*curving);
 V a=p-f*(.129f*size),b=p+f*(.213f*size)+Y*(.24*curving);
 for(int j:{-1,1}){
  V outer=a+across*j;
  V front=b+across*(j*.78);
  C col=c*(j==1?1.09f:.869f);
  quad(root,outer,front,mid,col,"halm",1.,.317,.0,.66,.802,Y);
  tri(mid,front,tip,col*.93f,"halm");
 }
 V stem=across*.042;
 quad(root-stem,root+stem,root+stem-f*(size*.182),root-stem-f*(size*.182),c*.77,"halm");
}
void fallen(){
 model("streu");
 const C colors[]={0x967743,0x7b743c,0x927533,0xafa660,0x845d37,0x8a5f2d};
 for(int i=0;i<62;i++){
  V p;
  if(i<43){
   p=V((i%2?-1:1)*sample(.838,1.283),0,sample(-.981,.885));
   if(i%3==0)p=p.yaw(pi*.5);
  }else p=X.yaw(sample(0,tau))*sample(1.217,2.053);
  float r=max(abs(p.x),abs(p.z));
  if(r<1.14f)p.y+=.018f*std::clamp((1.14f-r)/.324f,0.f,1.f);
  leaf(p,X.yaw(sample(0,tau)),sample(.047,.144),colors[i%6]*sample(.71,1.26),sample(.003,.011));
 }
}
void build(){grate();lawn();fallen();}
}
