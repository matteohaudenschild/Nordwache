#pragma once
#include "Geometrie.hpp"
// Eigene First-Person-Modelle. Ursprung jeweils in der Handfläche.
namespace EG{
const C schwarz=0x1b2025,graphit=0x363c42,gewebe=0x232e3b,gummi=0x272b31,
  haut=0x32353a,naht=0x535A5c,signal=0x7be6d6,lack=0x35414c;
void finger(V a,V b,V c,float r=.0104f){
 V v=(b-a).unit();
 tube(a,b,r*1.03,r,haut,12,"leder");
 ball(b,{r,r,r},haut,12,8,"leder");
 tube(b,c,r,r*.936,haut,12,"leder");
 ball(c,{r*.956,r*.956,r*.956},haut,12,8,"leder");
 tube(b+(a-b)*.15,b+(a-b)*.22,r*1.01,r*1.086,gummi,12,"leder",false);
}
void arm(V p,V q,float s){
 V d=(q-p).unit(),r=d.cross(Y).unit(),y=r.cross(d).unit();
 tube(p,q,.038,.071,gewebe,22,"stoff");
 tube(p+d*.031,p+d*.074,.053,.054,0x151f2a,20,"stoff");
 tube(p+d*.05,p+d*.062,.054,.0541,0x105462,20,"stoff");
 tube(p+d*.067,p+d*.072,.0541,.0544,0x93a3a1,20,"stoff");
 for(int i=0;i<5;i++){
  V a=p+d*(.096+i*.046);
  float k=.053+i*.002;
  tube(a,a+d*.016,k,k+.003f,gewebe*.96,18,"stoff",false);
  tube(a+d*.016,a+d*.032,k+.003,k*.97,gewebe*1.105,18,"stoff",false);
 }
 rod(p+d*.086+y*.049,q+y*.07,.0032,.0027,0x394251);
}
void hand(bool rechts,bool stab){
 float s=rechts?1:-1;
 V p=stab?V(.023,-.01,.012):V(.028*s,-.056+.009*s,.015-(rechts?0:.051));
 V wrist=p+V(s*.009,-.029,.064);
 arm(wrist,wrist+V(s*.183,-.179,.408),s);
 tube(wrist,p,.039,.037,haut,22,"leder");
 V achter=V(s*.183,-.179,.408).unit();
 tube(wrist+achter*.011,wrist+achter*.032,.045,.045,0x151b20,22,"stoff");
 tube(wrist+achter*.012,wrist+achter*.014,.0454,.0454,0x566367,22,"stoff",false);
 tube(wrist+achter*.028,wrist+achter*.029,.0453,.0453,0x424e56,22,"stoff",false);
 ball(p,{.029,.049,.043},haut,20,11,"leder");
 ball(wrist+Z*.013,{.042,.037,.039},gummi,16,10,"leder");
 for(int i=0;i<4;i++){
  float t=i*.0211f;
  V a=p+Y*(.03f-t)+V(.008*s,0,-.021);
  if(i==0&&rechts&&!stab)finger(a,a+V(-.009,.014,-.044),a+V(-.038,.009,-.055));
  else{
   V mid=a+V(-.013*s,.002,-.027),end=mid+V(-.034*s,-.002,.007);
   finger(a,mid,end,.0113-i*.00047);
   ball(a,{.014,.0118,.014},haut*.86,12,6,"leder");
  }
  V h=p+V(s*.029,.032-t,.002);
  rod(h,h+V(.002*s,-.004,.012),.0027,.007,naht);
 }
 V a=p+V(s*.001,.019,.016);
 finger(a,a+V(-s*.024,.025,-.003),a+V(-s*.047,.019,-.039),.0134);
 V side=p+V(s*.022,-.005,.034);
 V norm=V(.65*s,0,.751).unit();
 V tangent=Y.cross(norm).unit();
 cuboid(side,tangent*.035,Y*.054,norm*.007,gummi,"leder",.105);
 for(int j=0;j<4;j++){
  V center=side+Y*(j*.011-.016);
  cuboid(center+norm*.004,tangent*.025,Y*.0068,norm*.004,0x3e4246,"leder",.039f);
  for(int i=0;i<2;++i){
   float dx=i==0?-.0148:.0148;
   rod(center+tangent*dx+norm*.0043,center+tangent*dx+norm*.0043+Y*.006,.0008,.0008,0x766e66);
  }
 }
}
void slide(){
 model("schlitten");
 V pts[]={{-.021,.001,0},{.021,.001,0},{.021,.025,0},{.014,.032,0},{-.014,.032,0},{-.021,.025,0}};
 V n=Z*.039,a=-Z*.182;
 for(int k=0;k<6;k++){
  V u=pts[k],v=pts[(k+1)%6];
  quad(u+n,u+a,v+a,v+n,graphit,"bruenierung");
  tri(n+Y*.018,u+n,v+n,gummi,"bruenierung");
  tri(a+Y*.018,v+a,u+a,schwarz,"bruenierung");
 }
 for(int d:{-1,1}){
  for(int j=0;j<9;j++){
   V p{.02151*d,.002,.033-j*.004};
   rod(p,p+Y*.020+Z*.006,.0017,.00158,schwarz,"bruenierung");
  }
  for(int j=0;j<5;j++){
   V p{.0215*d,.002,-.124-j*.006};
   rod(p,p+Y*.017+Z*.005,.00267,.0016,schwarz,"bruenierung");
  }
  box({.0118*d,.035,.034},{.0091,.01,.012},black,"bruenierung");
  tube({.0114*d,.0354,.04},{.0114*d,.0354,.041},.00208,.00208,milk,12,"licht");
  box({.02144*d,.018,-.097},{.0011,.002,.025},0x72787a,"bruenierung");
 }
 box({0,.034,-.164},{.0048,.0068,.012},black,"bruenierung");
 box({0,.0363,-.157},{.0024,.0025,.0013},signal,"licht");
 box({.005,.0315,-.049},{.019,.0019,.042},0x56595b,"bruenierung");
 box({0,.0165,.03942},{.027,.022,.0017},0x20272f,"bruenierung");
 for(int i=0;i<6;i++)box({0,.008+i*.003,.04062},{.021,.0007,.0013},0x42474a,"bruenierung");
}
void pistol(){
 model("pistole");
 hand(true,false);
 box({0,-.0073,-.064},{.037,.0184,.21},schwarz,"leder",.122);
 rod({0,-.012,-.007},{0,-.112,.022},.038,.056,gummi,"leder");
 for(int i=0;i<12;i++)
  box({0,-.052-i*.0052,.018+i*.0016},{.043,.003,.029},graphit,"leder");
 for(int d:{-1,1}){
  cyl({d*.019f,-.011,.004},.006,.012,graphit,10,"bruenierung");
  box({d*.019f,-.005f,-.032},{.003,.009,.021},0x626568,"bruenierung");
  box({d*.019f,-.01,-.024},{.0038,.0021,.008},red);
 }
 box({0,-.111,.022},{.044,.009,.064},schwarz,"leder",.109);
 rod({0,-.013,-.092},{0,-.044,-.08},.012,.008,graphit);
 rod({0,-.044,-.08},{0,-.044,-.012},.013,.007,graphit);
 model("stuetzhand");hand(false,false);
 slide();
}
void baton(){
 model("stock");hand(true,true);
 tube({0,-.115,0},{0,.104,0},.016,.016,0x212429,20,"leder");
 tube({0,-.103,0},{0,-.114,0},.022,.025,schwarz,24,"bruenierung");
 for(int i=0;i<25;i++){
  float h=-.1f+i*.0072f;
  tube(Y*h,Y*(h+.0042),.0176,.0177,0x303339,18,"leder");
 }
 tube(Y*.078,Y*.105,.025,.02,graphit,24,"bruenierung");
 tube(Y*.083,Y*.091,.0251,.0248,0x12868b,24,"lack");
 tube(Y*.093,Y*.098,.0236,.0233,0xc0caca,24,"bruenierung");
 tube(Y*.104,Y*.343,.0163,.0146,0x262b30,22,"bruenierung");
 tube(Y*.34,Y*.561,.0139,.0127,0x43484e,22,"bruenierung");
 tube(Y*.555,Y*.575,.0167,.0167,schwarz,24,"leder");
 ball(Y*.574,{.0167,.011,.0167},gummi,16,8,"leder");
}
void effects(){
 model("kapsel");
 tube(-X*.011,X*.011,.0047,.0047,0xcf9850,10,"bruenierung");
 tube(X*.009,X*.012,.0052,.0052,0xecc169,10,"bruenierung");
 model("funke");
 box({0,0,0},{.006,.006,.064},0xffcf6e,"licht");
 model("staub");ball({},{.013,.018,.012},0x9b9383,5,3);
 model("blitz");
 for(int i=0;i<8;i++){
  V u=X.yaw(0);float a=tau*i/8.f;
  u=V(cos(a),sin(a),0);
  V a1=u*.012-Z*.017,b=u*(.061+(i%3)*.008)-Z*.034,c=-Z*.131;
  tri(a1,b,c,0xffbb5c,"licht");tri(c,b,a1,0xffd697,"licht");
 }
 ball({0,0,-.036f},{.042,.042,.083},0xfff8ca,10,6,"licht");
}
void build(){pistol();baton();effects();}
}
