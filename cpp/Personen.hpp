#pragma once
#include "Geometrie.hpp"
// Drehbare Gelenke der Figuren und das Funkgerät in der Ich-Ansicht.
struct Ring{float y,w,d,z=0;};
void tailor(V p,vector<Ring> sizes,C color,int count=14){
 auto part=[&](int k,int n){
  auto r=sizes[k];float a=tau*n/count;
  return p+V(sin(a)*r.w,r.y,cos(a)*r.d+r.z);
 };
 for(int k=1;k<sizes.size();k++)for(int j=0;j<count;j++){
  V a=part(k-1,j),b=part(k-1,j+1),c=part(k,j+1),d=part(k,j);
  quad(a,b,c,d,color,"base",1,1,0,0,.92);
  if(k==1)tri(p+V(0,sizes[0].y,sizes[0].z),a,b,color*.69);
  if(k==sizes.size()-1)tri(p+V(0,sizes[k].y,sizes[k].z),c,d,color);
 }
}
void face(int index,C skin,C hair){
 const bool lady=index==1||index==3||index==5;
 V top={0,1.664,0};
 tube(top-Y*.213,top-Y*.042,.064,.056,skin*.88,12);
 tailor(top,{{-.134,.041,.061,.042},{-.121,.069,.083,.025},{-.072,.091,.103,.015},{-.02,.11,.109,.009},{.041,.106,.114,.004},{.091,.095,.102,-.007},{.123,.059,.054,-.007}},skin,16);
 for(int i:{-1,1}){
  V eye=top+V(.043*i,.000,.113);
  ball(eye,{.017,.006,.003},0xc5ac91,10,5);
  ball(eye+Z*.003,{.008,.008,.003},0x302729,10,6);
  ball(eye+V(.002,.003,.006),{.0015,.0015,.001},0xe4ded2,5,3);
  rod(eye+V(-i*.012,.004,.003),eye+V(i*.016,.006,.001),.0035,.0035,0x44332c);
  V in=eye+V(-i*.023,.025,.002),high=eye+V(i*.008,.028,-.003),out=eye+V(i*.025,.022,-.011);
  rod(in,high,.006,.007,hair);rod(high,out,.005,.006,hair);
  ball(top+V(i*.104,-.027,-.004),{.019,.037,.021},skin,9,5);
  ball(top+V(i*.109,-.022,.008),{.008,.022,.012},skin*.85,7,5);
  if(lady)ball(top+V(i*.111,-.061,.014),{.009,.013,.008},gold,7,5,"stahl");
  if(index==2||index==3){
   V center=eye+Z*.014;
   for(int j=0;j<10;j++){
    float f=tau*j/10,n=tau*(j+1)/10;
    rod(center+V(.037*cos(f),.025*sin(f),0),center+V(.037*cos(n),.025*sin(n),0),.004,.003,0x423e37);
   }
   rod(center+X*(i*.034),center+V(i*.063,.005,-.14),.004,.004,0x403531);
   rod(center-X*(i*.034),top+V(0,.01,.129),.004,.004,0x403531);
  }
  if(index==0||index==2){
   ball(top+V(i*.095,.048,-.032),{.023,.072,.077},hair,11,7);
   rod(top+V(i*.096,-.015,.026),top+V(i*.071,-.098,.068),.012,.013,hair);
  }
 }
 V tip=top+V(0,-.045,.142);
 tri(tip,top+V(-.014,-.052,.114),top+V(0,.014,.114),skin*.89);
 tri(tip,top+V(0,.014,.114),top+V(.015,-.052,.114),skin*.97);
 ball(tip-Z*.012,{.016,.011,.014},skin*.963,9,5);
 if(index==0||index==2){
  ball(top+V(0,-.106,.054),{.079,.042,.063},hair,14,7);
  ball(top+V(0,-.065,.11),{.037,.006,.011},hair,11,5);
 }
 for(int s:{-1,1}){
  V mouth=top+V(0,-.079,.115);
  rod(mouth,mouth+V(s*.027,.004,-.007),.0045,.005,lady?0x934135:0x663827);
 }
 ball(top+V(0,.084,-.014),{.122,.086,.128},hair,15,8);
 ball(top+V(0,.039,-.066),{.111,.11,.068},hair,15,7);
 ball(top+V(.024,.102,.069),{.095,.048,.066},hair*1.14,13,7);
 if(lady){
  for(int s:{-1,1})ball(top+V(s*.095,.009,-.039),{.031,.109,.083},hair,10,7);
  ball(top+V(0,-.039,-.092),{.115,.17,.073},hair,11,8);
  if(index==1)ball(top+V(0,.093,-.126),{.083,.076,.085},hair*1.1,10,7);
 }
}
void person(int id,C jacket,C trousers,C skin,C hair){
 bool staff=id==0;
 string nr=std::to_string(id);
 model("figur"+nr);
 face(id,skin,hair);
 tailor({},{{.79,.154,.117},{.851,.194,.134},{.972,.177,.12},{1.017,.17,.114}},trousers);
 tailor({},{{.947,.197,.139},{1.021,.19,.128},{1.21,.183,.137},{1.352,.215,.142},{1.423,.219,.119},{1.466,.164,.099},{1.505,.082,.08}},jacket,16);
 rod({0,.961,.14},{0,1.274,.137},.012,.012,jacket*.68);
 cyl({0,.971,0},.142,.055,0x252731,15);
 box({0,.971,.143},{.059,.045,.009},metal,"stahl");
 tri({-.097,1.448,.143},{0,1.276,.161},{.097,1.448,.143},milk);
 for(int s:{-1,1}){
  rod({s*.113,1.453,.133},{0,1.258,.166},.037,.033,staff?petrol:jacket*1.14);
  rod({s*.066,1.505,.053},{s*.089,1.421,.117},.027,.023,staff?white:jacket*.87);
  rod({s*.116,1.148,.111},{s*.158,1.053,.091},.016,.016,jacket*.644);
  if(staff){
   rod({s*.018,1.281,.16},{s*.191,1.294,.096},.009,.01,metal);
   rod({s*.086,1.478,.052},{s*.218,1.426,.036},.058,.031,0x101c27);
   box({s*.175,.964,-.058},{.079,.132,.116},black);
  }
 }
 if(staff){
  rod({0,1.471,.15},{0,1.279,.175},.037,.027,0x26374a);
  panel({-.109,1.374,.14},X*.106,Y*.045,white,"logo");
  box({.119,1.355,.126},{.071,.11,.04},black);
  tube({.105,1.403,.118},{.105,1.512,.117},.007,.006,coal,7);
  box({.117,1.369,.149},{.042,.022,.01},0x4ab6bc,"licht");
  panel({0,1.304,-.153},-X*.278,Y*.119,white,"logo");
 }else if(id<4){
  for(int s:{-1,1})rod({s*.074,1.494,.153},{0,1.206,.182},.014,.014,petrol);
  box({0,1.179,.158},{.122,.089,.009},iron);
  panel({0,1.179,.164},X*.112,Y*.081,white,"pass");
 }
 // Arme und Beine sind eigene, lokal um den Gelenkpunkt drehbare Modelle.
 model("arm"+nr);
 ball({0,-.029,0},{.083,.088,.09},jacket,11,6);
 tube({0,-.017,0},{0,-.304,-.036},.08,.063,jacket,11);
 ball({0,-.311,-.03},{.067,.073,.065},jacket,10,5);
 tube({0,-.292,-.038},{0,-.558,.038},.067,.051,jacket,11);
 tube({0,-.526,.031},{0,-.567,.044},.056,.05,jacket*.71,11);
 if(staff)tube({0,-.453,.011},{0,-.47,.014},.061,.06,0x95afb2,11);
 ball({0,-.611,.05},{.044,.083,.056},skin,10,6);
 ball({-.014,-.604,.087},{.021,.051,.035},skin,9,5);
 model("bein"+nr);
 tube({0,.016,0},{0,-.391,.018},.099,.078,trousers,10);
 ball({0,-.392,.021},{.081,.089,.081},trousers);
 tube({0,-.401,.021},{0,-.757,-.021},.079,.064,trousers,11);
 tube({0,-.716,-.019},{0,-.779,-.02},.064,.071,trousers,10);
 if(staff){
  box({0,-.171,.085},{.142,.141,.029},trousers*.8);
  box({0,-.122,.105},{.14,.01,.01},red);
 }
 ball({0,-.81,.031},{.081,.071,.139},0x242931,13,6);
 ball({0,-.847,.039},{.081,.031,.148},0x131920,12,5);
}
void people(){
 person(0,0x172b43,0x233145,0xd1a07e,0x48332c);
 person(1,0x9b5637,0x323d48,0xce906d,0x352623);
 person(2,0x46647a,0x36434d,0xe6b592,0x6a4830);
 person(3,0x426e64,0x32383e,0xac7559,0x291e1b);
 person(4,0x76504c,0x46607a,0xd19465,0x251d1b);
 person(5,0xc8923a,0x3c4755,0xd69e71,0x5c3a21);
 model("schatten");
 spot(0,0,1.08,.93,.92,.034);
}
