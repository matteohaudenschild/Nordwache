#pragma once
#include "Stadtgruen.hpp"

namespace Garten {
// Die lokalen Meter in den UV-Koordinaten sind unabhängig von der Position
// des Beckens. So bleiben die Wellen unter den Wasserstrahlen zentriert.
void pool(V o,float radius,int steps,const string &mat){
 auto &s=(*mesh)[mat];
 int start=int(s.verts.size());
 s.add(o,Y,0xffffff,{0,0});
 for(int j=0;j<steps;++j){
  V dir=X.yaw(tau*j/steps)*radius;
  s.add(o+dir,Y,0xffffff,{dir.x,dir.z});
  s.indices.insert(s.indices.end(),{start,start+1+(j+1)%steps,start+j+1});
 }
}

// Jede Bahn ist eine Wurfparabel mit stetigem Querschnitt. Streckenanteil in U,
// Umfang in V. Die Bewegung läuft auf der Bahn weiter über die Segmentgrenzen.
void jet(V source,V dir,int index){
 constexpr int sectors=6,steps=15;
 auto &s=(*mesh)["strahl"];
 V side=dir.cross(Y);
 const C brass=0x8e835d;
 V tangent=(dir*2.523+Y*2.374).unit();
 tube(source-tangent*.18,source,.067,.059,brass,10,"stahl");
 tube(source-tangent*.042,source+tangent*.012,.076,.076,0xa8996d,10,"stahl");
 int start=int(s.verts.size());
 for(int i=0;i<=steps;i++){
  float t=float(i)/steps;
  V p=source+dir*(2.461f*t)+Y*(2.374f*t-3.261f*t*t);
  V axis=(dir*2.461f+Y*(2.374f-6.522f*t)).unit();
  V up=side.cross(axis).unit();
  float radius=.032f+.004f*sin(pi*t)-.003f*t;
  for(int j=0;j<=sectors;j++){
   float f=float(j)/sectors;
   V n=up*cos(tau*f)+side*sin(tau*f);
   s.add(p+n*radius,n,C(.39f+.024f*float(index),.758f,.912f),{t,f});
   if(i&&j){
    int a=start+(i-1)*(sectors+1)+j-1;
    s.indices.insert(s.indices.end(),{a,a+sectors+2,a+1,a,a+sectors+1,a+sectors+2});
   }
  }
 }
}
void spouts(V o){
 pool(o+Y*.489,4.683,64,"becken");
 for(int j=0;j<20;j++){
  V dir=Z.yaw(tau*j/20);
  jet(o+Y*1.336+dir*1.379f,dir,j);
 }
}

void lily(V p,V f,float size){
 using Stadtgruen::sample;
 C leaf=C(0x446c48).mix(0x96a340,sample(.0,.53));
 constexpr int n=15;
 auto at=[&](int i){
  return p+f.yaw(.194f+float(i)*(tau-.388f)/n)*(size*sample(.962,1.05))+Y*sample(.002,.011);
 };
 V a=at(0);
 for(int i=0;i<n;++i){
  V b=at(i+1);
  tri(p,a,b,leaf*sample(.836,1.102f),"halm");
  a=b;
 }
}
void flower(V p,float size,C pink){
 constexpr int n=10;
 V mid=p+Y*.021;
 for(int k=0;k<2;k++){
  C inside=C(0xfdebe4).mix(pink,.44);
  for(int i=0;i<n;i++){
   V dir=Z.yaw(tau*(i+k*.5f)/n);
   V cross=dir.cross(Y)*(.21f*size);
   V belly=mid+dir*(size*(.62f-k*.273f))+Y*(size*(.192f+k*.172f));
   V tip=mid+dir*(size*(.926f-k*.349f))+Y*(size*(.432f+k*.23f));
   V spine=belly-Y*(.074f*size);
   for(int sign:{-1,1}){
    V edge=belly+cross*sign;
    tri(mid,spine,edge,inside,"halm");
    tri(edge,spine,tip,k?inside:pink,"halm");
   }
  }
 }
 ball(mid+Y*(size*.262f),V(.31,.238,.31)*size,0xecc649,8,4,"halm");
}
void border(V p,V out){
 using Stadtgruen::sample;
 for(int i=0;i<34;i++){
  V a=p+out.cross(Y)*sample(-.613,.613)+out*sample(-.259,.294);
  V stem=X.yaw(sample(0,tau));
  float h=sample(.276,.816);
  Stadtgruen::blade(a-Y*.023,stem,sample(.077,.338),sample(.012,.036),h,C(0x8a9b50)*sample(.546,1.237));
  if(i%7==2){
   V top=a+Y*sample(.651,1.068)+stem*.184;
   tube(a,top,.009,.006,0x6a8846,4,"halm",false);
   tube(top-Y*.122,top,.016,.013,0x765633,6,"halm");
  }
 }
}
void gardenPool(V o){
 using Stadtgruen::sample;
 pool(o+Y*.2285,8.24,76,"teich");
 for(int j=0;j<17;j++){
  float angle=float(j)*2.39957f+sample(-.11,.11);
  V out=Z.yaw(angle);
  if(j%3!=0)border(o+out*7.812+Y*.226,out);
  V p=o+out*sample(4.32,6.936)+Y*.2348;
  lily(p,out,.253);
  if(j%4!=3)flower(p,sample(.119,.203),j%3==0?C(0xe189a6):C(0xffe6de));
  for(int i=0;i<6;i++){
   V dir=out.yaw(i*tau/6+sample(-.25,.25));
   lily(p+dir*sample(.421,.782)+Y*(.0007*i),dir,sample(.104,.196));
  }
 }
}

// Am Beckenrand bleiben die gegliederten Decksteine und eine dunkle Wasserfläche
// auch jenseits der Reichweite der bewegten Details sichtbar.
void rim(V o,float r,float R,float water,int n){
 const C stone=0xd6cdb9;
 float y=water+.061f;
 cyl(o+Y*(water-.011),r+.04,.009,0x346168,n,"base");
 for(int j=0;j<n;j++){
  float a=tau*j/n,b=tau*(j+1)/n;
  V start=Z.yaw(a),end=Z.yaw(b);
  V base=o+Y*(water-.028f);
  V top=o+Y*y;
  V i=top+start*r,h=top+end*r;
  V p=top+start*R,q=top+end*R;
  float width=(p-q).length();
  C tint=stone*(.93f+.062f*sin(j*4.820f));
  quad(i,h,q,p,tint,"platte",width/1.76f,(R-r)/1.76f);
  quad(base+start*R,base+end*R,q,p,tint*.927,"platte",width/1.76f,.059f);
  quad(base+end*r,base+start*r,i,h,tint*.78,"platte",width/1.76f,.059f);
  V grout=Y*.0012f;
  quad(i+grout,i+grout+Y.cross(start)*.006,p+grout+Y.cross(start)*.006,p+grout,0x887e6d,"base");
 }
}
void jets(V o){
 if(!scene.contains("fontaene")){
  auto saved=mesh;
  model("fontaene");
  spouts({});
  mesh=saved;
 }
 place("fontaene",o);
 rim(o,4.624,5.032,.489,48);
}
void pond(V o){
 auto saved=mesh;
 model("parkteich");
 gardenPool({});
 mesh=saved;
 place("parkteich",o);
 rim(o,8.169,8.494,.2285,68);
 // Die folgenden Straßen sollen unabhängig vom Pflanzenmodell dieselben
 // Grundrisse wie frühere Spielstände behalten.
 rng.discard(24*3*3);
}
}
