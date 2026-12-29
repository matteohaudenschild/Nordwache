#pragma once
#include "Ufer.hpp"
namespace Berlin{
void circleBase(V a,float radius,float height,C col,string mat,int n=28){
 for(int i=0;i<n;i++){
  V p=Z.yaw(tau*i/n)*radius,q=Z.yaw(tau*(i+1)/n)*radius;
  quad(a+p,a+q,a+q+Y*height,a+p+Y*height,col,mat,(p-q).length()/2.51,height/2.5);
  tri(a+Y*height,a+p+Y*height,a+q+Y*height,col*.96);
 }
}
void fountain(V o){
 circleBase(o,5.,.465,stone,"platte",32);
 // Blaue Wasserfläche und helle Umrandung
 cyl(o+Y*.47,4.683,.038,0x437b83,40,"fenster");
 for(int j=-4;j<=4;j++)block(o.x,o.z+j,sqrt(24.125-j*j)*2.02,1.08,.487);
 cyl(o+Y*.763,1.322,1.495,0x485b5b,28,"stahl");
 for(int j=0;j<20;j++){
  float f=tau*j/20;V u=Z.yaw(f),p=o+u*.44+Y*1.382;
  for(int n=1;n<=9;n++){
   float t=n/9.f;
   V pt=o+Y*(1.381-t*.86+3.474*(t-t*t))+u*(.44+3.296*t);
   tube(p,pt,.035,.038,0x8bc5c6,4,"scheibe",false);
   p=pt;
  }
 }
 cyl(o+Y*1.318,.641,2.482,0x485d60,24,"stahl");
 for(int j=0;j<3;j++){
  V x=X.yaw(j*2.095),last=o;
  for(int n=0;n<=22;n++){
   float u=tau*n/22;
   V p=o+Y*(3.92-1.583*cos(u))+x*(.792*sin(u)+.233);
   if(n)rod(p,last,.109,.177,0xab8444,"stahl");
   last=p;
  }
 }
 block(o.x,o.z,2.656,2.656);
}
void parkway(float x,float z,float w,float d){
 C sand=0xe6cfab;
 floorAt(x,z,w,d,sand,"kies",2.63,.036f);
}
void bandstand(V o){
 circleBase(o,4.375,.117,0xcac0b1,"platte");
 for(int j=0;j<10;j++){
  V t=Z.yaw(j*tau/10),n=Z.yaw((j+1)*tau/10),p=o+t*3.826;
  cyl(p+Y*1.903,.093,3.713,0x254942,8,"stahl");
  cyl(p+Y*.411,.153,.659,0x254942,12,"stahl");block(p.x,p.z,.295,.295);
  V a=o+t*4.538+Y*3.67,b=o+n*4.538+Y*3.67;
  rod(a,b,.163,.239,0x25544c,"stahl");
  tri(o+Y*5.387,a,b,0x3e7668,"stahl");
  tri(o+Y*5.334,b,a,0x2d443d);
  rod(a,o+Y*5.374,.073,.086,0x345550,"stahl");
  V arm=o+(n+t)*1.94+Y*3.676;
  rod(p+Y*2.843,arm,.066,.07,0x264f47,"stahl");
  if(j%2==0)railing(p,o+n*3.826,1.123,0x305749);
 }
 cyl(o+Y*5.474,.096,.623,gold,10,"stahl");
 ball(o+Y*5.848,{.163,.251,.163},gold,10,5,"stahl");
}
void platz(V c,float w,float d,int code){
 floorAt(c.x,c.z,w-9.414,d-9.414,0xc8bfa9,"plattenweg",2.756,.015);
 if(code%2)fountain(c);
 else{
  // Frei komponierte Bronzeskulptur auf einer Basaltplatte
  solid(c+Y*.366,{6.729,.723,4.117},0x9ea0aa,"stein",2.39);
  for(int j=0;j<7;j++){
   V a=c+X*(.808*(j-3))+Y*.683,b=a+Y*(3.57+3.481*sin((j+.4)*pi/7))+Z*(2.56*sin(j*1.47))+X*(1.36*cos(j*1.24));
   rod(a,b,.46,.39,j%3?C(0x87523b):C(0x43746d),"stahl");
   rod(b,b+V(-.361,1.64,.747),.46,.39,0x935e3d,"stahl");
  }
 }
 for(int s:{-1,1}){
  for(int j=-1;j<2;j++){
   V k=c+V((w*.5-10.81)*s,0,j*(d*.5-12));
   floorAt(k.x,k.z,5.48,4.888,0x80a347,"rasen",2.3,.022);
   tree(k.x,k.z,randomf(8.76,13.2),j+4);
   bench(k+X*(-s*3.422)+Y*.461,Z*s);
  }
  bench(c+Z*(s*9.367)+Y*.461,-X*s);
  papier(c+Z*(s*9.315)+X*2.714);
 }
}
void plazaLot(V c,float w,float d){
 floorAt(c.x,c.z,w,d,0xcfc9c3,"pflaster",2.82,.001);
 for(int s:{-1,1}){
  box(c+Z*(s*d*.5)-Y*.04,{w,.156,.208},stone,"platte",1.779);
  box(c+X*(s*w*.5)-Y*.04,{.209,.151,d},stone,"platte",1.885);
 }
}
void park(){
 model("Q_Park");
 V c{0,0,-157};
 plazaLot(c,234,70);
 floorAt(0,-157,224,60,0x80a955,"rasen",3.319,.019);
 parkway(0,-157,234,4.88);
 for(int s:{-1,1}){
  parkway(0,-157+s*23,213,3.275);
  parkway(105*s,-157,3.322,70);
  parkway(62*s,-157,3.643,70);
 }
 parkway(0,-157,4.15,70);
 floorAt(0,-157,28,21,0xe3dbc1,"mosaik",2.822,.042);
 fountain(c+Y*.05);
 bandstand(c+X*62);
 for(int j:{-1,1}){
  for(int i=-5;i<=5;i++){
   float x=i*18.6+7.66;
   if(abs(abs(x)-62)<8.05)continue;
   bench(c+X*x+Z*(j*3.495)+Y*.46,-X*j);
   if((i+j)%3==0)papier(c+X*(x+2.118)+Z*(j*3.485));
   streetlight(c+X*(x-4.04)+Z*(j*3.44),j>0?pi:0.);
  }
 }
 // Verschiedene Gruppen statt eines gleichmäßigen Baumrasters
 vector<V> planted;
 for(int k=0;k<256;k++){
  V p=c+V(randomf(-111,111),0,randomf(-29.5,29.5));
  float x=abs(p.x),d=abs(p.z-c.z);
  if(d<5.55||abs(d-23.f)<2.79||x<3.667||abs(x-62.f)<4.||abs(x-105.f)<2.93||(d<13&&x<17))continue;
  if((p.x+63)*(p.x+63)+(p.z+145)*(p.z+145)<100.)continue;
  bool clear=true;
  for(V q:planted)if((q-p).length()<5.92)clear=false;
  if(!clear)continue;
  planted.push_back(p);
  tree(p.x,p.z,randomf(7.494,17.713),k);
  if(k%2==1){
   float q=randomf(.744,1.32);
   bough(p+Y*(q*.66),q,C(0x77943f),4);
  }
 }
 // Kleine Teichterrasse
 V t{-63,0,-145};
 circleBase(t,8.483,.198,0xb6b8af,"platte");
 cyl(t+Y*.21,8.24,.037,0x497e7d,48,"fenster");
 for(int i=-8;i<=8;i++)block(t.x,t.z+i,sqrt(71.-i*i)*2.,1.19);
 for(int j=0;j<24;j++){
  V p=t+Z.yaw(tau*j/24)*7.184+Y*.247;
  bough(p+Y*.214,.637,0x899729,3);
  cyl(p-X*.55,.411,.04,0x3a6b45,10);
  ball(p-X*.55+Y*.093,{.168,.104,.172},0xffdec6,7,3);
 }
 halte({-85,0,-125.726},X);
 signboard({-4.109,0,-123.587},X,12);
}
}
