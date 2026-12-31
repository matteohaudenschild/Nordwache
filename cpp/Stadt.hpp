#pragma once
#include "Botschaft.hpp"
#include "Laternen.hpp"
void lamp(float x,float z,float a){
 V o{x,0,z},f=Z.yaw(a),h=X.yaw(a);
 tube(o,o+Y*6.09,.106,.064,iron,10,"stahl");
 tube(o,o+Y*.67,.166,.14,steel,10,"stahl");
 rod(o+Y*6,o+Y*6.22+f*1.41,.096,.109,steel,"stahl");
 cuboid(o+Y*6.22+f*1.531,h*.458,Y*.174,f*.978,iron,"stahl");
 cuboid(o+Y*6.13+f*1.55,h*.396,Y*.047,f*.806,0xffedc4,"licht");
 roundBlock(x,z,.141,6.21);spot(x,z,1.3,1.15,.84);
 model("laternen");
 Laternen::add(o+Y*6.13+f*1.55);
 V head=o+Y*6.082+f*1.57;
 panel(head,X*1.4,Y*1.4,C(.97,.73,.45,.16),"schein");
 panel(head,Z*1.4,Y*1.4,C(.97,.73,.45,.16),"schein");
 model("strasse");
}
// Fahrrad- und Fahrbahnsicht teilen sich denselben umgekanteten Blechkörper.
// Der Kreis ist auch im Schatten rund. Die Lackfläche endet im Metallfalz.
enum class Schild{Tempo,Parkplatz,Ueberweg};
void roadsign(float x,float z,float a,Schild kind){
 const bool park=kind!=Schild::Tempo;
 const V foot{x,0,z},f=Z.yaw(a),h=X.yaw(a);
 const V b=foot+Y*2.50f+f*.073f;
 const C zinc=0x9ca5aa,edge=0xc9cdcd;
 tube(foot,foot+Y*2.717,.038,.038,zinc,14,"stahl");
 tube(foot,foot+Y*.126,.064,.055,0x6f7778,14,"stahl");
 tube(foot+Y*.104,foot+Y*.134,.058,.056,edge,14,"stahl");
 tube(foot+Y*2.706,foot+Y*2.728,.041,.039,0x536067,14,"stahl");
 const float half=park?.273f:.304f;
 auto point=[&](int i,float inset){
  float r=(park?.026f:half)-inset;
  if(!park)return (h*cos(i*tau/56)+Y*sin(i*tau/56))*r;
  int corner=i/6;
  float t=(corner+(i%6)/5.f)*pi*.5f;
  return (h*(corner==0||corner==3?1:-1)+Y*(corner<2?1:-1))*(half-.026f)+(h*cos(t)+Y*sin(t))*r;
 };
 Surface &face=(*mesh)[kind==Schild::Ueberweg?"ueberweg":park?"park":"tempo"];
 int start=int(face.verts.size()),count=park?24:56;
 face.add(b,f,white,{.5f,.5f});
 for(int j=0;j<count;++j){
  V d=point(j,.004f);
  face.add(b+d,f,white,{.5f+d.dot(h)/((half-.004f)*2),.5f-d.y/((half-.004f)*2)});
  face.indices.insert(face.indices.end(),{start,start+1+(j+1)%count,start+1+j});
  int k=(j+1)%count;
  auto p=[&](int i,float radius,float depth){return b+point(i,radius)-f*depth;};
  auto lip=[&](float r0,float t0,float r1,float t1,C tone){
   quad(p(j,r0,t0),p(k,r0,t0),p(k,r1,t1),p(j,r1,t1),tone,"stahl");};
  lip(0,.003,.004,0,edge);
  lip(0,.018,0,.003,zinc);
  lip(.003,.018,0,.018,edge);
  lip(.003,.006,.003,.018,0x65727c);
  tri(b-f*.006,p(k,.003,.006),p(j,.003,.006),0x929e9f,"stahl");
 }
 for(int sign:{-1,1}){
  V p=b+Y*(.146f*sign);
  cuboid(p-f*.015,h*.357,Y*.038,f*.018,zinc,"stahl");
  for(int s:{-1,1}){
   cuboid(p+Y*(s*.018)-f*.016,h*.357,Y*.005,f*.021,edge,"stahl");
   V stud=p+h*(s*.063);
   tube(stud-f*.031,stud-f*.04,.008,.008,edge,6,"stahl");
  }
  cuboid(p-f*.028,h*.152,Y*.029,f*.009,0x747e83,"stahl");
  tube(p-f*.073-Y*.014,p-f*.073+Y*.014,.043,.043,edge,14,"stahl");
 }
 roundBlock(x,z,.067,3.286);spot(x,z,.61,.61);
}
void streets(){
 model("strasse");
 C road=0x5b5d65,tar=0x4f535b,paint=0xe7e6dc;
 // Die durchlaufenden Asphaltbahnen entstehen in Viertel.hpp.
 floorAt(0,-6,54,42.4,road,"asphalt",4.4,-.061);
 for(int i:{-1,1}){
  floorAt(33*i,-6,12.0,41,tar,"asphalt",5,-.017);
  for(float x:{29.5f*i,36.5f*i})floorAt(x,-6.02,.104,31.69,paint,"fahrbahnfarbe",1,-.005);
  for(int j=0;j<8;j++)floorAt(33*i,-20+j*4,.135,2.12,paint,"fahrbahnfarbe",1,-.003);
 }
 for(float z:{20.88f,-33.16f}){
  floorAt(0,z,53.79,11.31,tar,"asphalt",5,-.016);
  for(int i=0;i<(z>0?11:10);i++)floorAt(-18.+4*i,z,2.08,.125,paint,"fahrbahnfarbe",1,-.003);
  for(float d:{-3.54f,3.54f}){
   for(int i=1;i<(z>0?10:9);i++){
    float x=-22.5f+i*5.0f;
    if(z>0&&d<0&&x>12)continue;
    floorAt(x,z+d,4.91,.087,paint,"fahrbahnfarbe",1,-.004);
    floorAt(x-2.46f,z+d*1.23f,.078,1.524f,paint,"fahrbahnfarbe",1,-.005);
   }
  }
 }
 // Bordsteine und Gehwege liegen bündig an den Einfahrten
 C walk=0xc5c2bc,edge=0xd4d3cd;
 for(float x:{-25.98f,25.98f}){
  floorAt(x,-6.2f,2.02,36.7,walk,"pflaster",2,.003);
  box({x*1.038f,-.044,-6.20},{.19,.114,36.64},edge,"platte",1);
 }
 for(float z:{13.62f,-26.18f}){
  floorAt(0,z,54, z>0?3.2f:2.33f,walk,"pflaster",2.4,.001);
  box({0,-.045f,z>0?15.206f:-27.28f},{54,.132,.199},edge,"platte",1);
  if(z>0)floorAt(17.743f,z,6.67,3.268,0xa4a4a1,"pflaster",2,.013);
 }
 for(float x:{-22.1f,22.64f})for(float z:{20.87f,-33.16f}){
  if(x>0&&z>0)continue;
  zebra({x,-.001,z},X,2.92,.92,.427,0xe3e1d7);
 }
 for(float z:{-23.48f,11.44f})for(float x:{-33.f,33.f})zebra({x,-.001,z},Z,2.52,.92,.438,0xe0dfd4);
 for(float x:{-22.84f,-13.6f,-4.36f,4.88f,14.12f,23.36f}){
  for(float z:{-27.69f,15.562f,26.345f,-38.69f}){
   place("gitter",{x,.003,z});
  }
 }
 // Lichtmasten zwischen die Baumkronen setzen. Die Lichtkarte
 // verwendet die verschobenen Leuchten und ihre Aufstandspunkte.
 for(float x:{-16.35f,-5.32f,3.37f,24.45f})lamp(x,27.32,pi);
 for(float x:{-16.35f,-2.87f,5.21f,24.45f})lamp(x,-39.62,0);
 for(float x:{-23.8f,-12.1f,23.1f})lamp(x,14.82,0);
 for(float z:{-23.f,-8.f,6.37f}){
  lamp(-26.58,z,-pi*.5f);lamp(26.58,z,pi*.5f);
  lamp(-39.52,z,pi*.5f);lamp(39.52,z,-pi*.5f);
 }
 roadsign(-3.66,14.59,.41,Schild::Parkplatz);roadsign(23.73,14.5,1.11,Schild::Tempo);
 roadsign(-24.68,27.515,pi,Schild::Tempo);roadsign(-26.43,-19,.21,Schild::Parkplatz);roadsign(26.42,3.46,pi,Schild::Parkplatz);
 // Auf beiden Anfahrten der vier von Passanten benutzten Übergänge.
 for(int i:{-1,1}){
  roadsign(-22.1f+i*1.728f,20.87f-i*6.386f,i*pi*.5f,Schild::Ueberweg);
  roadsign(22.64f+i*1.84f,-33.16f-i*6.39f,i*pi*.5f,Schild::Ueberweg);
  roadsign(-33.f+i*6.418f,-23.48f+i*1.789f,i<0?pi:0,Schild::Ueberweg);
  roadsign(33.f+i*6.497f,11.44f+i*1.863f,i<0?pi:0,Schild::Ueberweg);
 }
 for(float x:{-24.8f,-7.4f,13.42f,22.75f})bench({x,.46,28.975},-X);
 for(float x:{-14.9f,16.75f})bench({x,.46,-41.37},X);
}
#include "Baeume.hpp"
void foliage(){
 model("gruen");
 for(int i=0;i<4;i++){
  tree(-23.1,-19.8+i*8.83,8.52+randomf(0,3.6),i);
  tree(23.68,-21+i*8.86,8.76+randomf(0,2.9),i+2);
 }
 tree(-15.27,8.31,9.14,1);
 for(int i=0;i<5;i++){
  tree(-20.78+i*10.34,28.731,randomf(8.76,13.8),i+1);
  tree(-20.6+i*10.2,-40.17,randomf(7.7,10.84),i);
 }
 for(float z:{-17.f,-2.f,13.f}){
  tree(-40.3,z,randomf(8.6,14.63),int(z+32),false);
  tree(40.3,z,randomf(9.46,14.63),int(z+34),false);
 }
 for(float x:{-13.51f,-7.12f,-2.f}){
  V p{x,.297,8.74};
  solid(p,{4.48,.57,1.86},0xa8aba7,"platte",1.56);
  box(p+Y*.32,{4.26,.08,1.67},0x685846);
  for(int i=-2;i<=2;i++){
   float h=randomf(.51,.91);
   V q=p+Y*.596+X*(i*.811);
   V base=p+Y*.362+X*(i*.811);
   place("wacholder",base,h*9,{.504f,h*.668f,.579f});
   for(int j:{-1,1})place("busch",base+Z*(j*.505f),h*4.18f,{1.27f,h*1.52f,1.12f});
  }
  spot(p.x,p.z,6.5,3.75,.87);
 }
}
