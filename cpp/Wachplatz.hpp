#pragma once
#include "Geometrie.hpp"
#include "Tasten.hpp"
// Arbeitsplatz. Lokal liegen die positiven X-Koordinaten links, Z führt
// von der Tischkante zu den Fenstern. Alle Abmessungen sind in Metern.
namespace Wachplatz {
const C ink=0x202730, coal=0x121921, rubber=0x121719, alloy=0x9ca8a9, steel=0x596572,
        light=0xe6e5de, rim=0x434d55, navy=0x183648, petrol=0x005765, book=0x026379;
constexpr float table=.9125f;
void lead(V a,V b,V c,V d,float r=.002){
 V last=a;
 for(int i=1;i<=16;i++){
  float t=i/16.f,s=1-t;
  V p=a*(s*s*s)+b*(3*s*s*t)+c*(3*s*t*t)+d*(t*t*t);
  tube(last,p,r,r,rubber,7,"base",false);
  last=p;
 }
}
// Zwei umlaufende Fasen schließen die Kante. Die Platte liegt parallel
// zu X und Z und erhält auf der Oberseite ein durchgängiges UV-Feld.
void tray(V p,float w,float h,float d,float corner,C tone,const string& mat="base",float scale=.44f,float bevel=.003f){
 float b=min(bevel,min(h*.41f,corner*.54f));
 constexpr int steps=4,n=4*steps;
 V q[4][n];
 for(int i=0;i<n;i++){
  int k=i/steps;
  float a=pi*.5f*(k+(i%steps)/float(steps-1));
  float u=k==0||k==3?1.f:-1.f,f=k<2?-1.f:1.f;
  V center=p+V((w*.5f-corner)*u,0,(d*.5f-corner)*f);
  V dir=V(cos(a),0,-sin(a));
  q[0][i]=center+dir*(corner-b)-Y*(h*.5f);
  q[1][i]=center+dir*corner-Y*(h*.5f-b);
  q[2][i]=center+dir*corner+Y*(h*.5f-b);
  q[3][i]=center+dir*(corner-b)+Y*(h*.5f);
 }
 for(int i=0;i<n;i++){
  int j=(i+1)%n;
  for(int m=0;m<3;m++){
   float edge=(q[m][j]-q[m][i]).length()/scale;
   quad(q[m][i],q[m][j],q[m+1][j],q[m+1][i],tone*(m==0?.58f:m==1?.86f:1.04f),mat,edge,h/scale);
  }
  for(int k:{0,3}){
   float side=k==3?1.f:-1.f;
   V mid=p+Y*(side*h*.5f);
   auto& surf=(*mesh)[mat];int start=surf.verts.size();
   for(V point:{mid,q[k][i],q[k][j]})
    surf.add(point,Y*side,tone*(k==3?1.f:.64f),{.5f+(point.x-p.x)/scale,.5f+(point.z-p.z)/scale});
   surf.indices.insert(surf.indices.end(),{start,start+(k?2:1),start+(k?1:2)});
  }
 }
}
void keyboard(){
 constexpr float pitch=.0205f;
 const V center{10.315,table+.016,10.531};
 tray(center,.416,.021,.173,.012,ink);
 tray(center+Y*.010,.404,.008,.159,.008,coal);
 Tasten::each([&](float x,float z,float w,const std::wstring& word){
  V m=center+V((Tasten::w*.5f-x-w*.5f)*pitch,.014f,(Tasten::h*.5f-z-.5f)*pitch);
  V u=-X*(pitch*w-.0018f),v=Z*(pitch-.0017f);
  V a=m-u*.5f-v*.5f;
  V dx=X*.00146,dz=Z*.00147,h=Y*.008;
  V top=a+h-dx+dz;
  V p=u+dx*2,q=v-dz*2;
  C c=(word==L"Esc"?C(0xbc3533):word==L"↵"||(z==3.5f&&x>13)?C(0x00737e):C(0x343b42));
  quad(a,a+u,top+p,top,c*.82f,"base",1,1,0,0,.47f);
  quad(a+u,a+u+v,top+p+q,top+p,c*.96f,"base",1,1,0,0,.56f);
  quad(a+u+v,a+v,top+q,top+p+q,c*.71f);
  quad(a+v,a,top,top+q,c*.89f,"base",1,1,0,0,.56f);
  quad(top,top+p,top+p+q,top+q,white,"display",(w-.062f)/Tasten::w,.938f/Tasten::h,(x+.031f)/Tasten::w,(z+.031f)/Tasten::h);
  if(word==L"F"||word==L"J")box(m+Y*.00813f-Z*.00533f,{.006,.00054,.00125},rim);
 });
 for(int j=0;j<3;j++)box(center+V(-.138f-.012f*j,.014f,.044f),{.006f,.002f,.003f},j==0?C(0x71e9ad):ink,j==0?"licht":"base");
 // Maus, Rad und Daumenauflage.
 V m{10.012f,table+.012f,10.518f};
 ball(m+Y*.008,{.038,.017,.062},rubber,20,7);
 ball(m+Y*.015-Z*.006,{.035,.021,.054},rim,20,8);
 for(int j:{-1,1})ball(m+X*(.016f*j)+Z*.025f+Y*.015f,{.015,.017,.03},ink,16,6);
 tube(m+Y*.030+Z*.019-X*.004,m+Y*.030+Z*.019+X*.004,.009,.009,rubber,14);
 for(int j:{-1,1})tube(m+Y*.030+Z*.019+X*(j*.0025),m+Y*.030+Z*.019+X*(j*.0035),.0093,.0093,alloy,14);
 box(m-Y*.001f-Z*.061f,{.016,.002,.0016},C(0x087c93),"licht");
 lead(m+Z*.055f+Y*.008f,{10.046,.954,10.64},{9.843,.921,10.718},{9.833,.926,10.822});
 lead({10.3,.926,10.601},{10.244,.932,10.71},{9.98,.923,10.699},{9.833,.925,10.822});
 cyl({9.833,.914,10.822},.031,.003,alloy,22,"stahl");
 cyl({9.833,.916,10.822},.027,.003,rubber);
}
void monitors(){
 for(int i=-1;i<=1;i++){
  V p={10.28f+i*.95f,1.306f,10.9f};
  box(p,{.895,.529,.066},ink);
  box(p-Z*.032f,{.897,.528,.032},rubber);
  box(p-Z*.046f,{.865,.493,.014},black);
  box(p+Z*.039f+Y*.029,{.659,.365,.061},rim);
  for(int side:{-1,1}){
   box(p+X*(side*.441),{.01,.524,.071},rim,"stahl");
   for(int j=0;j<7;j++)box(p+V(side*.274f,.095f-.0098f*j,.0704f),{.055,.004,.002},rubber);
  }
  box(p+V(0,-.253f,-.048f),{.887,.019,.004},rim,"stahl");
  box(p+V(-.386f,-.254f,-.051f),{.013,.0035,.003},C(0x69ffc7),"licht");
  for(int j=0;j<4;j++)box(p+V(-.357f+j*.018f,-.254f,-.051f),{.012,.003,.002},black);
  box(p+V(0,-.263f,.065f),{.091,.232,.064},ink);
  box(p+V(0,-.271f,.030f),{.066,.209,.011},rim,"stahl");
  tray(p-Y*.386f+Z*.048f,.371,.015f,.24,.017,ink);
  tray(p-Y*.378f+Z*.048f,.363,.007f,.227,.016,rim,"stahl");
  lead(p+V(.086f,-.13f,.069f),p+V(.035f,-.395f,.161f),p+V(.139f,-.356f,.19f),p+V(.097f,-.395f,.25f),.005);
  lead(p+V(-.061f,-.13f,.07f),p+V(-.028f,-.32f,.102f),p+V(-.166f,-.364f,.18f),p+V(-.239f,-.394f,.26f),.004);
 }
 tray({10.205f,table+.00235f,10.536f},.837,.0047,.349,.029,0x33404a,"auflage",.49f,.0009f);
 keyboard();
}
void journal(){
 V base{9.14,table,10.587};
 tray(base+Y*.006f,.511,.012,.357,.012,book,"leder",.56f);
 for(int j:{-1,1}){
  V m=base+X*(j*.119f);
  for(int row=0;row<8;row++){
   V offset=V(.00081f*sin(row*1.62f),.0134f+row*.003f,.00063f*cos(row*2.7f));
   box(m+offset,{.234,.003,.334},row%2?C(0xece7cc):C(0xfaf7ea));
  }
  box(m+Y*.03685f,{.234,.002,.334},light);
 }
 // Leseband und farbige Register.
 box(base+X*.106f+V(.0,.022f,-.176f),{.012,.001,.056},book,"stoff",.14f);
 for(int j=0;j<3;j++)
  box(base+V(-.244f,.018f+.005f*j,.135f-.042f*j),{.025f,.0015f,.031f},C(j==0?0xba3833:j==1?0xe6a43b:0x219baa));
 V d=V(-.25,0,.968).unit();
 V p=base+V(.318,.0065,-.076);
 tube(p,p+d*.109f,.006,.006,navy,14);
 tube(p+d*.108,p+d*.137,.006f,.001,alloy,14,"stahl");
 tube(p+d*.012,p+d*.017,.0064,.0064,light,14,"stahl");
 tube(p,p-d*.014,.004,.004,steel,14,"stahl");
 rod(p+Y*.005+d*.006,p+Y*.008+d*.045,.003,.003,alloy,"stahl");
}
void drink(){
 V p{11.578f,table,10.589f};
 cyl(p+Y*.0025,.067,.005,0x353a41,40,"leder");
 p=p+Y*.005f;
 C glaze=0xf5f2e7;
 tube(p,p+Y*.009,.038,.046,glaze,40);
 tube(p+Y*.009,p+Y*.117,.046,.048,glaze,40,"base",false);
 // Der innere Mantel ist nach innen gerichtet. Eine zweite, nur um
 // die Längsachse gewandte Außenwand wäre von oben durchsichtig.
 auto rotate=[&](float a,float r,float y){return p+V(sin(a)*r,y,cos(a)*r);};
 for(int i=0;i<40;i++){
  float a=tau*i/40.f,b=tau*(i+1)/40.f;
  auto band=[&](float r,float h,float R,float H,C c){
   quad(rotate(a,r,h),rotate(b,r,h),rotate(b,R,H),rotate(a,R,H),c);
  };
  band(.048,.117,.0475,.1186,glaze);
  band(.0475,.1186,.045,.119,glaze);
  band(.045,.119,.044,.116,glaze);
  band(.044,.116,.0439,.094,0xd4c4ae);
 }
 cyl(p+Y*.092,.0444,.002,0x462112,40,"stahl");
 tube(p+Y*.092,p+Y*.094,.0425,.0437,0xb57632,36,"base",false);
 for(int j=0;j<34;j++){
  float a=j*2.39996f,r=.041f-.002f*sin(j*4.25f),u=.0006f*(1.f+.53f*cos(j*9.72f));
  ball(p+V(r*cos(a),.0931,r*sin(a)),{u,u*.35f,u},0xd0a76a,6,3);
 }
 // Durchgehendes Porzellanprofil mit geglätteten Normalen.
 auto &surface=(*mesh)["base"];
 for(int j=0;j<=26;j++){
  float f=j*pi/26.f;
  V b=p+Y*(.063f+.033f*cos(f))+X*(.041f+.036f*sin(f));
  V outer=V(.033f*sin(f),.036f*cos(f),0).unit();
  for(int t=0;t<=12;t++){
   float w=tau*t/12.f;
   V normal=outer*cos(w)+Z*sin(w);
   int n=int(surface.verts.size());
   surface.add(b+normal*.0074f,normal,glaze,{j/26.f,t/12.f});
   if(j&&t)surface.indices.insert(surface.indices.end(),{n-14,n-1,n,n-14,n,n-13});
  }
 }
 // Banderole entlang der gekrümmten Porzellanwand.
 for(int j=0;j<48;j++){
  float u=j/48.f,v=(j+1)/48.f;
  auto at=[&](float t,float h){
   float a=t*tau,r=.0462f+(h-.009f)*.01852f;
   return p+V(sin(a)*r,h,cos(a)*r);
  };
  quad(at(u,.029),at(v,.029),at(v,.092),at(u,.092),petrol);
  if(j>=15&&j<33){
   auto l=[&](float t,float h){return at(t,h)+V(sin(t*tau),0,cos(t*tau))*.00053;};
   quad(l(u,.039),l(v,.039),l(v,.084),l(u,.084),white,"logo",1.f/18.f,1.f,(j-15)/18.f,0.f);
  }
 }
}
void chair(){
 V p{10.21,.028,9.47};
 tube(p+Y*.035,p+Y*.21,.043,.039,rubber,16);
 tube(p+Y*.15,p+Y*.42,.023,.023,alloy,16,"stahl");
 for(int n=0;n<5;n++){
  V d=X.yaw(n*tau/5.f),a=d.cross(Y);
  V tip=p+d*.327;
  rod(p+Y*.116,tip+Y*.074,.052,.03,ink);
  rod(p+Y*.132,tip+Y*.09,.035,.01,steel,"stahl");
  cyl(tip+Y*.061,.014,.028,rim,10);
  for(int j:{-1,1}){
   V hub=tip+Y*.031+a*(j*.017);
   tube(hub-a*.013,hub+a*.013,.031,.031,rubber,12);
   tube(hub-a*.014,hub+a*.014,.018,.018,rim,12);
  }
 }
 tray(p+V(0,.387f,-.006f),.496,.07,.485,.08,ink);
 tray(p+V(0,.442f,0),.518,.088,.508,.096,0x234358,"stoff",.39f,.026f);
 for(int j:{-1,1}){
  V arm=p+X*(j*.278);
  rod(arm-X*(j*.1f)+Y*.378,arm+Y*.378,.041,.045,rim);
  box(arm+Y*.513,{.049,.276,.069},ink);
  tray(arm+Y*.645,.077,.046,.256,.024,ink,"leder",.37f,.013f);
 }
 rod(p+Y*(.36f),p+Y*(.345f)-Z*.306,.076,.035,ink);
 rod(p+Y*.345f-Z*.306,p+Y*.986f-Z*.355,.082,.035,ink);
 // Gekrümmte Lehne mit seitlicher Wölbung und Lendenstütze.
 auto back=[&](float u,float v){
  float t=u*2.f-1.f;
  float x=t*(.256f-.04f*v+.019f*sin(tau*v));
  float y=.432f+.607f*v-.041f*v*v*t*t;
  float z=-.247f+(.052f-.034f*v)*t*t-.058f*v+.038f*sin(tau*v);
  return p+V(x,y,z);
 };
 for(int j=0;j<12;j++)for(int l=0;l<12;l++){
  float u=j/12.f,v=l/12.f;
  V a=back(u,v),b=back(u+1.f/12,v),c=back(u+1.f/12,v+1.f/12),d=back(u,v+1.f/12);
  V offset=Z*.046;
  quad(a,b,c,d,0x25445d,"stoff",.117,.117,u*1.4,v*1.4);
  quad(b-offset,a-offset,d-offset,c-offset,0x263244,"leder",.117,.117,u*1.4,v*1.4);
  auto bind=[&](V from,V to){
   quad(from,to,to-offset,from-offset,ink);
   tube(from,to,.004,.004,steel,6,"base",false);
  };
  if(l==0)bind(b,a);
  if(l==11)bind(d,c);
  if(j==0)bind(a,d);
  if(j==11)bind(c,b);
 }
 block(p.x,p.z,.555,.585,1.08f);
}
void build(){
 auto previous=mesh;
 model("wachpult");
 // Schreibtisch und Schubkästen.
 tray({10.41f,table-.029f,10.8f},4.85,.058,.968,.032,0xfef5eb,"holz",1.48f,.006f);
 box({10.41,.822,10.914},{4.66,.08,.729},rim,"stahl");
 box({10.41,.529,11.122},{4.65,.635,.062},navy);
 for(float x:{8.474f,12.334f}){
  box({x,.425,10.859},{.737,.791,.841},ink);
  for(int i=0;i<3;i++){
   V d{x,.183f+i*.253f,10.423f};
   box(d,{.724,.244,.041},C(0xb2babc),"stahl");
   box(d+V(0,.054f,-.027f),{.196,.024,.021},ink);
   box(d+V(0,.061f,-.043f),{.177,.016,.018},light,"stahl");
  }
 }
 block(10.41,10.8,4.85,.968,table);
 block(10.28,10.9,2.81,.164,1.572f);
 monitors();journal();drink();chair();
 mesh=previous;
}
}
