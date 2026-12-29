#pragma once
#include "Botschaft.hpp"
void lamp(float x,float z,float a){
 V o{x,0,z},f=Z.yaw(a),h=X.yaw(a);
 tube(o,o+Y*6.09,.106,.064,iron,10,"stahl");
 tube(o,o+Y*.67,.166,.14,steel,10,"stahl");
 rod(o+Y*6,o+Y*6.22+f*1.41,.096,.109,steel,"stahl");
 cuboid(o+Y*6.22+f*1.531,h*.458,Y*.174,f*.978,iron,"stahl");
 cuboid(o+Y*6.13+f*1.55,h*.396,Y*.047,f*.806,0xffedc4,"licht");
 block(x,z,.21,.21);spot(x,z,1.3,1.15,.84);
 model("laternen");
 panel(o+Y*.037+f*2.7,h*11.7,-f*11.,C(.98,.68,.32,.217),"lichtkegel");
 V head=o+Y*6.082+f*1.57;
 panel(head,X*1.4,Y*1.4,C(.97,.73,.45,.16),"schein");
 panel(head,Z*1.4,Y*1.4,C(.97,.73,.45,.16),"schein");
 model("strasse");
}
void roadsign(float x,float z,float a,bool park){
 V b{x,2.50f,z},f=Z.yaw(a),h=X.yaw(a);
 cyl({x,1.46f,z},.044,2.92,metal,12,"stahl");
 cuboid(b,h*.58,Y*.61,f*.119,metal,"stahl");
 panel(b+f*.062,h*.525,Y*.558,white,park?"park":"tempo");block(x,z,.14,.14);spot(x,z,.84,.84);
}
void streets(){
 model("strasse");
 C road=0x5b5d65,tar=0x4f535b,paint=0xe7e6dc;
 // Die durchlaufenden Asphaltbahnen entstehen in Viertel.hpp.
 floorAt(0,-6,54,42.4,road,"asphalt",4.4,-.061);
 for(int i:{-1,1}){
  floorAt(33*i,-6,12.0,41,tar,"asphalt",5,-.017);
  for(float x:{29.5f*i,36.5f*i}){
   floorAt(x,-6,.104,38,paint,"fahrbahnfarbe",1,-.005);
   if(x>0)floorAt(x-33,-35,.104,5,paint,"fahrbahnfarbe",1,-.005);
  }
  for(int j=0;j<10;j++)floorAt(33*i,-24+j*4,.135,2.12,paint,"fahrbahnfarbe",1,-.003);
 }
 for(float z:{20.88f,-33.16f}){
  floorAt(0,z,53.79,11.31,tar,"asphalt",5,-.016);
  for(int i=0;i<13;i++)floorAt(-24+4*i,z,2.08,.125,paint,"fahrbahnfarbe",1,-.003);
  for(float d:{-3.54f,3.54f}){
   for(int i=0;i<10;i++){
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
  for(int j=-5;j<=5;j++)floorAt(x,z+j*.92f,2.92,.427,0xe3e1d7,"fahrbahnfarbe",1,-.001);
 }
 for(float z:{-23.48f,11.44f})for(float x:{-33.f,33.f})for(int j=-5;j<=5;j++)floorAt(x+j*.92,z,.438,2.52,0xe0dfd4,"fahrbahnfarbe",1,-.001);
 for(float x:{-22.84f,-13.6f,-4.36f,4.88f,14.12f,23.36f}){
  for(float z:{-27.69f,15.562f,26.345f,-38.69f}){
   place("gitter",{x,.003,z});
  }
 }
 for(float x:{-19.64f,-5.7f,9.78f,24.45f}){
  lamp(x,27.32,pi);lamp(x,-39.62,0);
 }
 for(float x:{-23.8f,-12.1f,23.1f})lamp(x,14.82,0);
 for(float z:{-23.f,-8.f,6.37f}){
  lamp(-26.58,z,-pi*.5f);lamp(26.58,z,pi*.5f);
  lamp(-39.52,z,pi*.5f);lamp(39.52,z,-pi*.5f);
 }
 roadsign(-3.66,14.59,.41,true);roadsign(23.73,14.5,1.11,false);
 roadsign(-24.68,27.515,pi,false);roadsign(-26.43,-19,.21,true);roadsign(26.42,3.46,pi,true);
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
