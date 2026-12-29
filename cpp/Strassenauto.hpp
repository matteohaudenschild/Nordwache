#pragma once
#include "Geometrie.hpp"
void commuter(){
 for(int v=0;v<4;v++){
  model("parkauto"+std::to_string(v));
  C paint[]={0x8b2124,0xc0c0ba,0x263344,0x33404a},col=paint[v];
  bool high=v==3||v==0;
  const float h=high?1.595:1.425;
  float rear=v==2?1.027:1.411;
  // Karosserie als Folge von unterschiedlich breiten Querschnitten.
  struct Ring{float y,w,n,b;};
  Ring rings[]={{.166,.831,-1.946,1.941},{.328,.896,-2.083,2.073},{.647,.909,-2.108,2.063},{.835,.884,-1.421,1.966},{.889,.843,-1.026,1.794},{h-.071f,.719,-.371,rear},{h,.647,-.212,rear-.16f}};
  auto point=[&](int i,int j){
   Ring r=rings[i];
   float ab=j==0||j==5||j==6||j==7?-1:1;
   float z=j<=2||j==7?r.n:r.b;
   return V(ab*(j==2||j==3||j==6||j==7?r.w:r.w-.147),r.y,z+(j==7||j==2?.155:j==3||j==6?-.136:0));
  };
  for(int l=0;l<6;l++)for(int j=0;j<8;j++){
   int u=(j+1)%8;
   quad(point(l,u),point(l,j),point(l+1,j),point(l+1,u),l==4?C(0x335064):l==0?iron:col,l==4?"autoglas":"lack");
  }
  panel({0,h,(-.212+rear-.16)*.5},X*1.292,-Z*(rear+.053),col,"lack");
  for(int s:{-1,1}){
   V a{.899*s,0,0};
   rod({.85*s,.866,.292},{.719*s,h-.066,.316},.058,.108,black);
   box(a+Y*.9-Z*.676,{.24,.137,.226},col,"lack");
   for(float z:{-1.304f,1.303f}){
    V o{.804*s,.326,z};V side=X*s;
    tube(o-side*.137,o+side*.135,.343,.343,0x191b21,13);
    tube(o+side*.131,o+side*.14,.224,.219,metal,12,"stahl");
    tube(o+side*.142,o+side*.146,.154,.154,iron,9);
    for(int k=0;k<3;k++){
     V u={0,sin(k*pi/3)*.204,cos(k*pi/3)*.204};
     rod(o+side*.148-u,o+side*.148+u,.051,.041,metal);
    }
   }
   for(float x:{-.623f,.623f})box({x,.612,s>0?2.052:-2.101},{.447,.146,.069},s>0?red:milk,"lack");
   panel({0,.435,s>0?2.089:-2.132},X*(.542*s),Y*.119,white,"kenn_zivil");
  }
  box({0,.487,-2.105},{.809,.19,.023},iron);
  for(int s:{-1,1}){
   panel({0,.43,s>0?2.12:-2.143},X*(.533*s),Y*.119,white,"kenn_zivil");
   V back={.62*s,.642,2.084};
   rod(back-X*.18,back+X*.18,.084,.037,red,"licht");
   V pfront={.607*s,.675,-2.105};
   rod(pfront-X*.183,pfront+X*.183,.046,.039,milk,"licht");
   rod({s*.848,.896,-1.012},{s*.716,h-.069,-.368},.082,.071,col,"lack");
   rod({s*.855,.887,1.664},{s*.719,h-.065,rear-.132},.113,.088,col,"lack");
   rod({s*.876,.891,-.934},{s*.876,.891,1.666},.04,.046,black);
  }
  spot(0,0,3.8,7.648,.94,.03);spot(0,0,3.042,5.494,.986,.035);
 }
}
