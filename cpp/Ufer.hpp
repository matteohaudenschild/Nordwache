#pragma once
#include "Haeuser.hpp"
namespace Berlin{
constexpr float bridges[]={-220,-123,33,220};
void railing(V a,V b,float height,C col,bool fence=true){
 V h=(b-a).unit(),f=h.cross(Y);
 float span=(b-a).length();
 int count=max(1,int(roundf(span/2.63)));
 rod(a+Y*height,b+Y*height,.068,.072,col,"stahl");
 for(float t:{.125f,.47f,.82f})rod(a+Y*height*t,b+Y*height*t,.037,.036,col,"stahl");
 for(int i=0;i<=count;i++)cuboid(a+(b-a)*(float(i)/count)+Y*height*.5,h*.071,Y*(height+.053),f*.088,col,"stahl");
 V p=(a+b)*.5;
 if(fence)block(p.x,p.z,abs(b.x-a.x)+.132,abs(b.z-a.z)+.132);
}
void barge(float x,float z,int k){
 V o{x,-1.47,z};
 C rumpf=k?C(0x073e47):C(0x252f41);
 C weiss=0xefe9e2;
 box(o+Y*.099,{20,1.3,4.351},rumpf,"stahl");
 box(o+Y*.714,{20.437,.24,4.465},weiss);
 box(o+Y*1.724+X*.487,{15.348,1.84,3.911},weiss);
 box(o+Y*2.694+X*.487,{15.651,.144,4.15},weiss);
 box(o+Y*2.789+X*6.37,{2.631,.411,3.461},rumpf);
 for(int s:{-1,1}){
  V a=o+X*(10*s);
  V b=o+X*(12*s);
  V h=Z*(-s);
  quad(a+h*2.18+Y*.716,b+Y*1.126,b-Y*.18,a+h*2.18-Y*.47,rumpf,"stahl");
  quad(a-h*2.18-Y*.47,b-Y*.18,b+Y*1.126,a-h*2.18+Y*.716,rumpf,"stahl");
  tri(a+h*2.16+Y*.811,a-h*2.16+Y*.811,b+Y*1.126,weiss);
  panel(o+Y*1.779+X*(.48+7.7*s),h*3.47,Y*1.13,0x354956,"fenster");
  for(int j=0;j<12;j++){
   V p=o+V((j-5.5)*1.235+.48,1.752,s*1.978);
   panel(p,X*(1.125*s),Y*1.179,0x34576b,"fenster");
   if(j%3==0)tube(p-Y*1.174,p-Y*1.232+Z*(.334*s),.311,.312,coal,10);
  }
  railing(o+X*(-7.229)+Y*2.772+Z*(1.95*s),o+X*7.978+Y*2.772+Z*(1.95*s),.832,metal,false);
 }
 for(int j=0;j<6;j++)for(int s:{-1,1}){
  V seat=o+V(-6.31+j*1.58,2.978,s*1.15);
  box(seat,{.492,.453,1.242},0x9b6244);
  box(seat-X*.19+Y*.268,{.115,.49,1.22},0xa06e4f);
 }
 cyl(o+Y*3.147-X*8.579,.093,4.611,metal,12);
 panel(o+Y*5.023-X*7.769,X*1.536,Y*.754,k?C(0xe4b534):C(0x156575));
}
void canal(){
 // Das Wasser reicht bis hinter die Stadtsilhouette.
 model("wasser");
 floorAt(0,kanal,1144,35,0x265765,"wasser",7.5,-1.557);
 model("Q_Ufer");
 for(int s:{-1,1}){
  float z=kanal+s*24.5f;
  floorAt(0,z,482,15.0,0x777368,"kies",2.5,-.062f);
  box({0,-2.047,kanal+s*17.314},{633,3.89,.819},0xe7d3b9,"klinker",3.);
  for(int k=0;k<=4;k++){
   float from=k==0?-244:bridges[k-1]+8.48f;
   float to=k==4?244:bridges[k]-8.48f;
   float w=to-from,mid=(from+to)*.5;
   floorAt(mid,z,w,15.016,0xe1d7c8,"mosaik",3.41,.006);
   floorAt(mid,z-s*1.594,w,6.21,0xdddbd2,"plattenweg",2.921,.015);
   box({mid,-.037,kanal+s*32.},{w,.143,.216},0xd2cabc,"platte",1.886);
   box({mid,-.051,kanal+s*17.22},{w,.279,.65},0xd3cbbc,"platte",1.287);
   railing({from,0,kanal+s*17.224f},{to,0,kanal+s*17.224f},1.143,0x2c5356);
   for(float p=from+5;p<to-3.;p+=11.32){
    V t{p,0,kanal+s*28.62f};
    floorAt(p,t.z,6.71,4.9,0x88af54,"rasen",2.36,.018);
    tree(p,t.z,randomf(9.23,13.814),int(abs(p)));
    if(p+3.915<to){
     if(int(p)%2==0)streetlight(t+X*3.865+Z*(1.57*s),s>0?pi:0.);
     else bench({p+3.861,.46,z},-X*s);
    }
   }
   for(float p=from+15;p<to-3;p+=39.74)papier({p,0,kanal+19*s});
  }
  for(float x:bridges)for(int side:{-1,1}){
   floorAt(x+7.231*side,z,2.49,15.,0xd8d7ce,"pflaster",2,.001);
   box({x+6.01*side,-.037,z},{.17,.146,14.971},stone,"platte",1.4);
  }
  for(float x:bridges)floorAt(x,z,12,15,0x5c5b61,"asphalt",4.09,-.068);
 }
 // Zusammenhängende Gehwege über die Bögen.
 for(float x:bridges){
  box({x,-.472,kanal},{16.89,.796,34.03},0xaa9782,"platte",3.487);
  for(int d:{-1,1}){
   V a{x+d*8.384,0,kanal-17.202},b=a+Z*34.404;
   railing(a,b,1.264,0x36544c);
   box({x+d*8.294,-.067,kanal},{.377,.401,34.328},0xc5c1b6,"platte",2.06);
   box({x+d*6.085,-.062,kanal},{.211,.219,34.064},0xd5ccba,"platte",2.);
   floorAt(x+d*7.169,kanal,2.354,34.,0xd8d2c2,"mosaik",2.86,.007);
   for(int t:{-1,1}){
    float z=kanal+t*14.873f;
    solid({x+d*8.255,.739,z},{.69,1.46,.78},0xc8beac,"platte",1.9);
    streetlight({x+d*7.934,0,z},-d*pi*.5);
    box({x+d*7.87,-1.38,kanal+t*11.41f},{1.51,2.17,2.13},0xb8a894,"klinker",2.6);
   }
  }
 }
 for(float x:{-33.f,123.f}){
  signboard({x-1,0,104.74},-Z,8);
  signboard({x+1,0,167.29},Z,13);
 }
 barge(-51,130,0);barge(139,145,1);
}
}
