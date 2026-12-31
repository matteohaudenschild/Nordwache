#pragma once
#include "Stadt.hpp"
namespace Berlin{
constexpr float cols[]={-220,-123,-33,33,123,220};
constexpr float rows[]={-198,-116,-33.16,20.88,98,174,248};
constexpr float kanal=136;
const C kreide=0xd5d4cb;
string mark(string s,int a,int b){return s+std::to_string(a)+"_"+std::to_string(b);}
void logo(V o,V h,float height,int id){
 V a=o-h*.5-Y*(height*.5);
 quad(a,a+h,a+h+Y*height,a+Y*height,white,"laeden",.99,.059f,.005f,id/16.f+.00175f);
}
// Eine Anzeige besteht aus drei abgeschirmten Linsen. Der seitliche
// UV-Versatz codiert die Phasenverschiebung für den Materialstapel.
void signalHead(V mid,V f,int phase,float scale){
 V h=Y.cross(f);
 cuboid(mid-f*.017,h*(.416*scale),Y*(1.015*scale),f*.149,0x151f20);
 cuboid(mid+f*.062,h*(.392*scale),Y*(.992*scale),f*.018,0xadb4ae);
 cuboid(mid+f*.078,h*(.367*scale),Y*(.967*scale),f*.016,0x192323);
 for(int j=0;j<3;j++){
  V p=mid+Y*((1-j)*.296*scale)+f*.089;
  tube(p,p+f*.042,.131*scale,.124*scale,0x101d20,12,"base",false);
  V a=p-h*(.125*scale)-Y*(.125*scale)+f*.044;
  C c=j==0?C(0xff0000):j==1?C(0x00ff00):C(0x0000ff);
  V u=h*(.25*scale),v=Y*(.25*scale);
  quad(a,a+u,a+u+v,a+v,c,"ampel",1,1,2*phase,0,1);
  for(int n=0;n<6;n++){
   auto edge=[&](int k){
    float angle=(k-3)*.455;
    return p+f*.028+(h*sin(angle)+Y*cos(angle))*(.127*scale);};
   auto brim=[&](int k){return edge(k)+f*(.041+.099*cos((k-3)*.455));};
   quad(edge(n),brim(n),brim(n+1),edge(n+1),0x293438);
   quad(edge(n+1),brim(n+1),brim(n),edge(n),0x101819);
  }
 }
}
void trafficLight(V o,V f,int phase){
 V h=Y.cross(f),side=o+h*6.776f+f*6.611f;
 const C green=0x465854;
 tube(side,side+Y*5.24,.088,.068,green,10,"stahl");
 tube(side,side+Y*.347,.134,.119,green,10,"stahl");
 tube(side+Y*5.21,side+Y*5.736-h*.562,.072,.062,green,10,"stahl");
 tube(side+Y*5.736-h*.562,side+Y*5.736-h*5.11,.065,.051,green,10,"stahl");
 tube(side+Y*5.74-h*4.952,side+Y*5.004-h*4.952,.04,.04,green,8,"stahl");
 signalHead(side+Y*2.83+f*.19,f,phase,1.);
 signalHead(side+Y*5.066-h*4.952+f*.153,f,phase,1.171);
 panel(o+h*1.831+f*12.69-Y*.003,h*3.47,-f*.272,kreide,"fahrbahnfarbe");
 roundBlock(side.x,side.z,.118,5.49);
}
void signboard(V o,V f,int id){
 V h=Y.cross(f);
 tube(o,o+Y*3.08,.055,.047,steel,8,"stahl");
 o=o+Y*2.904;
 cuboid(o,h*1.918,Y*.359,f*.104,0x354855);
 logo(o+f*.056,h*1.871,.328,id);
 logo(o-f*.056,-h*1.871,.328,id);
 roundBlock(o.x,o.z,.055,3.086);
}
void streetlight(V o,float a){
 place("laterne",o,a);
 roundBlock(o.x,o.z,.163,6.49);
 spot(o.x,o.z,1.311,1.311,.78,.047);
}
void streetparts(){
 model("laterne");
 tube({},Y*6.49,.121,.069,iron,9,"stahl");
 tube({},Y*.643,.183,.143,steel,9,"stahl");
 rod(Y*5.985,Y*6.482+Z*1.26,.068,.074,metal,"stahl");
 cuboid(Y*6.473+Z*.983,X*.108,Y*.103,Z*2.245,steel,"stahl");
 box(Y*6.45+Z*1.928,{.631,.181,1.023},iron);
 box(Y*6.355+Z*1.993,{.533,.051,.825},0xffedcb,"licht");
 model("papierkorb");
 cyl(Y*.429,.232,.827,0xb95226,12,"stahl");
 cyl(Y*.846,.251,.082,iron,12,"stahl");
 cyl(Y*.897,.161,.027,black,12);
 for(int j:{-1,1})box({0,.967,j*.209},{.45,.17,.047},iron);
 cyl(Y*1.055,.248,.041,iron,12,"stahl");
}
void papier(V o){place("papierkorb",o);roundBlock(o.x,o.z,.249,1.1);spot(o.x,o.z,.85,.85,.8,.05);}
void halte(V o,V h){
 V f=h.cross(Y);
 // Glasunterstand mit Bank, Haltestellenschild und Fahrplan
 for(auto i:{-1,1}){
  V a=o+h*(i*2.21);
  cuboid(a+Y*1.309,h*.087,Y*2.63,f*.119,iron,"stahl");
  cuboid(a+Y*1.319+f*.79,h*.038,Y*2.41,f*1.58,0xb5cdd1,"scheibe");
  cuboid(a+Y*1.327+f*1.55,h*.092,Y*2.646,f*.088,iron,"stahl");
  V p=a+f*.78;
  block(p.x,p.z,.148+abs(f.x)*1.58,.148+abs(f.z)*1.58);
 }
 cuboid(o+Y*1.38,h*4.39,Y*2.388,f*.063,0xaed3db,"scheibe");
 cuboid(o+Y*2.69+f*.768,h*4.89,Y*.18,f*1.98,steel,"stahl");
 cuboid(o+Y*2.675+f*1.766,h*4.86,Y*.115,f*.041,0xe7be34);
 cuboid(o+Y*1.488+f*.081,h*.85,Y*1.038,f*.065,0xe7ebe2);
 for(int i=0;i<14;i++)cuboid(o+Y*(1.866-i*.057)+f*.125,h*(i%3?.63:.42),Y*.014,f*.014,steel);
 bench(o+h*.49+Y*.453+f*.54,h);
 V a=o-h*2.846+f*1.57;
 cyl(a+Y*1.695,.061,3.396,0xf5c240,10);
 cuboid(a+Y*2.986,h*.774,Y*.785,f*.117,0x276448);
 for(int i:{-1,1})panel(a+Y*2.986+f*(.06*i),h*(.76*i),Y*.76,white,"halt");
 roundBlock(a.x,a.z,.061,3.4);
 block(o.x,o.z,abs(h.x)*4.37+.11,abs(h.z)*4.37+.11);
 papier(o+h*2.89+f*1.365);
}
void route(int i,int j,bool across){
 float x=cols[i],z=rows[j],len=across?cols[i+1]-x:rows[j+1]-z;
 V center{x,0,z},h=across?X:Z,f=h.cross(Y);
 bool original=(across&&i==2&&(j==2||j==3))||(!across&&(i==2||i==3)&&j==2);
 V o=center+h*(.5*len);
 panel(o-Y*.028,h*(len-12.0),-f*12,0x545861,"asphalt",(len-12)/4.09,12/4.09);
 // Straßeneinbauten, Ablaufrinnen und kleine ausgebesserte Stellen
 for(int side:{-1,1}){
  for(float t=14.f;t<len-9.5f;t+=24.973f){
   V p=center+h*t+f*(side*5.715);
   panel(p-Y*.003f,h*.469,-f*.385,0xd4cdc6,"rost");
  }
 }
 for(float t=17.33f;t<len-9.f;t+=33.053f){
  V p=center+h*t+f*(1.847f*(i%2?1.f:-1.f));
  panel(p-Y*.003f,h*.763,-f*.763,white,"schacht");
 }
 if(original)return;
 const bool crossing=(i+j)%3==0||(!across&&j==4);
 const float margin=crossing?10.073f:7.5f;
 for(float t=crossing?11.8f:8.f;t<len-(crossing?11.6f:7.5f);t+=5.5f)
  panel(center+h*t-Y*.011,h*2.714,-f*.118,kreide,"fahrbahnfarbe");
 // Die Enden der Parkstreifen waren teils weiter als 80 cm im Überweg.
 // Das Raster nur dort verdichten. Reihenfolge und Wagenzahl bleiben gleich.
 const int slots=int(std::ceil((len-23.f)/5.36f));
 const float spacing=crossing?min(5.36f,(len-2*margin)/slots):5.36f;
 for(int d:{-1,1}){
  panel(o+f*(d*3.615)-Y*.011,h*(len-2*margin),-f*.087,kreide,"fahrbahnfarbe");
  if(!across&&j==4)continue; // Brücken bleiben frei
  float seed=10.f;
  for(int n=0;n<=slots;n++,seed+=5.36f){
   V p=center+h*((crossing?margin:10.f)+spacing*n)+f*(d*4.74);
   panel(p-Y*.01,h*.078,-f*1.025,kreide,"fahrbahnfarbe");
   if(n<slots&&((int(seed)+i+j+d)%5==0)){
    V a=p+h*(spacing*.5f-.003f);
    int type=(i*5+j*3+int(seed))%4;
    place("parkauto"+std::to_string(type),a,(across?-pi*.5f:pi)+(d<0?pi:0));
    // Die Kollisionsform folgt dem Wagen auch nach einem Fahrerwechsel.
   }
  }
 }
 if(crossing){
  for(int s:{-1,1})zebra(o+h*(s*(len*.5-8.38))-Y*.003,h,2.386,.94,.387,0xdbdacf);
 }
}
void roads(){
 for(int i=0;i<6;i++)for(int j=0;j<7;j++){
  float x=cols[i],z=rows[j];
  model(mark("R",i/2,j/2));
  floorAt(x,z,12,12,0x57595f,"asphalt",4.09,-.028);
  if(i<5)route(i,j,true);
  if(j<6&&!(j==0&&(i==2||i==3))&&!(j==4&&(i==2||i==4)))route(i,j,false);
  if(i==1||i==4){
   V o{x,0,z};int s=i==1?1:-1;
   if(j==1||j==3||j==5){
    for(int q:{1,-1}){
     int phase=(i*7+j*11)%38;
     trafficLight(o,X*q,phase);
     trafficLight(o,-Z*q,(phase+19)%38);
    }
   }else signboard(o+X*(s*6.834)+Z*6.92,-Z,j==0?9:(j==4?8:13));
  }
 }
 // Bordstreifen um das äußere Stadtkarree
 for(float s:{-1.f,1.f}){
  model(s<0?"R_West":"R_Ost");
  for(auto spec: {V(-42.5,0,323),V(203.5,0,101)}){
   floorAt(230*s,spec.x,8,spec.z,0xcac9c1,"pflaster",2.63,.002);
   box({s*226,-.025,spec.x},{.21,.135,spec.z},stone,"platte",1.56);
  }
  float z=s<0?-208:258;
  floorAt(0,z,473,8,0xc8c6ba,"pflaster",2.653,0);
  box({0,-.021,z-4*s},{452,.131,.206},stone,"platte",1.647);
 }
}
}
