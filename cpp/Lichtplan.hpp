#pragma once
#include "Viertel.hpp"
// Vier Kanäle in einem gemeinsamen Stadtplan. 25 cm pro Punkt reichen für
// weiche Schatten. Hochfrequente Details kommen aus den Materialscans.
namespace Lichtplan {
constexpr int N=2048;
struct Pixel{uint8_t ao=255,lamp=0,wear=0,shade=0;};
static_assert(sizeof(Pixel)==4);
vector<Pixel> tile;
float pos(int coord){return (coord+.5f)*.25f-256.f;}
int index(float coord){return std::clamp(int(4*(coord+256)),0,N-1);}
float sat(float v){return std::clamp(v,0.f,1.f);}
uint8_t byte(float v){return uint8_t(sat(v)*255+.5);}
template<class Fn>void rect(float x,float z,float w,float d,Fn fn){
 int left=index(x-w),right=index(x+w);
 int first=index(z-d-25),last=index(z+d-25);
 for(int j=first;j<=last;j++){
  float b=pos(j)+25-z;
  for(int i=left;i<=right;i++)fn(tile[j*N+i],pos(i)-x,b);
 }
}
void ao(Rect r){
 float w=.5f*r.w,d=.5f*r.d;
 float small=min(w,d),large=max(w,d);
 bool house=small>3.32f&&r.top>6;
 float radius=house?9.f:std::clamp((w+d)*.72f,.322f,2.4f);
 float strength=house?.444f:(large<.44?.275f:.368f);
 rect(r.x,r.z,w+radius,d+radius,[&](Pixel &p,float x,float z){
  float dx=max(0.f,abs(x)-w),dz=max(0.f,abs(z)-d);
  float q=r.radius>0.f?max(0.f,sqrt(x*x+z*z)-r.radius):sqrt(dx*dx+dz*dz);
  float a=sat(1.f-q/radius),b=sat(1.f-q*1.52f);
  p.ao=min(p.ao,byte(1.f-strength*(.65f*a*a+.35f*b*b)));
 });
 if(house){
  // Breiter Halbschatten für weit entfernte Häuser.
  float len=min(19.f,r.top);
  rect(r.x+len*.404f,r.z-len*.21f,w+len*.42f+2.25f,d+len*.225f+2.25f,[&](Pixel &p,float x,float z){
   float outside=max(max(abs(x)-w-len*.414f,abs(z)-d-len*.215f),abs(.453f*x+.891f*z)-.453f*w-.891f*d);
   if(r.radius>0.f){
    float t=std::clamp((x*.404f-z*.21f)/(.404f*.404f+.21f*.21f),-len,len);
    float ax=x-t*.404f,az=z+t*.21f;
    outside=sqrt(ax*ax+az*az)-r.radius;
   }
   p.shade=max(p.shade,byte(.705f*sat(.5f-outside*.244f)));
  });
 }
}
void lamp(V o,float size=8.536f){
 rect(o.x,o.z,size,size,[&](Pixel& p,float x,float z){
  float f=sat(1.f-(x*x+z*z)/(size*size));
  p.lamp=byte(p.lamp/255.f+f*f*f*.742f);
 });
}
void crown(V o,float size){
 rect(o.x,o.z,size,size,[&](Pixel &p,float x,float z){
  float f=sat(1.f-(x*x+z*z)/(size*size));
  p.ao=min(p.ao,byte(1.f-.243f*f*f));
 });
 rect(o.x+4.18f,o.z-2.1f,size*.784f,size*.78f,[&](Pixel &p,float x,float z){
  float f=sat(1.f-1.6f*(x*x+z*z)/(size*size));
  p.shade=max(p.shade,byte(.68f*f));
 });
}
void road(float cx,float cz,bool horizontal){
 rect(cx,cz,horizontal?231.f:6.f,horizontal?6.f:230.f,[&](Pixel &p,float x,float z){
  float dist=abs(horizontal?z:x);
  float lane=abs(abs(dist-1.805f)-.765f),edge=abs(dist-5.837f);
  float wear=sat(1.f-lane*1.74f);
  p.wear=max(p.wear,byte(.87f*wear*wear+sat(1.f-edge*1.244f)));
 });
}
void build(){
 tile.resize(size_t(N)*N);
 for(auto &r:bounds)ao(r);
 for(auto &[key,group]:copies)for(auto &a:group){
  if(key=="baum"||key=="linde")crown(a.pos,5.276f*a.scl.y);
  if(key=="laterne")Laternen::add(a.pos+Z.yaw(a.angle)*1.993f+Y*6.355f,.955f);
 }
 for(auto &a:Laternen::heads)lamp({a.x,0.f,a.z},a.y>6.2f?8.536f:7.96f);
 lamp({7,.052,2.28},6.99f);
 lamp({17.74,.055,12.22},6.99f);
 Laternen::bake();
 for(float x:Berlin::cols)road(x,25,false);
 for(float z:Berlin::rows)road(0,z,true);
 std::ofstream out("art/licht.nord",std::ios::binary);
 arrayOut(out,tile);
 if(!out)throw std::runtime_error("Lichtplan fehlt");
}
}
