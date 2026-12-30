#pragma once
#include "Geometrie.hpp"
// Kompaktes Digitalfunkgerät. +Z zeigt zur Bedienseite.
// Gehäuseschalen bestehen aus konzentrischen, abgerundeten Profilen.
namespace Handfunk {
const C ink=0x11151c,soft=0x242b33,frame=0x394550,edge=0x53616b,rubber=0x20232b,
        glove=0x30363c,cloth=0x243548,petrol=0x08727a,pale=0xd4e7e4;
const string steel="bruenierung",hide="leder";
void plate(V front,float width,float height,float radius,float depth,float bevel,C tone,const string& mat="base"){
 float r=min(radius,.498f*min(width,height));
 float d=min(min(bevel,depth*.495f),r*.925f);
 constexpr int count=6, total=count*4;
 V ring[4][total];
 for(int i=0;i<total;i++){
  int quad_i=i/count;
  float x=quad_i==0||quad_i==3?1.f:-1.f,y=quad_i<2?1.f:-1.f;
  float a=pi*.5f*(quad_i+(i%count)/float(count-1));
  V p=front+V(x*(width*.5f-r),y*(height*.5f-r),0);
  V o{cos(a),sin(a),0};
  ring[0][i]=p+o*(r-d)-Z*depth;
  ring[1][i]=p+o*r-Z*(depth-d);
  ring[2][i]=p+o*r-Z*d;
  ring[3][i]=p+o*(r-d);
 }
 for(int i=0;i<total;i++){
  int j=(i+1)%total;
  for(int m=0;m<3;m++)quad(ring[m][i],ring[m][j],ring[m+1][j],ring[m+1][i],tone*(m==0?.58f:m==1?.84f:1.04f),mat);
  tri(front,ring[3][i],ring[3][j],tone,mat);
  tri(front-Z*depth,ring[0][j],ring[0][i],tone*.71f,mat);
 }
}
void encoder(float x,float rise,float radius,C tone){
 V c{x,.097f,-.004f};
 tube(c-Y*.004,c+Y*.006,radius*1.14f,radius*1.06f,ink,28);
 tube(c+Y*.006,c+Y*.008,radius*1.056f,radius,edge,28,steel);
 tube(c+Y*.008,c+Y*rise,radius,radius*.92,tone,28);
 for(int i=0;i<18;i++){
  V side=X.yaw(tau*i/18.f);
  tube(c+Y*.008+side*radius,c+Y*rise+side*(radius*.92f),.00068,.00061,tone*1.24,6,"base",false);
 }
 tube(c+Y*rise,c+Y*(rise+.0018),radius*.926,radius*.82,tone*1.114,28);
 rod(c+Y*(rise+.0018)+Z*radius*.24,c+Y*(rise+.0018)+Z*radius*.81,.0017,.00033,pale);
}
void antenna(){
 V p{-.029f,.092f,-.004f};
 tube(p,p+Y*.014,.0103,.0099,ink,24);
 tube(p+Y*.012,p+Y*.018,.0089,.0086,soft,24,steel);
 tube(p+Y*.018,p+Y*.032,.0083,.0067,ink,24);
 for(int i=0;i<7;i++){
  float s=.021f+i*.0017f,r=.00856f-i*.000204f;
  tube(p+Y*s,p+Y*(s+.00083f),r,r,soft,22,"base",false);
 }
 V a=p+Y*.032,b=a+V(-.003,.094,-.004);
 tube(a,b,.0067,.0049,ink,24);
 tube(b-Y*.009,b,.0051,.0051,soft,20);
 ball(b,{.0051,.0029,.0051},soft,20,7);
}
void switches(){
 for(float side:{-1.f,1.f}){
  float x=.0458f*side;
  plate({x,-.011,.019},.006,.148,.0029,.037,.0012,ink);
  for(int i=0;i<6;i++)plate({x+side*.0006,-.076+i*.008,.0187},.0068,.0041,.0018,.034,.0008,frame);
 }
 plate({-.0465,.028,.022},.008,.051,.0039,.041,.001,ink);
 plate({-.0509,.028,.018},.005,.046,.0024,.031,.0016,petrol);
 plate({-.047,.069,.014},.011,.017,.0034,.032,.002,0xec6d29);
 for(int i=0;i<5;i++)
  rod({-.0534,.018+i*.005,.016},{-.0534,.018+i*.005,-.011},.0011,.001,0x68a4a8);
 plate({.032,.089,.0305},.017,.006,.002,.003,.0004,ink);
 plate({.032,.089,.0313},.013,.0035,.0013,.0015,.00046,0x355d51);
 encoder(-.0035,.0201,.0103,soft);
 encoder(.024,.0245,.0128,soft);
 antenna();
}
void front(){
 model("funkgeraet");
 plate({0.,0.,.0228},.089,.192,.0116,.053,.004,soft);
 plate({0.,.003,.0239},.091,.191,.0117,.042,.003,ink);
 plate({0.,.003,.0264},.088,.188,.0112,.028,.003,frame);
 plate({0.,.003,.0285},.0838,.184,.0096,.008,.0016,soft);
 switches();
 // Schutzkanten und Lautsprechergitter, jeweils mit eigener Schattenfuge.
 for(float side:{-1.f,1.f}){
  float x=.0415f*side;
  plate({x,.048,.0323},.0075,.092,.0037,.013,.0022,0x161b22);
  plate({x,-.041,.0333},.0072,.084,.0035,.015,.0021,0x1e252d);
  for(float y:{.079f,-.075f}){
   V p{x,y,.03343f};
   tube(p-Z*.002,p,.00215,.0021,0x363c40,16,steel);
   V slot=V(.00077,.00064,.0);
   rod(p-slot,p+slot,.00058,.00067,ink);
   slot=V(.00064,-.00077,.0);
   rod(p-slot,p+slot,.00058,.00067,ink);
  }
 }
 plate({0.,.066,.0296},.075,.0502,.006,.0031,.001,0x2d353d);
 for(int i=0;i<6;i++){
  float y=.0494f+i*.0055f;
  plate({0.,y,.0306},.068-i*.00066,.00391,.00194,.002,.00065,ink);
  plate({0.,y-.00022,.0317},.063-i*.00062,.00195,.00096,.0018,.00044,0x4a5560);
 }
 plate({-.004,.0847,.0308},.033,.0032,.0014,.0016,.00054,0xc93239);
 // Hinter dem Glas sitzt das LCD mit der laufenden Schichtanzeige.
 plate({0.,.012,.0322},.0774,.0507,.00393,.007,.0012,0x0b1219);
 plate({0.,.012,.0329},.0734,.0467,.0025,.0016,.00058,0x3b4c53);
 panel({0.,.012,.0331},X*.071,Y*.044,white,"funkbild");
 plate({0.,-.0385,.030},.076,.046,.005,.0046,.0014,0x13181f);
 for(int j=0;j<3;j++)for(int i=-1;i<=1;i++){
  V p{.023f*i,-.0239f-.014f*j,.03365f};
  plate(p,.0195,.0109,.00264,.0056,.0013,j==0&&i!=0?(i<0?C(0x086956):C(0x894246)):frame);
  C tint=j==0?C(0xd0ebe5):C(0xb7c7c9);
  if(i==0&&j!=1){
   float y=j==0?.0015f:-.0015f;
   for(int sign:{-1,1})rod(p+V(sign*.003f,-y,.00017),p+V(0,y,.00017),.00091,.00048,tint,"licht");
  }else if(j==1){
   if(i==0)plate(p+Z*.00035,.005,.003,.001,.00055,.00013,tint,"licht");
   else for(int sign:{-1,1})rod(p+V(-i*.0012f,sign*.0022f,.00017),p+V(i*.0012f,0,.00017),.00091,.00048,tint,"licht");
  }else for(int line=0;line<(i>0?2:1);line++)
    box(p+V(0,.002*line-.001*(i>0),.0002),{.006,.00087,.00036},tint,"licht");
 }
 plate({0.,-.076,.03024},.064,.024,.0049,.004,.0013,ink);
 panel({0.,-.0757,.03045},X*.049,Y*.0207,white,"logo");
 model("funklampe");
 plate({.032,.089,.0318},.0122,.0033,.00136,.0011,.00038,0x66ffd3,"licht");
}
void seam(V start,V end,float radius,C tone,int count){
 V d=(end-start)/float(count);
 for(int i=0;i<count;i++)tube(start+d*i,start+d*(i+.58),radius,radius,tone,5,"base",false);
}
void glove_hand(){
 model("funkgeraet");
 V wrist{.065,-.099,.044},elbow{.184,-.24,.376};
 V d=(elbow-wrist).unit(),back=Y.cross(d).unit(),top=d.cross(back).unit();
 tube(wrist,wrist+d*.071,.036,.047,rubber,24,hide);
 tube(wrist+d*.033,wrist+d*.061,.042,.049,ink,24,"stoff");
 tube(wrist+d*.036,wrist+d*.039,.043,.0438,edge,24,hide,false);
 tube(wrist+d*.054,wrist+d*.06,.0478,.0483,petrol,24,"stoff",false);
 tube(wrist+d*.059,elbow,.048,.077,cloth,28,"stoff");
 float offset=.058f,last=.047;
 for(int i=0;i<8;i++){
  float w=.053f+i*.00305f;
  float l=.031f+i*.00048f;
  tube(wrist+d*offset,wrist+d*(offset+.009),last,w+.003,cloth*(.911f+.036f*i),28,"stoff",false);
  tube(wrist+d*(offset+.009),wrist+d*(offset+l),w+.003,w-.001,cloth*1.14,28,"stoff",false);
  offset+=l; last=w-.001;
 }
 tube(wrist+d*.101,wrist+d*.121,.060,.061,0xa7babd,28,"stoff",false);
 tube(wrist+d*.107,wrist+d*.111,.0606,.0617,0xf5edd8,28,"stoff",false);
 seam(wrist+top*.053+d*.071,elbow+top*.08,.00103,0x71818e,27);
 ball({.061,-.05,-.001},{.029,.065,.044},glove,26,14,hide);
 tube(wrist,{.061,-.058,.01},.038,.033,glove,22,hide);
 for(int i=0;i<4;i++){
  float y=-.074f+i*.0221f;
  float r=.0104f+.00055f*i;
  V knuckle{.057,y-.004,-.027},joint{-.005,y,-.041},tip{-.049f+.006f*(i==0),y+.003f,-.031};
  tube(knuckle,joint,r*1.14,r,glove,15,hide);
  tube(joint,tip,r,r*.91,glove,15,hide);
  for(V p:{knuckle,joint,tip})ball(p,{r*1.05f,r,r},glove,15,9,hide);
  tube(tip-X*.0021f,tip+X*.0036f,r*.97,r*1.016,rubber,15,hide,false);
 }
 // Vorgeformter Handschuh und Aufnäher am Handballen.
 for(int i=0;i<4;i++){
  V p{.063,-.089+i*.006,.061};
  tube(p,p+V(.02,-.007,-.009),.0032,.0042,rubber,9,hide);
 }
 // Der Daumen senkt sich beim Scannen zur Taste. Sein Ansatz
 // bleibt als Drehpunkt relativ zum Gerät fest.
 model("funkdaumen");
 V a{.072,-.064,.022},b{.059,-.042,.046},c{.027,-.038,.051};
 tube(a,b,.0185,.016,glove,18,hide);
 ball(a,{.019,.02,.018},glove,18,10,hide);
 ball(b,{.0167,.016,.0164},glove,18,10,hide);
 tube(b,c,.0159,.0129,glove,20,hide);
 ball(c,{.015,.013,.013},glove,18,12,hide);
 tube(b+V(-.012,.002,.0017),b+V(-.017,.002,.002),.0154,.0152,rubber,20,hide,false);
 seam({.026,-.036,.064},{.056,-.039,.0621},.00058,0x73787b,6);
}
}
void handset(){Handfunk::front();Handfunk::glove_hand();}
