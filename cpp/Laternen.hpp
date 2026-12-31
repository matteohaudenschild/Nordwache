#pragma once
#include "Geometrie.hpp"
// Nur Leuchten, die ein Vier-Meter-Feld tatsächlich erreichen, werden in
// diesem Feld ausgewertet. Jede Lichtquelle hat überall denselben Mittelpunkt.
// So bleibt die spiegelnde Bahn beim Überqueren der Feldgrenzen durchgängig.
namespace Laternen{
constexpr int side=128;
constexpr float radius=13.625f;
struct Emitter{float x,y,z,power;};
static_assert(sizeof(Emitter)==16);
inline vector<Emitter> heads;
void add(V pos,float power=1.f){
 heads.push_back({pos.x,pos.y,pos.z,power});
}
void bake(){
 vector<Emitter> space(side*side);
 int maximum=0;
 for(int row=0;row<side;row++)for(int col=0;col<side;col++){
  const float x=col*4.f-254.f,z=row*4.f-229.f;
  const size_t start=space.size();
  for(auto a:heads){
   const float dx=max(0.f,abs(a.x-x)-2.f),dz=max(0.f,abs(a.z-z)-2.f);
   if(dx*dx+dz*dz<radius*radius+.0001f)space.push_back(a);
  }
  int count=int(space.size()-start);
  maximum=max(maximum,count);
  space[row*side+col]={float(start),float(count),0,0};
 }
 std::cout<<"Strassenlicht: "<<heads.size()<<" Lichtquellen, "<<space.size()-side*side
          <<" Verweise, maximal "<<maximum<<" je Feld\n";
 if(maximum>32 || space.size()>128*1024)throw std::runtime_error("Lichtfeld zu gross");
 space.resize((space.size()+side-1)/side*side);
 std::ofstream out("art/laternen.nord",std::ios::binary);
 arrayOut(out,space);
 if(!out)throw std::runtime_error("Lichtfeld fehlt");
}
}
