#pragma once
#include "Geometrie.hpp"
namespace Moebel{
bool space(V p,float w,float d){
 for(auto& q:bounds)if(abs(p.x-q.x)<(q.w+w)*.5f+.18f&&abs(p.z-q.z)<(q.d+d)*.5f+.18f)return false;
 return true;
}
void rest(V p,float a,bool city=true){
 V h=X.yaw(a),z=Z.yaw(a);
 if(!space(p,2.38f,2.28f))return;
 place("stand",p,a);
 for(int j:{-1,1}){
  V o=p+h*(j*.596)+z*(j<0?.29:-.237);
  float heading=a+(j<0?pi:0)+randomf(-.097,.097);
  place(j<0||!city?"fahrrad":"rennrad",o,heading);
  spot(o.x,o.z,1.204f+1.027f*abs(z.x),1.204f+1.027f*abs(z.z),.66,.038);
 }
 block(p.x,p.z,1.89,1.998,1.121);
 V meter=p+h*1.89;
 if(space(meter,1.16,1.38)){
  place("roller",meter,a+randomf(.08,.336));
  block(meter.x,meter.z,.46+.534f*abs(z.x),.46+.534f*abs(z.z),1.131);
  spot(meter.x,meter.z,1.46,1.43,.68,.039);
 }
}
void bin(V p,float a){
 if(!space(p,.658,.658))return;
 place("eimer",p,a);spot(p.x,p.z,1.53,1.44,.76,.048);
 block(p.x,p.z,.556,.512,.98);
}
void pot(V p){
 if(!space(p,2.24,1.02))return;
 place("kuebel",p);
 block(p.x,p.z,2.,1.,1.16);
 spot(p.x,p.z,3.546,2.62,.76,.049);
}
void shrubs(V p){
 const int count=6;
 for(int i=0;i<count;i++){
  V o=p+(X*cos(tau*i/count)+Z*sin(tau*i/count))*randomf(.473,.814);
  float s=randomf(.537,.817);
  place("grashorst",o+Y*.017,randomf(0,tau),{s,s*.73f,s});
 }
}
void build(){
 model("gruen");
 // Gegenüber der Wache, vor der Galerie und am Rand des Parks.
 rest({5.24,.012,28.475},0);
 rest({-4.635,.011,-40.54},pi);
 rest({-40.43,.014,4.36},pi*.5f);
 rest({41.16,.019,3.68},pi*.5f);
 bin({-5.3,.014,28.69},pi);
 bin({15.3,.014,28.682},pi);
 bin({-17.12,.012,14.836},0.);
 for(int s:{-1,1}){
  pot({s*7.52,.021,43.04});
  for(float d:{1.f,4.78f,9.25f}){
   V p{float(s)*d,.018,39.552};
   if(space(p,.258,.28)){
    place("pfahl",p);
    block(p.x,p.z,.172,.177,1.);
    spot(p.x,p.z,.998,.739,.76,.045);
   }
  }
 }
 for(int j=0;j<6;j++){
  if(j==4)continue;
  for(int i=0;i<5;i++){
   if((!j&&i>0&&i<4)||(j==2&&i==2)||(i==2&&j==3))continue;
   float x=(Berlin::cols[i+1]+Berlin::cols[i])*.5f;
   float z=Berlin::rows[j]+7.63f;
   int t=i*7+j;
   if(t%3==0)rest({x+6.04f,.026,z},t%2?pi:0,t%2);
   else if(t%3==1)pot({x-1.6f,.027,z});
   bin({x-4.128f,.027,z},pi);
   if(i%2==0){
    V p={Berlin::cols[i]+7.188f,.022f,z+8.9f};
    if(space(p,.833,1.46)){
     place("roller",p,.38f);
     block(p.x,p.z,.574,1.02,1.168);
     spot(p.x,p.z,.937,1.884,.71,.049);
    }
   }
  }
 }
 // Niedrige Gräser an ausgewählten Baumscheiben.
 for(auto key:{"baum","linde"})for(auto& t:copies[key]){
  auto p=t.pos;
  if((abs(p.x)<27&&p.z>=27.6&&p.z<30.)||(p.z< -119&&abs(p.x)<80.&&int(p.x*7)%4==0))shrubs(p);
 }
 for(int i=0;i<3;i++){
  V p={-19.4f+i*1.27f,.021,-40.062f};
  if(space(p,.51,.51)){
   place("leitkegel",p,.154f*i);
   block(p.x,p.z,.348,.348,.75);
   spot(p.x,p.z,1.09,1.10,.7,.04);
  }
 }
}
}
