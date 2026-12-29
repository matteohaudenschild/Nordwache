#pragma once
#include "Geometrie.hpp"
void bench(V p,V h){
 V v=Y.cross(h);
 for(int i=-2;i<=2;i++)cuboid(p+v*(.105*i),h*2.15,Y*.052,v*.094,0xb27b51);
 for(int i=0;i<3;i++)cuboid(p-v*.24+Y*(.174+i*.125),h*2.15,Y*.102,v*.054,0xab7249);
 for(float s:{-.83f,.83f}){
  V m=p+h*s;
  rod(m+v*.17,m+v*.17-Y*.46,.075,.075,iron);
  rod(m-v*.21+Y*.5,m-v*.21-Y*.46,.075,.075,iron);
  rod(m-v*.27-Y*.055,m+v*.26-Y*.055,.09,.08,iron);
 }
 spot(p.x,p.z,abs(h.x)*1.6f+1.5,abs(h.z)*1.6f+1.5);
 block(p.x,p.z,abs(h.x)*1.52f+.59,abs(h.z)*1.52f+.59,.792f);
}
// Leichte Fassade aus versetzten Schichten. Die äußeren Sternfelder sind durchbrochen.
void rotunda(){
 V o{-9,0,-7.5};const int n=48;
 auto r=[&](int i,float radius){return o+V(sin(tau*i/n),0,cos(tau*i/n))*radius;};
 cyl(o+Y*.22,9.45,.46,stone,n,"stein");
 cyl(o+Y*8.6,8.94,16.9,0x112f40,n);
 cyl(o+Y*18.7,8.57,3.0,0x283c51,n);
 for(int i=0;i<n;i++){
  V a=r(i,9.12),b=r(i+1,9.12),q=r(i,9.72),t=r(i+1,9.72);
  for(int j=0;j<5;j++){
   V y=Y*(.36+j*3.35);
   quad(a+y,b+y,b+y+Y*3.35,a+y+Y*3.35,C(j==4?0x4b89ad:0x387494)*randomf(.87,1.07),"fenster");
  }
  rod(a,a+Y*17.14,.067,.067,0x82919c);
  V c=r(i,8.64),d=r(i+1,8.64);
  quad(c+Y*17,d+Y*17,d+Y*20,c+Y*20,C(0x418ec4)*randomf(.92,1.03),"fenster");
  rod(c+Y*17,c+Y*20,.072,.072,0x90a7b3);
  quad(q+Y*.44,t+Y*.44,t+Y*17.05,q+Y*17.05,C(0xe4ebe6)*randomf(.94,1.04),"stern",1,13,0,0,.84);
  rod(q+Y*.37,q+Y*17.15,.058,.058,0xccd0ce,"stahl");
  for(float y:{.48f,4.27f,8.12f,11.95f,15.77f,17.1f})rod(q+Y*y,t+Y*y,.08,.066,metal,"stahl");
  if(i%2==0){
   rod(c+Y*18.78,r(i,9.47)+Y*19.98,.12,.08,iron);
   rod(q+Y*17,q+Y*17.79,.036,.036,metal);
  }
  for(float y:{17.36f,17.79f})rod(q+Y*y,t+Y*y,.043,.043,metal,"stahl");
  V l=r(i,9.42),h=r(i+1,9.42);
  if(i%2==0)for(int j=0;j<=4;j++){
   V f=(l+(h-l)*(j*.2f));rod(f+Y*19.96,f+(o-f)*.12+Y*19.96,.11,.08,steel);
  }
  rod(l+Y*19.99,h+Y*19.99,.16,.29,milk,"stahl");
 }
 for(float y:{3.72f,7.07f,10.42f,13.77f,17.12f})cyl(o+Y*y,9.23,.23,iron,n);
 cyl(o+Y*17.04,9.77,.16,milk,n,"stahl");cyl(o+Y*20.01,8.81,.27,metal,n,"stahl");
 cyl(o+Y*20.19,8.65,.18,0xe3e6e5,n);
 // Gestaffelte, eng an der Rundung anliegende Kollisionsflächen
 for(int i=-9;i<=9;i++){
  float width=2*sqrt(9.68f*9.68f-i*i);
  block(o.x,o.z+i,width,1.04);
 }
 spot(o.x,o.z,28,28,.98);
}
void reception(){
 // Hinterbau und Sockel. Der Empfang im Erdgeschoss kann betreten werden.
 solid({7,8.41,-11.6},{21,16.8,11.2},0x9ca6a6,"platte",4);
 box({7.1,10.27,-3.22},{20.8,13.25,6.32},0x193b50);
 solid({-.5,1.87,-3},{4.6,3.74,5.9},0xabb4b6,"platte",4);
 solid({16,1.87,-3},{3.0,3.74,5.9},0xb7b9b8,"platte",3.7);
 box({5.6,17.65,-9.6},{16.5,1.7,13.15},0xd8dada,"platte",4);
 box({6,18.55,-9.65},{16.1,.16,13.2},metal);
 box({7,16.87,-9},{21.3,.24,18.2},milk,"stahl");
 for(int side=0;side<3;side++){
  V h=side==0?X:(side==1?-Z:-X);
  V o=side==0?V(-3.5,0,.04):side==1?V(17.56,0,.04):V(17.5,0,-17.26);
  V w=h.cross(Y);
  int n=side==1?10:12;float sw=side==1?1.732:1.75;
  for(int i=0;i<n;i++){
   for(int j=0;j<5;j++){
    if(side==0&&j==0)continue;
    float start=j==0?.23f:3.64f+(j-1)*3.29f;
    V a=o+h*(i*sw)+Y*start;
    quad(a,a+h*sw,a+h*sw+Y*3.26,a+Y*3.26,C(0x5591a9)*randomf(.83,1.055),"fenster");
   }
   V p=o+h*(i*sw)+w*.025;
   rod(p+Y*(side==0?3.5:.18),p+Y*16.76,.083,.086,steel,"stahl");
   if(side==0&&i>1&&i<10)panel({-3.5f+(i+.5f)*sw,17.57f,-2.945f},X*1.704,Y*1.33,0x4d83a4,"fenster");
  }
  for(float y:{.24f,3.55f,6.88f,10.17f,13.46f,16.73f}){
   if(side==0&&y<1)continue;
   cuboid(o+h*(n*sw/2)+Y*y+w*.016,h*(n*sw),Y*.126,w*.13,iron,"stahl");
   if(y>3)cuboid(o+h*(n*sw/2)+Y*(y+.17)+w*.027,h*(n*sw),Y*.205,w*.03,0x274656);
  }
 }
 for(float x:{2.2f,11.8f}){
  solid({x,6.53,.39},{.76,13.06,.96},0xd3d7d4,"stahl");
  box({x,6.53,.895},{.52,12.92,.025},0xe7ebe6,"stahl");
  box({x+(x<5?.45f:-.45f),6.53,.38},{.12,12.97,.59},0x536063,"stern",.6);
 }
 box({7,13,.4},{10.36,.74,.96},0xd9dedc,"stahl");
 box({7,12.51,.51},{8.9,.37,.38},metal,"stern",.52);
 box({7,8.65,.19},{2.18,2.18,.15},gold,"stahl");panel({7,8.65,.278},X*2.05,Y*2.05,white,"wappen");
 // Vordach mit Glaslamellen
 for(int i=0;i<10;i++){
  float x=1.6f+i*1.2f;
  box({x,3.72,1.91},{.086,.16,3.94},steel,"stahl");
  if(i<9)box({x+.6f,3.8,1.91},{1.115,.046,3.92},0x96aab0,"scheibe");
  if(i%3==0)tube({x,3.71,3.65},{x,5.7,.1},.036,.036,metal);
 }
 box({7,3.82,3.87},{11.02,.21,.17},metal,"stahl");
 for(float x:{3.18f,4.69f,9.34f,10.84f,12.55f,13.95f}){
  solid({x,1.8,.018},{1.49,3.54,.06},0x8db6bc,"scheibe");
  box({x-.74f,1.8,.09},{.067,3.6,.1},iron,"stahl");
  box({x,1.1,.086},{1.49,.044,.035},0xe4dcbd);
 }
 for(float x:{5.46f,8.57f,14.61f})solid({x,1.8,.04},{.125,3.6,.17},steel,"stahl");
 box({7,3.07,.056},{3.07,.86,.17},steel);panel({7,3.09,.154},X*3.04,Y*.46,white,"empfang");
 for(float x:{5.53f,8.5f}){
  box({x,1.31,-.86},{.05,2.62,1.61},0x9cbec7,"scheibe");
  box({x,1.31,-1.69},{.105,2.62,.105},steel);
 }
 box({8.22,3.59,-2.91},{12.7,.18,6.11},0xd3cebf);
 floorAt(8.35,-3,12.3,6,0xe5e2d5,"platte",2.4,.022);
 for(float x=3;x<14;x+=1.55f)for(float z:{-1.6f,-4.25f})cyl({x,3.47,z},.14,.07,0xffe6bc,12,"licht");
 solid({7,.52,-3.72},{5.45,1.04,1.2},0x956c49,"stein",2.5);
 box({7,1.06,-3.72},{5.63,.105,1.3},0xebdec7);
 for(int i=0;i<16;i++)box({4.55f+i*.321f,.59,-3.095},{.05,.88,.062},0x775642);
 panel({7,.643,-3.05},X*.735,Y*.735,white,"wappen");
 panel({7,2.25,-5.985},X*7.9,Y*1.32,white,"botschaft");
 box({5.5,1.37,-3.9},{.69,.42,.071},coal);
 box({5.5,1.195,-3.9},{.085,.211,.075},steel);
 bench({13.62,.46,-2.98},Z);
 spot(7,-3.72,9.1,2.5);
}
void fence(V a,V b,bool bars=true){
 V h=(b-a).unit(),w=h.cross(Y);
 float len=(b-a).length();V mid=(a+b)*.5;
 auto plank=[&](float y,float height,float width,C c,const string& m="base"){cuboid(mid+Y*y,h*len,Y*height,w*width,c,m,2.2);};
 plank(.274,.55,.42,0xd1d2cd,"platte");plank(.57,.064,.476,metal);
 int n=std::ceil(len/3.05f);
 for(int i=0;i<=n;i++)box(a+h*(len*i/n)+Y*1.68,{.113,2.3,.113},iron,"stahl");
 if(bars){
  for(float y:{.82f,2.32f})plank(y,.084,.093,iron,"stahl");
  int count=std::ceil(len/.185f);
  for(int i=0;i<count;i++)cuboid(a+h*((i+.5f)*len/count)+Y*1.63,h*.04,Y*2.084,w*.073,0x47535e,"stahl");
 }else{
  plank(1.48,1.83,.21,0xc0c1b9,"platte");plank(2.42,.09,.282,steel);
  plank(2.69,.04,.05,iron);for(float i=.5;i<len;i+=.3)box(a+h*i+Y*2.59,{.036,.39,.036},iron);
 }
 block(mid.x,mid.z,abs(a.x-b.x)+.33,abs(a.z-b.z)+.33);
}
void sliding(const string& name,float width,bool pedestrian){
 model(name);
 box({0,.165,0},{width,.209,.154},steel,"stahl");
 box({0,2.481,0},{width,.12,.14},steel,"stahl");
 for(float s:{-.5f,.5f})box({s*width,1.34,0},{.093,2.51,.135},metal,"stahl");
 for(float x=-width/2+.11;x<width/2;x+=.146f)box({x,1.37,0},{.045,2.41,.054},iron,"stahl");
 box({0,1.06,.015},{width,.13,.09},steel);
 if(pedestrian){
  box({0,1.38,.078},{.57,.57,.047},gold);
  panel({0,1.38,.109},X*.53,Y*.53,white,"wappen");
 }else{
  for(int i=-3;i<=3;i++)box({i*.95f,1.06,.071},{.45,.082,.009},i%2==0?red:milk,"licht");
 }
}
void bollard(float x,float z){
 cyl({x,.425,z},.109,.85,0x536273,12,"stahl");
 cyl({x,.82,z},.116,.105,metal,12,"stahl");cyl({x,.71,z},.112,.067,0xe35243,12,"licht");
 block(x,z,.215,.215);spot(x,z,.9,.9,.92);
}
void reader(float x,float z,float a){
 V p{x,0,z},f=Z.yaw(a),h=X.yaw(a);
 cuboid(p+Y*.753,h*.24,Y*1.51,f*.146,steel,"stahl");
 cuboid(p+Y*1.225+f*.085,h*.318,Y*.438,f*.076,black);
 panel(p+Y*1.235+f*.13,h*.297,Y*.336,white,"leser");
 cuboid(p+Y*1.01+f*.13,h*.22,Y*.023,f*.036,0x69ecd6,"licht");
 block(x,z,.27,.25);spot(x,z,.9,.74);
}
void booth(){
 // Wachraum, zugänglich über den Hof
 floorAt(10.43,9.54,5.94,3.92,0xbdbdac,"platte",1.56,.028);
 for(float z:{7.53f,11.47f}){
  solid({10.43,.471,z},{5.89,.94,.18},0xb0b6b3,"platte",1.4);
  box({10.43,1.84,z},{5.87,1.8,.072},0xa0c9d1,"scheibe");
  for(float x=7.51f;x<13.45f;x+=1.46)box({x,1.83,z},{.098,1.88,.153},iron,"stahl");
  box({10.43,.974,z},{6.06,.09,.34},steel,"stahl");
 }
 for(float x:{7.5f,13.36f}){
  float w=x<10?1.24f:3.86f;
  for(float z:{7.56f+w/2,11.44f-w/2}){
   solid({x,.47,z},{.19,.94,w},metal,"platte",1.4);
   box({x,1.83,z},{.056,1.81,w},0x92b0bc,"scheibe");
   for(float d:{-.5f,.5f})box({x,1.36,z+d*w},{.113,2.72,.111},iron,"stahl");
   if(x>10)break;
  }
 }
 box({10.43,2.841,9.45},{6.49,.33,4.912},steel,"stahl");
 box({10.43,3.04,9.45},{6.55,.09,4.99},milk);
 box({10.43,2.653,9.45},{4.94,.08,.553},0xffedcc,"licht");
 panel({10.43,2.835,11.923},X*2.32,Y*.326,white,"wache");
 box({10.52,2.32,11.425},{5.84,.113,.113},steel);
 // Bedienpult
 solid({10.41,.42,10.8},{4.79,.82,.862},0x4e5e66);
 box({10.41,.866,10.8},{4.9,.093,.968},stone);
 for(int i=-1;i<=1;i++){
  V p={10.28f+i*.95f,1.306f,10.9f};
  box(p,{.91,.54,.093},black);
  panel(p-Z*.053,-X*.853,Y*.479,white,"display");
  box(p-Y*.3,{.067,.199,.09},coal);
  box(p-Y*.38,{.46,.05,.22},steel);
 }
 box({10.27,.942,10.51},{.518,.045,.217},black);
 for(int i=0;i<10;i++)for(int j=0;j<3;j++)box({10.06f+i*.045f,.974,10.44f+j*.059f},{.037,.017,.041},steel);
 box({9.127,.954,10.634},{.49,.067,.38},petrol);box({9.12,.996,10.634},{.438,.023,.34},milk);
 cyl({11.736,1.012,10.661},.084,.19,milk);cyl({11.736,1.11,10.661},.071,.011,0x3c2b21);
 solid({12.946,1,8.233},{.655,2,.98},steel);
 for(float z:{8.01f,8.456f}){
  box({12.6,1,z},{.042,1.82,.423},metal);box({12.568,1,z+.131f},{.059,.224,.036},coal);
 }
 box({10.21,.242,9.47},{.1,.47,.1},coal);box({10.21,.472,9.47},{.54,.112,.54},iron);
 box({10.21,.793,9.223},{.544,.667,.125},0x284458);
 for(float s:{-.17f,.17f})box({10.21,.061,9.47f+s},{.551,.09,.055},iron);
 block(10.21,9.47,.5,.5);
}
void forecourt(){
 floorAt(0,-6.5,50,37,0xd6d2c8,"platte",3.6,.005);
 floorAt(18,3.5,9,17,0x8c9497,"pflaster",3.2,.012);
 for(float x:{14.1f,21.9f})for(float z=-4;z<12;z+=2.05f)floorAt(x,z,.105,1.08,0xebd2a0,"base",1,.024);
 floorAt(5.5,6.05,3,11.8,0xe5ded3,"pflaster",2,.019);
 fence({-25,0,12},{-.8,0,12});fence({-25,0,-25},{-25,0,12},false);
 fence({-25,0,-25},{25,0,-25},false);fence({25,0,-25},{25,0,12});
 fence({21,0,12},{25,0,12});fence({-.8,0,12},{3.9,0,12});
 // Botschaftsschild, Eingang mit Baldachin und Gegensprechanlage
 solid({1.52,.51,12.19},{4.7,1.01,.54},0xcac9c1,"platte",2);
 panel({1.54,.632,12.47},X*4.44,Y*.74,white,"botschaft");
 box({1.54,1.727,12.16},{1.18,1.18,.22},0xb6aea1,"stahl");
 panel({1.54,1.727,12.285},X*1.105,Y*1.105,white,"wappen");
 for(float x:{3.954f,7.046f,14.27f,21.22f}){
  solid({x,1.444,12},{.368,2.89,.585},metal,"stahl");
  box({x,1.36,12.304},{.204,.553,.063},black);
  for(int j=0;j<5;j++)box({x,1.47f+j*.019f,12.345},{.152,.008,.004},metal);
  box({x,1.247,12.348},{.114,.088,.023},0x5de9c8,"licht");
  if(x<8)panel({x,2.25,12.307},X*.314,Y*.642,white,"tor");
 }
 box({5.5,2.935,12.16},{3.76,.145,1.682},0x829192,"scheibe");
 for(float z:{11.41f,12.877f})box({5.5,2.968,z},{3.907,.127,.144},metal,"stahl");
 for(float x:{3.725f,4.575f,5.425f,6.275f,7.125f})box({x,2.989,12.156},{.07,.156,1.728},steel);
 for(float x:{4.55f,6.45f})cyl({x,2.844,12.49},.097,.058,0xffedc2,14,"licht");
 box({5.5,.034,11.818},{3.093,.049,.103},steel);
 box({17.74,.034,11.811},{6.81,.049,.145},steel);
 booth();
 for(float x:{3.275f,7.481f,13.587f,21.808f})bollard(x,13.084);
 for(float x:{2.95f,4.53f,9.51f,11.2f,12.9f})bollard(x,4.27);
 // Flaggenmast
 cyl({.93,.222,6.217},.336,.45,stone);
 cyl({.93,5.082,6.217},.058,10.16,metal,16,"stahl");
 ball({.93,10.16,6.217},{.108,.108,.108},gold);
 block(.93,6.217,.39,.39);
 reader(-21.46,3.53,.4f);reader(1.385,-20.47,pi);reader(22.7,-8.6f,-pi*.48f);
 reader(-20.32,13.13,0);
 bench({-8.8,.462,4.145},X);
 // Virtueller Wartungsschrank und Leuchte
 solid({-19.737,.69,-14.5},{1.24,1.38,.58},0x6a807c,"stahl");
 for(float x:{-20.029f,-19.45f})box({x,.72,-14.804},{.55,1.22,.056},0x8d9997);
 for(int i=0;i<5;i++)box({-20,.364f+i*.057f,-14.841},{.398,.024,.021},iron);
 sliding("fuss",2.812,true);sliding("zufahrt",6.64,false);
 model("flagge");
 for(int i=0;i<24;i++)for(int j=0;j<7;j++){
  float dx=2.74f/24,dv=1.602f/7;
  V a={float(dx*i),float(-1.602+dv*j),.025f*sin(i*.5f)};
  quad(a,a+X*dx,a+X*dx+Y*dv,a+Y*dv,white,"fahne",1.f/24,1.f/7,i/24.f,(6-j)/7.f);
 }
}
