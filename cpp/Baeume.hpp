#pragma once
#include "Geometrie.hpp"
#include "Stadtgruen.hpp"
// Mehrstufiges Astwerk. Die Blattfächer werden über die Kronennormalen beleuchtet.
void facher(V p,V h,V v,C col,V outward,float factor){
 auto &s=(*mesh)["laub"];int idx=(int)s.verts.size();
 V a=p-h*.5f-v*.5f;
 V n=(outward*.78+Y*.29).unit();
 for(int j=0;j<4;j++){
  float u=j==1||j==2,t=j>=2;
  V delta=h*(u-.5)+v*(t-.5);
  V normal=(n+delta*.355f).unit();
  s.add(a+h*u+v*t,normal,col*(t?1.035:.69)*factor,{u,1-t});
 }
 s.indices.insert(s.indices.end(),{idx,idx+2,idx+1,idx,idx+3,idx+2});
}
void bough(V p,float size,C color,int detail){
 for(int i=0;i<detail;i++){
  float angle=i*2.39f,frac=randomf(.2,.8),y=randomf(-.31,.53);
  V h=X.yaw(angle),f=Z.yaw(angle);
  V mid=p+(f*frac+Y*y)*size;
  facher(mid,h*size*2.25f,(Y+f*randomf(-1,1)).unit()*size*2.37f,color,f+Y*y,1.);
 }
}
void tree(float x,float z,float h,int seed=0,bool far=false,bool lawn=false){
 float s=h*.096f;
 if(!far){
  spot(x,z,6*s,5.74*s,.62,.03);
  spot(x,z,1.81*s,1.77*s,.8,.034);
  roundBlock(x,z,.2625*s,h);
  Stadtgruen::lineTree(x,z,s,lawn);
 }
 float spread=randomf(.8,1.07)*s;
 place(seed%5?"baum":"linde",{x,.006,z},randomf(0,tau),{spread,s,spread});
}
void prototypes(){
 for(int kind=0;kind<2;kind++)for(int lod=0;lod<3;lod++){
  model(string(kind?"linde":"baum")+(lod==1?"_fern":lod==2?"_weit":""));
  C bark=0xb9a893,leaf=kind?0x9eae43:0x719437;
  V O{},a={.08,2.52,-.1},b={-.09,4.78,.24},c={.55,7.89,-.14};
  int seg=lod==0?10:5;
  tube(O,a,.29,.221,bark,seg,"rinde",false,.61);
  if(lod<2)tube(a,b,.222,.153,bark,seg,"rinde",false);
  if(!lod)tube(b,c,.153,.031,bark,6,"rinde",false);
  if(!lod)for(int j=0;j<6;j++){
   V v=X.yaw(j*1.0472);
   tube(O+v*.45,a*.26+v*.12,.063,.133,bark*.81,5,"rinde",false);
  }
  std::mt19937 local(71+kind*27);
  auto span=[&](float a,float b){return a+(b-a)*float(local())/float(local.max());};
  for(int j=0;j<(lod==2?10:12);j++){
   float t=(j+.26)/(lod==2?10:12),ang=j*2.398+kind*.664;
   V f=Z.yaw(ang),h=X.yaw(ang);
   V root=a+(b-a)*t;
   V q=Y*(5.23+4.28*t)+f*(span(2.07,3.55)*(1.12-.893*t))+h*span(-.56,.54);
   V crux=root+(q-root)*.541f+h*span(-.36,.35)-Y*.395f;
   if(!lod){
    tube(root,crux,.116-.041*t,.048,bark,6,"rinde",false);
    tube(crux,q,.059,.012,bark,5,"rinde",false);
   }else if(lod==1&&j%2==0)tube(root,q,.128,.018,bark,4,"rinde",false);
   C col=leaf*span(.75,1.07)*(.834+.298*t);
   if(lod==2){
    facher(q,h*4.52,Y*4.672,col,f+Y*.35,1.);
    continue;
   }
   for(int s:{-1,1}){
    V tip=q+h*(s*.872)+f*span(-.43,.211)+Y*span(-.87,.56);
    if(!lod)tube(crux,tip,.042,.009,bark,4,"rinde",false);
    float rad=span(.88,1.13);
    V dir=(f+Y*span(-.88,1.14)+h*(s*.78f)).unit();
    V vector=tip-crux;
    V up=vector.unit(),side=up.cross(f+h*(s*.4)).unit();
    if(side.length()<.1)side=h;
    float len=span(2.84,3.54)*rad;
    V origin=crux+up*(len*.462);
    facher(origin,side*(3.46f*rad),up*len,col,dir,1.128);
    if(!lod){
     V other=up.cross(side).unit(),w=(up+side*span(-.37,.37)).unit();
     facher(crux+w*(len*.515),other*(2.956f*rad),w*len,col,dir,1.12);
     if((s==1||j%3==0)){
      V tilt=(up+f*.713+side*float(s*.185)).unit();
      facher(tip+tilt*.73,(other-side).unit()*(2.567f*rad),tilt*2.675,col,dir,1.086);
     }
    }
   }
   if(!lod)facher(q-Y*.13,(h-f*.72).unit()*3.32,(f+Y*.58).unit()*3.085,col*.81,f,1.);
  }
 }
}
