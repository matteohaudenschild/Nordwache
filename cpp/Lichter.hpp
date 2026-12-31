#pragma once
#include "Geometrie.hpp"
#include "Handschuh.hpp"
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
// Mittelkonsole als durchgehendes Formteil. Sie ist vom Querträger
// getrennt, weil der Weg von der Stirnwand bis zur Sitzlehne je Modell
// verschieden lang ist.
void tunnel(){
 model("konsole");
 auto lid=[](V o,float w,float h,float r,float dz,C c,const string& label){
  auto begin=markierung();
  contour({},w,h,r,dz,c,label);
  for(auto& [key,s]:*mesh)for(size_t i=begin[key];i<s.verts.size();i++){
   auto p=s.verts[i],n=s.norms[i];
   s.verts[i]=o+V(p.x,p.z,-p.y);
   s.norms[i]={n.x,n.z,-n.y};
  }
 };
 box({0,.348,.039},{.184,.195,.934},0x14181c,pad);
 lid({0,.501,.031},.206,.947,.044,.123,soft,pad);
 for(int s:{-1,1}){
  float x=.103f*s;
  rod({x,.484,-.412},{x,.484,.443},.007,.004,0x596068,trim);
  rod({x,.441,-.381},{x,.461,.421},.015,.009,graphite,pad);
  rod({x,.466,-.41},{x,.571,-.338},.014,.016,soft,pad);
  rod({x,.57,-.338},{x,.506,-.266},.015,.017,soft,pad);
 }
 lid({0,.509,-.09},.192,.657,.041,.016,0x7d858a,trim);
 lid({0,.511,-.09},.185,.647,.04,.007,0x202428,pad);
 // Vorderes Fach, Steckbuchsen und Schaltmanschette mit Lederfalten.
 lid({0,.513,-.336},.162,.109,.029,.005,0x0d1116,pad);
 for(int i=-2;i<=2;i++)
  box({0,.513,-.337+i*.016},{.142,.003,.004},0x222930,pad);
 lid({-.017,.515,-.159},.125,.194,.036,.009,piping,trim);
 lid({-.017,.517,-.159},.116,.185,.032,.006,ebony,pad);
 const V center(-.017,.518,-.159);
 float profile[]={.0,.021,.032,.057,.063,.071,.085,.096};
 float width[]={.055,.052,.044,.036,.037,.026,.025,.02};
 auto point=[&](int i,float a){
  float f=i/7.f;
  float r=width[i]*(1.f+.102f*sin(a*7.f+.7f*sin(f*10.f))*(1.f-f));
  return center+V(r*cos(a),profile[i],r*(1.46f-.46f*f)*sin(a)-f*.016f);
 };
 for(int i=0;i<7;i++)for(int j=0;j<28;j++){
  float a=j*tau/28.f,b=a+tau/28.f;
  quad(point(i,a),point(i+1,a),point(i+1,b),point(i,b),i%2?0x232527:0x282c30,pad);
 }
 tube(center+V(0,.086,-.013),center+V(0,.146,-.023),.021,.016,piping,21,trim);
 V knob=center+V(0,.156,-.024);
 ball(knob,{.035,.037,.043},0x282b30,22,12,pad);
 ball(knob+Y*.006,{.0355,.019,.0425},0x717e86,20,7,trim);
 ball(knob+Y*.014,{.033,.024,.041},0x242b2e,22,10,pad);
 lid(knob+Y*.0383,.044,.047,.021,.003,0x11151b,pad);
 for(int j=0;j<4;j++){
  float z=-.213f+j*.036f;
  lid({.062,.518,z},.023,.031,.004,.005,0x13181f,pad);
  box({.062,.5184,z},{.007,.0008,.002},j==0?0x6ad7c3:0x999d9e,"licht");
 }
 // Fächer mit Gummiboden, federnden Haltenasen und schmalen Ringen.
 for(float z:{.024f,.132f}){
  cyl({0,.514,z},.053,.006,0xa0abb2,40,trim);
  cyl({0,.518,z},.050,.01,0x171c20,40,pad);
  cyl({0,.523,z},.045,.002,0x090d11,40,pad);
  for(int j=0;j<3;j++){
   V p=V(cos(tau*j/3.f),0,sin(tau*j/3.f))*.043;
   cyl(p+V(0,.524,z),.009,.007,0x2a3036,10,pad);
  }
 }
 // Abgerundeter Deckel der Armlehne mit umlaufender Naht.
 lid({0,.553,.349},.188,.286,.042,.062,dark,pad);
 lid({0,.568,.349},.191,.278,.043,.012,0x353c42,pad);
 lid({0,.617,.349},.202,.296,.043,.045,0x24292e,pad);
 lid({0,.622,.349},.196,.29,.042,.01,0x30363c,pad);
 lid({0,.626,.349},.189,.28,.044,.009,0x343b41,pad);
 for(int i=0;i<24;i++)for(float x:{-.08f,.08f})
  box({x,.6264,.244+i*.009},{.0011,.001,.005},0x798483,pad);
 box({0,.592,.201},{.063,.01,.004},0x969da4,trim);
 // Hintere Kante ist bei einer geöffneten Tür ebenfalls sichtbar.
 contour({0,.434,.507},.188,.128,.021,.024,0x232a2e,pad);
}
void dashboard(int type){
 model("cockpit"+suffix(type));
 const auto& design=kabine[type];
 box({0,.237,0},{1.664,.153,3.8},0x101419,pad);
 // Die Platte wird im Cockpit und für den Einblick durch die vorderen
 // Türen wiederverwendet. Der Innenhimmel bleibt im äußeren Modell.
 model("armaturen"+suffix(type));
 struct Pair{float h,z;};
 Pair arc[]={{.549,-.708},{.667,-.545},{.725,-.528},{.76,-.493},{.788,-.505},{.802,-.512},{.846,-.538},{.869,-.567},{.882,-.624},{.903,-.769},{.9,-1.08},{.826,-1.135}};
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
 // Stirnflächen zum Türfalz und geschlossener Fußraum.
 for(int i:{-1,1}){
  float x=i<0?-.851f:-.851f+64.f*.0266f;
  V mid(x,.705,-.738);
  auto edge=[&](V a,V b){
   if(i<0)tri(mid,a,b,soft,pad);
   else tri(mid,b,a,soft,pad);
  };
  for(int j=0;j<11;j++)edge(profile(x,j),profile(x,j+1));
  edge(profile(x,11),{x,.515,-1.035});
  edge({x,.515,-1.035},profile(x,0));
 }
 // Fußspitzen und Knie haben unterhalb der Kante freien Raum.
 for(float x:{-.851f,.0f}){
  float z=x+.851f;
  quad(profile(x,0),{x,.515,-1.035},{z,.515,-1.035},profile(z,0),0x21272a,pad);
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
 }
 model("cockpit"+suffix(type));
 for(int s:{-1,1}){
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
  // Eigenes Schwenkteil am festen Fuß. Das Glas und die Einfassung
  // müssen auch im Cockpit dieselbe Faltbewegung ausführen.
  model((s<0?string("ohr_l"):string("ohr_r"))+suffix(type));
  auto arm=markierung();
  box(mirror-Y*(.069f+.5f*h)-Z*.035,{.086,.034,.039},0x252a32,pad);
  contour(mirror,.238,.137+h,r+.009,.051,dark,pad);
  contour(mirror+Z*.003,.22,.115+h,r,.004,0x96a3aa,trim);
  contour(mirror+Z*.004,.215,.109+h,r,0.,white,s>0?"spiegel_r":"spiegel_l");
  schwenken(arm,mirror,s>0?-.432f:.187f);
  model("cockpit"+suffix(type));
 }
 // Dach, mittlerer Rückspiegel, Sonnenblende und Wischer in Ruheposition.
 // Der Stoffhimmel läuft unter die schwarze Oberkante der Scheibe.
 box({0,1.493,.677},{1.45,.125,1.875},0x949696,pad);
 rod({-.689,1.444,-.225},{.689,1.444,-.225},.037,.048,0x353a3c,pad);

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
void controls(){
 model("nadel");
 // Gedämpfter Tachozeiger mit Gegengewicht, zwei schrägen Flanken,
 // beleuchtetem Rücken und einer abgedrehten Kappe.
 tube({0,0,-.004},{0,0,-.0013},.0056,.0056,0x151b21,24,pad);
 quad({-.0038,-.015,-.001},{.0038,-.015,-.001},{.00145,.056,-.001},{-.00145,.056,-.001},0x9c2018,trim);
 for(int j:{-1,1}){
  V a={j*.0038,-.015,-.001},b={j*.00145,.056,-.001};
  V c={j*.00051,.056,.0002},d={j*.00143,-.015,.00144};
  if(j<0)quad(b,a,d,c,0xff653b,"licht");
  else quad(a,b,c,d,0xdf241b,"licht");
 }
 quad({-.00143,-.015,.00144},{.00143,-.015,.00144},{.00051,.056,.0002},{-.00051,.056,.0002},0xff9565,"licht");
 quad({-.0038,-.015,-.001},{.0038,-.015,-.001},{.00143,-.015,.00144},{-.00143,-.015,.00144},0xd83e31,"licht");
 tube({0,0,.0015},{0,0,.0027},.0095,.009,0x202832,36,pad);
 tube({0,0,.0027},{0,0,.0036},.009,.0081,0x8c949d,36,trim);
 tube({0,0,.0036},{0,0,.0046},.0075,.0067,0x1b2024,36,pad);
 tube({0,0,.0046},{0,0,.00493},.0067,.0056,0x343e45,36,trim);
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
void overhead(){
 model("dachkonsole");
 auto ceiling=[](V o,float w,float h,float r,float dz,C c,const string& label){
  auto begin=markierung();
  contour({},w,h,r,dz,c,label);
  for(auto& [key,s]:*mesh)for(size_t i=begin[key];i<s.verts.size();i++){
   auto p=s.verts[i],n=s.norms[i];
   s.verts[i]=o+V(p.x,-p.z,p.y);
   s.norms[i]={n.x,-n.z,n.y};
  }
 };
 // Geklappte Blenden, Gelenke und Griffmulden. Das Leselicht bleibt
 // während der Fahrt dunkel, der kleine Schalter ist hinterleuchtet.
 for(float s:{-1.f,1.f}){
  float x=.397f*s;
  ceiling({x,1.407,-.094},.443,.181,.027,.026,0x6c7072,pad);
  ceiling({x,1.406,-.094},.431,.174,.022,.005,0x979b9d,pad);
  ceiling({x,1.404,-.09},.243,.117,.013,.004,0x4b4d51,pad);
  ceiling({x,1.403,-.09},.239,.112,.012,.003,0x878a8b,pad);
  ceiling({x,1.402,-.046},.046,.009,.004,.002,0x515459,pad);
  for(float off:{-.167f,.167f}){
   V p(x+off,1.414,-.181);
   tube(p-X*.038,p+X*.038,.007,.007,0x464d51,12,pad);
   box(p-Y*.003,{.028,.03,.021},0x818585,pad);
  }
  V p={s*.638,1.395,.243};
  for(float j:{-.109f,.109f}){
   V q=p+Z*j;
   rod(q+V(s*.051,.023,.0),q,.024,.021,0x66696b,pad);
  }
  tube(p-Z*.111,p+Z*.111,.012,.012,0x9ca0a2,14,pad);
 }
 ceiling({0,1.399,-.109},.298,.189,.031,.035,0x394147,pad);
 ceiling({0,1.395,-.109},.287,.181,.029,.012,0x72787a,pad);
 for(float s:{-1.f,1.f}){
  ceiling({s*.086,1.39,-.128},.093,.083,.012,.008,0x292f34,pad);
  ceiling({s*.086,1.388,-.128},.087,.077,.009,.005,0x969e9c,pad);
  for(int j=-7;j<=7;++j)
   box({s*.086+.005*j,1.387,-.128},{.001,.001,.068},0x767d7d,pad);
  ceiling({s*.047,1.389,-.05},.032,.023,.004,.009,0x1e2528,pad);
  ceiling({s*.047,1.388,-.05},.012,.003,.001,.0,0x74aca5,"licht");
 }
 for(int j=-3;j<=3;++j)ceiling({0,1.394,-.128+.007*j},.048,.0027,.001,.0,0x232627,pad);
}
void detail(){
 model("nabe");
 // Die Welle liegt in der lokalen Ebene des Lenkrads und wird im
 // Außenmodell von der jeweiligen Neigung der Lenksäule ausgerichtet.
 tube({0,0,-.254},{0,0,-.058},.049,.045,0x151a21,24,pad);
 tube({0,0,-.061},{0,0,-.016},.059,.058,0x23282d,28,pad);
 for(int j:{-1,1}){
  V r={j*.175,.003,-.097};
  rod({0,0,-.091},r,.017,.016,soft,pad);
  rod(r-X*(j*.064),r,.025,.023,ebony,pad);
  rod(r-X*(j*.015),r-X*(j*.012),.027,.026,0x979fa1,trim);
 }
 model("frontscheibe");
 panel({0,1.182,-.6355},X*1.632,V(0,.554,.821),white,"tropfen");
 // Seitenverglasung, zur Dachkante geneigt. Die A- und B-Säulen
 // überdecken die schmalen Anschlusskanten am Fensterrahmen.
 for(float s:{-1.f,1.f}){
  quad({s*.842,.847,-1.052},{s*.843,.894,.396},{s*.678,1.448,.38},{s*.645,1.455,-.123},white,"tropfen");
  quad({s*.843,.894,.396},{s*.846,.939,1.33},{s*.681,1.414,1.33},{s*.678,1.448,.38},white,"tropfen");
 }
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

}
}
void vehicles(){
 for(int id=0;id<6;id++){
  Cockpit::dashboard(id);
  Cockpit::wheel(id);
 }
 Cockpit::tunnel();
 Cockpit::controls();
 Konfektion::gloves();
 Konfektion::sleeve();
 Cockpit::overhead();
 Cockpit::detail();
}
