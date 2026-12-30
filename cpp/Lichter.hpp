#pragma once
#include "Geometrie.hpp"
namespace Cockpit {
// Blick vom linken Sitz. Die Oberflächen folgen der Form des Instrumententrägers.
const C graphite=0x323940, dark=0x13181d, soft=0x292f34, matt=0x49535a,
        hide=0x25292e, piping=0xb3b6b9, ebony=0x0b1014;
const string pad="velours", trim="zierleiste";
constexpr V pivot={-.377,.835,-.252};
void contour(V at,float w,float h,float r,float dz,C color,const string &mat,float taper=0.f) {
 vector<V> rim;
 for(int corner=0;corner<4;corner++){
  float u=corner==0||corner==3?1.f:-1.f,v=corner<2?1.f:-1.f;
  for(int j=0;j<=5;j++){
   float a=pi*.5f*(corner+j*.2f);
   float y=v*(h*.5f-r)+r*sin(a);
   rim.push_back(V(u*(w*.5f-r)+r*cos(a),y,-taper*y));
  }
 }
 auto &s=(*mesh)[mat];
 for(int j=0;j<int(rim.size());++j){
  V a=rim[j],b=rim[(j+1)%rim.size()];
  V norm=V(0,taper,1).unit();
  int id=int(s.verts.size());
  for(V p:{V(),a,b}) s.add(at+p,norm,color,{.5f+p.x/w,.5f-p.y/h});
  s.indices.insert(s.indices.end(),{id,id+2,id+1});
  if(dz>.0f){
   V lip=Z*min(.0025f,dz*.46f);
   quad(at+a-lip-Z*dz,at+b-lip-Z*dz,at+b-lip,at+a-lip,color*.68f,mat);
   quad(at+a-lip,at+b-lip,at+b,at+a,color*.91f,mat);
  }
 }
}
void ring(V hub,float rx,float ry,float thick,C color,const string &m,int num=48,float flatten=0.f) {
 auto point=[&](float a,float b){
  float grip=thick*(1.f+.18f*std::pow(std::abs(sin(a)),11.f));
  float y=(ry+grip*cos(b))*cos(a);
  float lower=std::max(0.f,-y-ry*.63f);
  return hub+V((rx+grip*cos(b))*sin(a),y+flatten*lower,grip*sin(b));
 };
 auto &s=(*mesh)[m];
 for(int j=0;j<num;j++){
  float a=tau*j/num,aa=tau*(j+1)/num;
  for(int i=0;i<12;i++){
   float b=tau*i/12.f,bb=tau*(i+1)/12.f;
   int id=int(s.verts.size());
   for(auto [u,v]:{UV{a,b},UV{a,bb},UV{aa,bb},UV{aa,b}}){
    V n={cos(v)*sin(u),cos(v)*cos(u),sin(v)};
    s.add(point(u,v),n,color*(.89f+.11f*std::sin(v)),{u*rx*6.f,v*thick*5.f});
   }
   s.indices.insert(s.indices.end(),{id,id+2,id+1,id,id+3,id+2});
  }
 }
}
void vents(V o,float size){
 contour(o,size,.069,.018,.021,graphite,trim);
 contour(o+Z*.002,size-.006,.061,.014,.006,ebony,pad);
 for(int j=-2;j<=2;j++){
  V p=o+Y*(.0098f*j)+Z*.004f;
  box(p,{size-.023f,.0028f,.011},soft,pad);
  rod(p+V(-.5f*size+.012f,0,.0056),p+V(.5f*size-.012f,0,.0056),.0014,.0016,0x848887,trim);
 }
 box(o+Z*.012,{.017,.034,.014},hide,pad);
 box(o+Z*.0192,{.023,.022,.001},0xa7abad,trim);
}
void knob(V p,float r){
 tube(p-Z*.008,p+Z*.008,r+.003,r+.002,dark,28,pad);
 tube(p+Z*.007,p+Z*.022,r,r,piping,28,trim);
 tube(p+Z*.022,p+Z*.024,r*.873,r*.855,graphite,28,pad);
 ring(p+Z*.024,r*.797,r*.797,.001,0x7d919e,trim,27);
 rod(p+V(0,r*.46,.0245),p+V(0,r*.74,.0245),.002,.002,0xb9e8e8,"licht");
}
#include "Innenraum.hpp"
void dashboard(int type){
 model("cockpit"+suffix(type));
 const auto& design=kabine[type];
 box({0,.237,0},{1.664,.153,3.8},0x101419,pad);
 struct Pair{float h,z;};
 Pair arc[]={{.461,-.557},{.667,-.545},{.725,-.528},{.76,-.493},{.788,-.505},{.802,-.512},{.846,-.538},{.869,-.567},{.882,-.624},{.903,-.769},{.9,-1.08},{.826,-1.135}};
 auto profile=[&](float x,int j){
  float hump=std::exp(-std::pow(std::abs((x+.38f)/.249f),4.f));
  float fac=std::clamp((j-5)*.177f,0.f,1.f);
  return V(x,arc[j].h+.097f*hump*fac-.043f*x*x,arc[j].z+x*x*.105f+.052f*hump);
 };
 for(int i=0;i<64;i++){
  float x=-.851f+i*.0266f,z=x+.0266f;
  for(int j=0;j<11;j++){
   bool belt=j==3||j==4;
   auto c=j==3?design.leiste:j==4?0x515e64:j>6?0x454c51:j<2?0x21272c:design.schale;
   quad(profile(x,j),profile(z,j),profile(z,j+1),profile(x,j+1),c,belt?trim:pad,1,1,0,0,.87f);
  }
  V a=profile(x,7)+Z*.002f,b=profile(z,7)+Z*.002f;
  rod(a,b,.0018,.0018,0x1e2529,pad);
  for(int k=0;k<4;k++){
   V p=a+(b-a)*(.25f*k)+Y*.004;
   rod(p,p+(b-a)*.152,.0011,.0013,design.naht,pad);
  }
 }
 instrumente(type);
 mittelteil(type);
 beifahrer(type);
 contour({.025,.698,-.395},.039,.044,.006,.019,soft,pad);
 for(float dis:{.008f,.012f}){
  V a={.025,.698+dis,-.394},b={.025-dis,.698-dis*.723,-.394},c={.025+dis,.698-dis*.723,-.394};
  for(auto p:{std::pair{a,b},std::pair{b,c},std::pair{c,a}})rod(p.first,p.second,.0014,.0014,0xda3331,"licht");
 }
 contour({.025,.615,-.393},.283,.072,.022,.066,ebony,pad,.15);
 for(int j=0;j<3;j++)knob({-.071+j*.096,.616,-.38},.025);
 for(int s:{-1,1}){
  for(int j=0;j<3;j++) box({s*.048+.025,.599+j*.017,-.385},{.026,.008,.005},matt,pad);
  // A-Säulen, Scheibenrahmen, Türverkleidung und Lautsprechergitter
  V foot={s*.825,.816,-1.113},top={s*.644,1.455,-.123};
  rod(foot,top,.131,.109,0x383e43,pad);
  V a=foot-X*(s*.022)+Z*.038,b=top-X*(s*.014)+Z*.018;
  rod(a,b,.074,.118,0x9a9c9b,pad);
  rod(a-X*(s*.032)+Z*.011,b-X*(s*.031)+Z*.005,.008,.119,soft,pad);
  rod({s*.84,.907,.384},{s*.678,1.479,.38},.142,.092,0x343b3e,pad);
  rod({s*.654,1.448,-.16},{s*.676,1.419,1.47},.112,.084,0x878884,pad);
  box({s*.856,.607,.15},{.121,.512,2.733},soft,pad);
  rod({s*.807,.855,-1.087},{s*.81,.944,1.32},.113,.047,graphite,pad);
  rod({s*.789,.879,-1.087},{s*.794,.968,1.32},.017,.009,dark,pad);
  rod({s*.789,.803,-.613},{s*.765,.838,.52},.019,.028,0x13181e,pad);
  rod({s*.778,.812,-.608},{s*.751,.847,.52},.011,.005,0xbfc4c1,trim);
  rod({s*.78,.737,-.418},{s*.768,.771,-.198},.043,.044,ebony,pad);
  rod({s*.75,.742,-.39},{s*.733,.77,-.251},.017,.017,piping,trim);
  rod({s*.765,.612,-.383},{s*.733,.654,.51},.11,.066,soft,pad);
  for(int j=0;j<4;j++)box({s*(.712+j%2*.027),.657,-.191+j/2*.038},{.021,.009,.029},dark,pad);
  // Außenspiegel mit abgerundetem Glas
  float mirror_x=type==5?1.073f:.994f;
  V mirror={s*mirror_x,type==5?1.013:.988,type==5?-.548:-.594};
  float h=type==5?.118f:type==4?.033f:0.f;
  V mount={s*.812,.861,mirror.z-.138};
  V base=mirror-Y*(.077f+.5f*h)-Z*.043;
  rod(mount,base,.058,.035,dark,pad);
  rod(mount-Y*.013,base-Y*.012,.054,.009,graphite,pad);
  box(mount,{.049,.072,.113},0x15191d,pad);
  float r=type==5?.024f:.04f;
  auto arm=markierung();
  box(mirror-Y*(.069f+.5f*h)-Z*.035,{.086,.034,.039},0x252a32,pad);
  contour(mirror,.238,.137+h,r+.009,.051,dark,pad);
  contour(mirror+Z*.003,.22,.115+h,r,.004,0x96a3aa,trim);
  contour(mirror+Z*.004,.215,.109+h,r,0.,white,s>0?"spiegel_r":"spiegel_l");
  schwenken(arm,mirror,s>0?-.432f:.187f);
 }
 // Dach, mittlerer Rückspiegel, Sonnenblende und Wischer in Ruheposition.
 box({0,1.493,.71},{1.45,.125,1.793},0x868887,pad);
 // Rückspiegel und Fuß liegen zwischen Auge und nasser Frontscheibe.
 // Sensor am oberen Scheibenrand und schwenkbarer Spiegelfuß.
 rod({-.181,1.446,-.209},{-.181,1.321,-.386},.081,.031,ebony,pad);
 rod({-.181,1.372,-.313},{-.181,1.321,-.383},.065,.044,soft,pad);
 tube({-.181,1.343,-.351},{-.186,1.289,-.345},.014,.011,dark,14,pad);
 tube({-.186,1.297,-.345},{-.186,1.251,-.328},.011,.013,dark,14,pad);
 ball({-.186,1.265,-.337},{.016,.016,.014},hide,14,9,pad);
 contour({-.186,1.241,-.315},.1773,.0563,.012,.0247,dark,pad);
 contour({-.186,1.241,-.312},.1664,.0471,.008,.0034,white,"spiegel");
 contour({-.186,1.2105,-.32},.03,.0098,.004,.0103,0x1a2128,pad);
 box({-.184,1.2105,-.314},{.003,.0015,.002},0x69daaa,"licht");
 quad({.811,.879,-1.075},{-.811,.879,-1.075},{-.632,.732,-2.015},{.632,.732,-2.015},milk,pad);
 box({.042,.502,.087},{.278,.121,1.056},dark,pad);
 box({.042,.56,-.107},{.152,.021,.254},piping,trim);
 box({.042,.573,-.107},{.121,.014,.224},ebony,pad);
 tube({.042,.566,-.152},{.042,.691,-.176},.026,.016,piping,18,trim);
 ball({.042,.694,-.176},{.039,.044,.04},hide,18,10,pad);
 for(int j:{-1,1}){
  V r=pivot+V(j*.19,-.021,-.11);
  rod(r-X*(j*.16),r,.019,.016,soft,pad);
  rod(r-X*(j*.076),r,.027,.026,ebony,pad);
  rod(r-X*(j*.017),r-X*(j*.014),.028,.027,0x979fa1,trim);
 }
 tube(pivot-Z*.147-Y*.134,pivot-Z*.03-Y*.034,.044,.042,dark,26,pad);
}
// Ein separates Ärmelnetz wird zwischen Handgelenk und Ellenbogen ausgerichtet.
// Die neutrale Länge ist ein Meter, die Radien sind in echten Metern angegeben.
void sleeve(){
 model("aermel");
 struct Part{float t,w,h;int color;};
 Part sections[]={
  {-.018,.033,.026,0x252a2d},{.067,.038,.033,0x303337},{.102,.037,.036,0x26292a},
  {.106,.042,.04,0x172433},{.136,.045,.042,0x263645},{.141,.046,.043,0x12505d},
  {.177,.047,.045,0x1e6170},{.184,.047,.044,0x192937},{.21,.049,.048,0x223342},
  {.24,.053,.051,0x233440},{.263,.054,.052,0x202c38},{.304,.061,.055,0x293848},
  {.331,.059,.055,0x182634},{.38,.064,.057,0x243546},{.382,.064,.057,0x939fa1},
  {.403,.064,.058,0xb7bdbe},{.406,.064,.059,0x1b2b3a},{.46,.06,.058,0x202c38},
  {.498,.065,.063,0x243440},{.535,.061,.061,0x1b2731},{.639,.072,.062,0x263444},
  {.741,.072,.068,0x243441},{.8,.075,.069,0x20323f},{.9,.077,.071,0x263b45},
  {1.,.078,.074,0x20303e}};
 auto point=[&](int i,float a){
  auto p=sections[i];
  float roll=1.f+min(p.t,.38f)*(.037f*cos(a*7.f+p.t*20.f)+.07f*sin(a*3.f+p.t*7.f));
  return V(p.w*cos(a)*roll,p.h*sin(a)*roll,p.t);
 };
 for(int i=0;i+1<int(std::size(sections));i++){
  for(int k=0;k<24;k++){
   float a=tau*k/24.f,b=tau*(k+1)/24.f;
   quad(point(i,a),point(i,b),point(i+1,b),point(i+1,a),sections[i].color,"uniformstoff",1.f/24.f,sections[i+1].t-sections[i].t,float(k)/24.f,-sections[i+1].t,.975);
  }
 }
}
void controls(){
 model("nadel");
 quad({-.0026,-.012,0},{.0026,-.012,0},{.00081,.056,0},{-.00081,.056,0},0xff583c,"licht");
 tube({0,0,-.001},{0,0,.002},.009,.008,0x596068,23,trim);
 tube({0,0,.002},{0,0,.003},.006,.006,0x13181f,23,pad);
}
void wheel(int type){
 const auto &q=kabine[type];
 model("lenkrad"+suffix(type));
 ring({},.187,.187,type==4?.021:.017,0x22262a,pad,88,q.knick);
 for(int j=0;j<96;j++){
  float a=j*tau/96.f;
  auto point=[&](float u){return V(.172f*sin(u),.172f*cos(u)+q.knick*max(0.f,-.172f*cos(u)-.114f),.014f);};
  rod(point(a),point(a+.033),.00093,.00109,q.naht,pad);
 }
 for(int s:{-1,1}){
  contour({.109*s,0.,0.},.121,.064,.021,.027,graphite,pad);
  if(type==5){
   rod({s*.056,-.036,0},{s*.146,-.103,0},.04,.024,soft,pad);
  }else if(type==3){
   rod({s*.059,-.014,0},{s*.162,-.067,0},.036,.022,soft,pad);
   rod({s*.058,-.04,.009},{s*.139,-.086,.008},.008,.008,q.leiste,trim);
  }else{
   rod({s*.037,-.036,0},{s*.052,-.151,0},.028,.027,graphite,pad);
   rod({s*.039,-.055,.019},{s*.052,-.151,.011},.011,.008,q.leiste,trim);
  }
  rod({s*.061,-.027,.023},{s*.156,-.023,.014},.011,.007,q.leiste,trim);
  contour({s*.109,.003,.012},.069,.046,.017,.007,ebony,pad);
  for(int j=-1;j<=1;j++){
   contour({s*.107,.003+j*.013,.014},.034,.011,.004,.004,0x2d3539,pad);
   box({s*.107,.003+j*.013,.015},{.009,.0013,.0009},0xcdcfcd,"licht");
   if(j==1)box({s*.107,.003+j*.013,.0153},{.0013,.008,.001},0xcdcfcd,"licht");
  }
  for(int d:{-1,1})tube({s*.129,d*.01,.011},{s*.129,d*.01,.016},.005,.004,0x54636a,14,trim);
 }
 float radius=type==5?.021f:type==4?.028f:type==3?.064f:.052f;
 contour({0,-.016,.016},.168,.138,radius,.042,0x1e252a,pad);
 contour({0,-.015,.022},.157,.129,radius-.003,.013,q.schale,pad);
 if(type==1||type==4){
  box({0,.186,.0184},{.018,.032,.002},q.naht,pad);
 }
 ring({0,-.005,.025},.03,.03,.002,0xb7b9b8,trim,42);
 contour({0,-.005,.026},.055,.055,.02749,0.,white,"lenker");
}
void gloves(){
 for(int s:{-1,1}){
  model(s<0?"hand_l":"hand_r");
  C glove=0x202527,accent=0x393e40;
  ball({s*.019,-.009,.016},{.039,.056,.032},glove,16,10,pad);
  for(int j=0;j<4;j++){
   V p=Y*(j*.019-.026);
   tube(p+V(s*.028,0,.005),p+V(s*.014,0,-.031),.011,.010,glove,10,pad);
   tube(p+V(s*.014,0,-.031),p+V(-s*.012,0,-.027),.011,.009,glove,10,pad);
   ball(p+V(s*.028,0,.011),{.012,.013,.024},glove,12,6,pad);
   rod(p+V(s*.021,-.006,.036),p+V(s*.031,-.003,.033),.002,.002,accent,pad);
  }
  tube({s*.01,-.023,.024},{-s*.027,.013,.036},.021,.014,glove,14,pad);
  ball({-s*.029,.015,.035},{.015,.019,.016},accent,10,5,pad);
  // Vorgekrümmter Handschuh und Nähte am Handrücken.
  ball({s*.025,-.031,.037},{.032,.036,.027},0x22292c,15,8,pad);
  for(int j=0;j<3;j++){
   V p(s*.023,-.018+j*.012,.047);
   rod(p,p+V(s*.019,.004,-.003),.0014,.0014,0x434a4b,pad);
  }
  for(int i=0;i<9;i++){
   float t=i*.092f;
   V p(s*(.012f+.024f*t),-.039f+.054f*t,.052f-.01f*t*t);
   rod(p,p+V(s*.0014,.0029,0),.00082,.00082,0x595c5c,pad);
  }
 }
}
void detail(){
 model("frontscheibe");
 panel({0,1.183,-.631},X*1.632,V(0,.554,.821),white,"tropfen");
 model("wischer");
 rod({.008,.008,-.006},{.283,.017,-.018},.018,.022,0x15191e,"velours");
 rod({.281,.017,-.018},{.379,.021,-.021},.014,.021,0x1c2226,"velours");
 rod({.082,.041,-.005},{.675,.041,-.005},.016,.016,0x252928,"velours");
 for(int n=0;n<3;n++){
  V p={.375,.021,-.022},q={.379+(n-1)*.198,.041,-.011};
  rod(p,q,.009,.006,0x13181e,"velours");
 }
 rod({.079,.044,0.},{.681,.044,0.},.006,.008,0x070b0e,"velours");
 model("bremslicht"); // drittes Bremslicht
 contour({0,1.304,1.764},.314,.018,.008,.008,0xff4633,"licht");
 model("standschatten");
 spot(0,0,3.8,7.23,.92,.032);
 spot(0,0,2.978,5.84,.92,.033);
 for(float z:{-1.28f,1.31f})for(float x:{-.77f,.77f})spot(x,z,.773,.964,.948,.034);
 model("lichtkegel_auto");
 for(int s:{-1,1}){
  panel({s*.612,.034,-4.433},X*2.12,-Z*6.867,C(.945,.919,.81,.389),"lichtkegel");
 }
}
}
void vehicles(){
 for(int id=0;id<6;id++){
  Cockpit::dashboard(id);
  Cockpit::wheel(id);
 }
 Cockpit::controls();
 Cockpit::gloves();
 Cockpit::sleeve();
 Cockpit::detail();
}
