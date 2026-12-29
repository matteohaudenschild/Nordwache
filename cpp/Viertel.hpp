#pragma once
#include "Park.hpp"
#include "Strassenauto.hpp"
namespace Berlin{
void quarter(int i,int j){
 float w=cols[i+1]-cols[i]-12.f,d=rows[j+1]-rows[j]-12.f;
 V c{(cols[i+1]+cols[i])*.5,0,(rows[j+1]+rows[j])*.5};
 if(j==0&&i>=1&&i<=3)return;
 if(j==4||i==2&&j==2)return;
 model(mark("Q",i,j));
 plazaLot(c,w,d);
 bool central=abs(i-2)+abs(j-2)==1;
 int key=i+5*j;
 bool square=(i==3&&j==3)||(i==1&&j==1)||(i==0&&j==5);
 if(square){
  platz(c,w,d,key);
  if(i==3)halte(c+V(-.5*w+3.46,0,.33*d),Z);
 }else{
  float front=w-12.47,deep=d-11.965;
  int type=(i*3+j)%5;
  float bite=std::min(deep*.405f,13.4f);
  if(i==2&&j==3){
   // Platz vor der Galerie mit liegenden Fenstern und Kolonnade
   zeile(c+Z*(deep*.5f),X,front,bite,1,16,2,true);
   V p=c-Z*9.47;
   building(p,-X,front-3.54,10.76,3,2,6,0xc3b9ab,true);
   cuboid(p-Z*2.46+Y*3.939,X*(front-.42),Y*.554,Z*5.49,0x897d74,"beton",2.5);
   logo(p-Z*5.213+Y*3.972,-X*5.275,.595,6);
   for(int a=-3;a<=3;a++)if(a)solid(p-Z*4.38+Y*1.936+X*(a*5.96),{.328,3.876,.328},0xb7b5ac,"stahl");
   for(float p:{-11.46f,11.46f})bench(c+V(p,.47,-17.29),-X);
  }else if(key==11||key==13||key==7){
   int id=key==11?1:key==13?3:2;
   for(int s:{-1,1}){
    V edge=c+X*(front*.5*s);
    building(edge,-Z*s,deep-2,front*.37,4+(key+s)%3,s<0?id:(id+1)%5,key+(s+1)*2,palette(id,key),true);
   }
   floorAt(c.x,c.z,front*.23,deep-1.42,0x87ab46,"rasen",2.65,.018);
   for(int m:{-1,1}){
    V k=c+Z*(m*deep*.237);
    tree(k.x,k.z,12.,m+1);
    bench(k+X*3.247+Y*.45,Z);
   }
  }else if(type==4||key==25){
   V p=c+Z*(deep*.389);
   zeile(p,X,front*.852,bite,4,key,2,true);
   floorAt(c.x,c.z-deep*.188,front,deep*.48,0x94b05d,"rasen",2.96,.014);
   for(int s:{-1,1})for(int a:{-1,1}){
    V o=c+V(s*front*.326,0,-deep*.226+a*deep*.136);
    tree(o.x,o.z,11.+randomf(-2,3.5),key);
   }
   floorAt(c.x,c.z-deep*.17,4.36,deep*.577,0xcac1ab,"plattenweg",2.5,.027);
   bandstand(c-Z*(deep*.26));
  }else{
   int n=front>55?3:2;
   zeile(c+Z*(deep*.5f),X,front,bite,type,key,n,true);
   zeile(c-Z*(deep*.5f),-X,front,bite,(type+2)%5,key+3,n,true);
   float len=deep-2*bite-3.57;
   if(len>12.1){
    for(int s:{-1,1}){
     float bay=(s==1&&key%3?7.742f:0.f);
     if(len-bay<10.09)continue;
     V p=c+X*(front*.5*s)+Z*bay*.5;
     building(p,-Z*s,len-bay,11.67,4+(key+1)%2,type,key,palette(type,key),true);
    }
    floorAt(c.x,c.z,front*.334,len*.887,0x8eaa4c,"rasen",2.843,.019);
    tree(c.x,c.z,randomf(9.6,14.2),key);
    bench(c+Y*.465+X*4.686,Z);
   }
  }
 }
 for(int s:{-1,1}){
  if(!(central&&i==2&&s==2-j)){
   float z=c.z+s*(d*.5-1.621);
   int n=int(w/14);
   for(int q=0;q<n;q++){
    float x=c.x+w*((q+.5f)/n-.5f);
    if(!(i==2&&j==3&&s<0&&abs(x-17.75)<3.05))
     tree(x,z,randomf(8.27,13.114),key+q);
    if(q%2==0)streetlight({x+3.12f,0,z+s*.949f},s>0?0:pi);
   }
   if((key+s)%4==0)papier({c.x-3.727f,0,z});
  }
  if(!(central&&j==2&&s==2-i)){
   float x=c.x+s*(w*.5-1.265);
   for(float z=c.z-d*.5+7.61;z<c.z+d*.5-4.58;z+=15.62){
    if(i==3&&j==3&&s==-1&&z>c.z+12)continue;
    tree(x,z,randomf(9.43,14.748),key+s);
    if(int(z)%2==0)streetlight({x+s*.336,0,z+4.57},s*pi*.5);
   }
  }
 }
}
void skyline(){
 for(int s:{-1,1}){
  for(int j=0;j<6;j++){
   if(j==4)continue;
   model(mark("B",s+1,j));
   float span=rows[j+1]-rows[j];
   V p=V(s*232.,0,(rows[j]+rows[j+1])*.5);
   zeile(p,Z*s,span,14.0,(j+2)%4,15+j,3,false,true);
   for(float z=rows[j]+4;z<rows[j+1];z+=12.576)tree(s*227.32,z,randomf(8,15.92),j);
   if(j==3||j==5){
    float z=j==3?107:165;building({s*232.,0,z},Z*s,20.,14.,5,1,3,stone,false,true);
   }
  }
  for(int i=0;i<5;i++){
   model(mark("H",s+1,i));
   float z=s<0?-210:260;
   float x=(cols[i]+cols[i+1])*.5;
   zeile({x,0,z},-X*s,cols[i+1]-cols[i]+(i==0||i==4?18:0),16.,(i+1)%5,i+16,3,false,true);
   for(float q=cols[i]+4;q<cols[i+1];q+=13.36)tree(q,z-s*4.18,randomf(10.43,16.756),i);
  }
  // Bürotürme, hintere Bebauung und angedeutete Kuppeln
  model(mark("H_Fern",s+1,0));
  for(int i=-5;i<=5;i++){
   float x=47*i,height=randomf(17,32);
   box({x,height*.5,s<0?-241.f:293.f},{37,height,27},0x897c78);
  }
 }
}
}
void district(){
 using namespace Berlin;
 prototypes();commuter();streetparts();
 roads();canal();park();
 for(int i=0;i<5;i++)for(int j=0;j<6;j++)quarter(i,j);
 skyline();
}
