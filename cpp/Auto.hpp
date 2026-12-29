#pragma once
#include "Geometrie.hpp"
// Einzelne Räder um ihre lokale X-Achse, Radaußenseite zeigt nach +X.
void wheel(){
 model("rad");
 C reifen=0x20232b;
 struct R{float x,r;}; R shape[]={{-.098,.172},{-.106,.235},{-.103,.292},{-.079,.317},{.079,.317},{.103,.294},{.11,.256},{.103,.207},{.097,.178}};
 for(int i=1;i<9;i++){
  auto a=shape[i-1],b=shape[i];tube(X*a.x,X*b.x,a.r,b.r,reifen,32,"base",false,1);
 }
 for(int i=-1;i<=1;i++)tube(X*(i*.046-.005),X*(i*.046+.006),.3175,.3175,0x141820,32,"base",false);
 tube(X*-.093,X*.071,.177,.177,0x262b30,26,"base");
 tube(X*.069,X*.08,.144,.144,0x707375,26,"stahl");
 tube(X*.079,X*.109,.062,.047,0xc3c6c6,20,"stahl");
 tube(X*.098,X*.108,.206,.198,0xebeeec,32,"stahl",false);
 tube(X*.107,X*.081,.196,.181,0x828687,32,"stahl",false);
 tube(X*.108,X*.115,.033,.031,0x495159,16,"stahl");
 for(int i=0;i<5;i++){
  float f=i*tau/5;
  V a{0,sin(f),cos(f)};
  for(float k:{-.19f,.19f}){
   V p=X*.103+a*.042,b=X*.094+V(0,sin(f+k),cos(f+k))*.19;
   rod(p,b,.027,.025,0xd6d9d9,"stahl");
  }
  V l=X*.114+a*.041;tube(l,l+X*.007,.0065,.0065,steel,6,"stahl");
 }
}
const float tail=1.997f;
struct Station{float z,w,y;};
const vector<Station> sill={
 {-2.054,.488,.651},{-2.043,.623,.661},{-1.991,.741,.693},{-1.886,.822,.72},
 {-1.664,.862,.773},{-1.29,.873,.821},{-.927,.864,.869},{-.59,.858,.889},
 {-.18,.863,.898},{.29,.866,.918},{.84,.878,.946},{1.31,.886,.968},
 {1.62,.873,.984},{1.795,.857,.977},{1.898,.813,.95},{1.967,.74,.898},{tail,.596,.833}
};
Station hull(float z){
 for(int i=1;i<sill.size();i++)if(z<=sill[i].z){
  auto a=sill[i-1],b=sill[i];float f=(z-a.z)/(b.z-a.z);
  return {z,a.w+(b.w-a.w)*f,a.y+(b.y-a.y)*f};
 }
 return sill.back();
}
float bottom(float z){
 float d=min(abs(z+1.269f),abs(z-1.211f));
 if(d<=.362f)return .321f+sqrt(.362f*.362f-d*d);
 return d<.384f?.321f-(d-.362f)*6.52f:.177f;
}
V door(float s,float y,float z,float offset=0){
 auto b=hull(z);float t=std::clamp((y-.177f)/(b.y-.177f),0.f,1.f);
 return {s*(b.w+.012*sin(t*pi)-.051*pow(1-t,4)+offset),y,z};
}
void sidequad(int s,V a,V b,V c,V d,C color,const string &m="base"){
 if(s<0)quad(a,b,c,d,color,m);else quad(b,a,d,c,color,m);
}
void bodywork(bool service,C paint){
 // Horizontale Stationen von Stoßfänger zu Stoßfänger mit ausgeschnittenen Radläufen
 vector<float> zs;
 for(auto k:sill)zs.push_back(k.z);
 for(float z:{-1.269f,1.211f}){
  for(int k=0;k<=20;k++)zs.push_back(z-.362f*cos(k*pi/20));
  zs.push_back(z-.384);zs.push_back(z+.384);
 }
 std::sort(zs.begin(),zs.end());
 for(int i=1;i<zs.size();i++){
  float z=zs[i-1],d=zs[i];auto u=hull(z),v=hull(d);
  for(int s:{-1,1}){
   auto p=[](int s,float z,float t){return door(s,bottom(z)+(hull(z).y-bottom(z))*t,z);};
   for(int j=0;j<3;j++){
    float a=j/3.f,b=(j+1)/3.f;
    sidequad(s,p(s,z,a),p(s,d,a),p(s,d,b),p(s,z,b),paint,"lack");
    auto& strip=(*mesh)["lack"].cols;
    for(int k=0;k<4;k++)strip[strip.size()-4+k]=paint*(.874f+.042f*(j+k/2));
   }
   V a=door(s,bottom(z),z,.004),b=door(s,bottom(d),d,.004);
   if(bottom(z)<=.18 && bottom(d)<=.18)rod(a-X*(s*.01),b-X*(s*.01),.104,.038,paint*.87,"lack");
   rod(a,b,.021,.021,paint,"lack");
   if(bottom(z)>.2||bottom(d)>.2)rod(a-X*(s*.013),b-X*(s*.013),.036,.022,0x262d30);
   // Kotflügel zu den Motorhaubenkanten
   V top=door(s,u.y,z),end=door(s,v.y,d);
   V in=V(s*(u.w-.113f),u.y+.049f,z),back=V(s*(v.w-.113f),v.y+.049f,d);
   sidequad(s,top,end,back,in,paint,"lack");
  }
  V a={u.w-.113f,u.y+.049f,z},b={v.w-.113f,v.y+.049f,d};
  quad(a,{-a.x,a.y,a.z},{-b.x,b.y,b.z},b,paint,"lack");
  if(service && z<-.93f){
   float w=.266f+(z+2.06f)*.418f,k=.266f+(min(d,-.93f)+2.06f)*.418f;
   quad({w,u.y+.059f,z},{-w,u.y+.059f,z},{-k,v.y+.059f,d},{k,v.y+.059f,d},petrol,"lack");
  }
 }
 for(int s:{-1,1}){
  // Dunkle Schweller, Radkästen, Zierleisten und Türen
  rod({s*.808,.174,-.91},{s*.808,.174,.854},.069,.058,iron);
  for(float z:{-1.269f,1.211f})tube({s*.56,.324,z},{s*.728,.324,z},.366,.366,0x151b21,24);
  if(service){
   float points[]={-1.829f,-1.72f,-1.62f,-1.565f,-1.513f,-1.397f,-1.293f,-1.167f,-1.043f,-.984f,-.912f,-.867f,-.824f,-.64f,-.17f,.29f,.756f,.894f,.968f,1.047f,1.167f,1.287f,1.382f,1.477f,1.58f,1.68f,1.768f};
   auto low=[](float z){
    float d=min(abs(z+1.269f),abs(z-1.211f));
    float ramp=.32f+.072f*(z+1.08f);
    if(z<-1.51f)ramp=.58f+(z+1.51f)*-.225f;
    if(z>1.49f)ramp=.618f+(z-1.49f)*.533f;
    if(d>.428f)return ramp;
    return max(.319f+sqrt(.428f*.428f-d*d),ramp);
   };
   for(int i=1;i<std::size(points);i++){
    float a=points[i-1],b=points[i],lo=low(a),hi=low(b);
    sidequad(s,door(s,lo,a,.018),door(s,hi,b,.018),door(s,hull(b).y-.025f,b,.018),door(s,hull(a).y-.025f,a,.018),petrol,"lack");
   }
   if(s==1)panel({.899,.629,-.317},-Z*.855,Y*.353,white,"logo");
   else panel({-.899,.629,-.317},Z*.855,Y*.353,white,"logo");
  }
  for(float z:{-.865f,.24f,1.206f}){
   float y=bottom(z)+.033f;
   for(int i=0;i<3;i++){
    float a=y+(hull(z).y-y)*i/3,b=y+(hull(z).y-y)*(i+1)/3;
    rod(door(s,a,z,.021),door(s,b,z,.021),.006,.006,0x333e44);
   }
  }
  for(float z:{.064f,1.013f}){
   V p=door(s,hull(z).y-.109f,z,.026);
   ball(p,{.018,.027,.079},0x192a34);
   rod(p-Z*.066+X*(s*.023),p+Z*.066+X*(s*.023),.027,.023,paint,"lack");
  }
  // Außenspiegel
  V foot=door(s,.908,-.727);
  rod(foot,foot+V(s*.131,.046,.05),.067,.046,coal);
  V m=foot+V(s*.152,.087,.033);
  ball(m,{.121,.064,.083},paint,12,6,"lack");
  ball(m+Z*.038-Y*.012,{.116,.061,.041},black);
  panel(m+Z*.079,X*.158,Y*.067,0x97b6c8,"fenster");
 }
 box({0,.255,-.016},{1.394,.213,3.669},0x232e36);
 for(int z:{-1,1}){
  auto p=z<0?hull(-2.054):hull(tail);
  V o=Z*p.z;
  panel(o+Y*((.177+p.y)/2),X*(p.w*z*2),Y*(p.y-.177),paint,"lack");
  panel(o+Y*(p.y+.019),X*(p.w*z*2-.016),Y*.062,paint,"lack");
 }
 if(service)quad({.445,.829,-1.747},{-.445,.829,-1.747},{-.445,.902,-1.254},{.445,.902,-1.254},white,"logo");
}
void roofline(C paint){
 // Dachholme, abgedunkelte Scheiben, C-Säule
 struct Cap{float z,w,y;};
 Cap top[]={{-1.018,.819,.91},{-.822,.787,1.038},{-.377,.696,1.346},{-.17,.672,1.428},{.203,.659,1.461},{.663,.667,1.466},{1.161,.688,1.454},{1.48,.711,1.409},{1.737,.791,1.193},{1.924,.768,.961}};
 auto a=[&](int i,float s){auto p=top[i];return V(p.w*s,p.y,p.z);};
 auto b=[&](int i,float s){float z=top[i].z;auto p=hull(z);return V(s*(p.w-.012),p.y+.026,z);};
 for(int s:{-1,1})for(int i=1;i<10;i++){
  V p=b(i-1,s),q=b(i,s),r=a(i,s),u=a(i-1,s);
  if(i<8){
   sidequad(s,p,q,r,u,0x3e6273,"autoglas");
   rod(p,q,.032,.037,black);rod(p-Y*.024,q-Y*.024,.028,.016,metal,"stahl");
  }else sidequad(s,p,q,r,u,paint,"lack");
  rod(u,r,.059,.046,paint,"lack");
  if(i==4||i==6||i==7)rod(q,r,i==4?.086:.039,i==4?.101:.065,i==7?paint:black);
  if(i==1||i==2||i==3)rod(u-Y*.021,r-Y*.021,.055,.051,paint,"lack");
 }
 for(int i=1;i<10;i++){
  bool window=i<=3||i>7;auto c=a(i-1,1),p=a(i,1);
  V u{0,c.y+.031,c.z},v{0,p.y+.031,p.z};
  auto m=window?"autoglas":"lack";C col=window?C(0x628395):paint;
  quad(c,u,v,p,col,m);quad(u,a(i-1,-1),a(i,-1),v,col,m);
 }
 for(int s:{-1,1}){
  rod({s*.67,1.423,1.368},{s*.699,1.419,1.623},.062,.042,paint,"lack");
  rod({s*.821,.883,-.999},{s*.83,.925,-1.014},.061,.035,black);
  rod({s*.614,.925,-.999},{s*.015,.929,-1.005},.016,.016,coal);
 }
 box({0,1.437,1.506},{1.417,.046,.195},paint,"lack");
 box({0,1.415,1.604},{.525,.033,.018},0xd22d2d);
 tube({0,1.474,1.125},{0,1.704,1.287},.021,.008,black,7);
 rod({-.394,1.057,1.872},{.255,1.047,1.89},.025,.024,iron);
}
