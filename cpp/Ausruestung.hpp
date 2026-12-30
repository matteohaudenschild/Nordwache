#pragma once
#include "Geometrie.hpp"
#include "Handfunk.hpp"
void details(){
 model("koffer");
 box({0,.317,0},{.55,.56,.331},0xa85c2c);
 for(float x:{-.25f,.25f}){
  rod({x,.035,0},{x,.612,0},.36,.043,0x634331);
  tube({x-.031,.055,0},{x+.031,.055,0},.058,.058,coal,10);
 }
 for(float x:{-.115f,.115f})box({x,.605,0},{.021,.063,.029},iron);
 box({0,.638,0},{.252,.031,.048},0x402e24);
 box({0,.34,.17},{.389,.106,.019},0x83533d);
 box({0,.336,.183},{.14,.042,.016},gold);
 spot(0,0,1.14,.96,.89,.035);
 model("warnung");
 for(int s:{-1,1}){
  V f=Z*s;
  V a=f*.227+Y*.018,b=f*.03+Y*.717;
  cuboid((a+b)*.5,X*(.406*s),b-a,f*.046,0xe89327);
  V base=(a+b)*.5+f*.026;
  panel(base,X*(.31*s),(b-a)*.64,0xf5bd45);
  rod(base-X*.115+f*.013-Y*.081,base+Y*.153-f*.057,.019,.018,coal);
  rod(base+X*.115+f*.013-Y*.081,base+Y*.153-f*.057,.019,.018,coal);
 }
 box({0,.737,0},{.329,.039,.111},black);spot(0,0,1.04,1.06);
 model("schaden");
 for(int i=0;i<15;i++){
  float a=randomf(0,tau),r=randomf(.14,.46);V c={r*sin(a),.04,r*cos(a)};
  V h=X.yaw(a)*randomf(.038,.198),w=Z.yaw(a)*randomf(.042,.138);
  tri(c,c+w,c+h,0xb6d5ef,"stahl");
 }
 model("sensor");
 ball({0,0,0},{.064,.061,.063},0xffad48,10,7,"licht");
 model("geoeffnet");
 ball({0,0,0},{.06,.06,.06},0x58ecc3,10,7,"licht");
 model("geschlossen");
 ball({0,0,0},{.06,.06,.06},0xff5148,10,7,"licht");
 model("dienst");
 // Transporter für die Warenanlieferung
 box({0,.521,.02},{1.916,.691,4.27},milk,"lack");
 for(int s:{-1,1}){
  box({s*.953,1.315,.666},{.067,1.481,3.151},milk,"lack");
  panel({s*.99,1.419,.709},-Z*(s*1.985),Y*.517,white,"kurier");
  box({s*.974,.722,.17},{.029,.131,3.897},0x1e2d38);
  box({s*.976,.97,-.996},{.023,.047,.163},coal);
  V a={s*.948,.91,-2.047},b={s*.948,.91,-.764},c={s*.864,1.9,-.764},d={s*.861,1.9,-1.481};
  if(s<0)quad(a,b,c,d,0x47657e,"autoglas");else quad(b,a,d,c,0x47657e,"autoglas");
  rod(a,d,.08,.08,milk);rod(b,c,.079,.075,metal);
  rod({s*.937,1.076,-1.742},{s*1.121,1.212,-1.69},.061,.066,iron);
  box({s*1.137,1.226,-1.692},{.175,.232,.13},0x333e47);
  for(float z:{-1.42f,1.398f}){
   tube({s*.736,.35,z},{s*1.008,.35,z},.348,.348,0x172433,24);
   tube({s*.995,.35,z},{s*1.017,.35,z},.227,.224,metal,19,"stahl");
   tube({s*1.012,.35,z},{s*1.028,.35,z},.106,.098,steel,15,"stahl");
  }
  box({s*.723,.673,-2.132},{.426,.202,.095},0xfff3be,"licht");
  box({s*.825,.986,2.218},{.113,.579,.074},0xd13b35,"licht");
 }
 quad({.948,.919,-2.047},{-.948,.919,-2.047},{-.861,1.94,-1.481},{.861,1.94,-1.481},0x476077,"autoglas");
 box({0,.864,-1.525},{1.91,.191,1.19},milk,"lack");
 box({0,1.99,.313},{1.952,.14,3.78},milk,"lack");
 box({0,1.382,2.17},{1.907,1.368,.083},milk);
 panel({0,1.55,2.219},X*1.45,Y*.36,white,"kurier");
 box({0,.416,2.18},{1.939,.272,.144},coal);
 box({0,.447,-2.157},{1.931,.338,.11},iron);
 box({0,.736,-2.142},{.989,.193,.098},coal);
 panel({0,.444,-2.221},-X*.536,Y*.132,white,"kenn_kt");
 panel({0,.427,2.261},X*.536,Y*.132,white,"kenn_kt");
 spot(0,0,3.46,7.58,.87);
}
