#pragma once
#include "Lichtplan.hpp"
// Beleuchtungsstärke in Bodennähe durch die rechteckigen Fensterflächen.
// Pro Zelle zwei Summen für warmes und neutrales Licht. Die Geometrie ist
// zugleich die Quelle der Lichtfelder. Eine versetzte Fassade zieht sie mit.
namespace Auslagen {
using Lichtplan::N;
struct Flux{float warm=.0f,cool=.0f;};
struct ColorPair{uint8_t hot,cold;};
static_assert(sizeof(ColorPair)==2);
void build(){
 vector<Flux> data(size_t(N)*N);
 int panes=0;
 auto light=[&](V p,V normal,float width,float height,int id,float amount){
  ++panes;
  float color[]={.06,.22,.52,.953,.33,.495,.645,.084};
  float cold=color[id%8],hot=1.f-cold;
  constexpr int nx=6,ny=5;
  float factor=amount*width*height/(nx*ny*pi);
  Lichtplan::rect(p.x,p.z,9.3f,9.3f,[&](Lichtplan::Pixel& original,float dx,float dz){
   float z=normal.x*dx+normal.z*dz;
   if(z<=.0f||z>7.9f)return;
   float x=normal.z*dx-normal.x*dz;
   if(abs(x)>width*.5f+6.6f)return;
   // Zwei Kosinusfaktoren und Abnahme mit dem Quadrat des Abstands.
   float sum=.0f;
   for(int a=0;a<nx;a++){
    float u=x+((a+.5f)/nx-.5f)*width;
    float base=u*u+z*z+.031f;
    for(int b=0;b<ny;b++){
     float y=p.y+((b+.5f)/ny-.5f)*height;
     float r2=base+y*y;
     sum+=y/(r2*r2);
    }
   }
   float fade=Lichtplan::sat((8.f-sqrt(x*x+z*z))*.354f);
   float cutoff=Lichtplan::sat((z-.042f)*3.34f);
   float value=z*sum*factor*fade*cutoff;
   auto& f=data[&original-Lichtplan::tile.data()];
   f.warm+=hot*value;f.cool+=cold*value;
  });
 };
 for(auto& [key,model]:scene){
  for(const char* type:{"glasbuero","altglas"}){
   auto found=model.find(type);
   if(found==model.end())continue;
   auto& surface=found->second;
   for(size_t a=0;a+3<surface.verts.size();a+=4){
    int room=int(surface.cols[a].a*255+.5f);
    if(room>=32)room-=32;
    if(room>=16)continue;
    auto p=(surface.verts[a]+surface.verts[a+2])*.5;
    float w=(surface.verts[a+1]-surface.verts[a]).length();
    float h=(surface.verts[a+3]-surface.verts[a]).length();
    float random=surface.cols[a].b;
    light(p,surface.norms[a],w*.946f,h*.927f,room,(.834f+random*.22f)*1.927f);
   }
  }
 }
 if(panes<120||panes>1800)throw std::runtime_error("Schaufenster fehlen");
 std::cout<<panes<<" Lichtfelder aus den Schaufenstern\n";
 vector<ColorPair> result;
 result.reserve(data.size());
 for(auto& a:data)result.push_back({Lichtplan::byte(sqrt(a.warm)),Lichtplan::byte(sqrt(a.cool))});
 std::ofstream out("art/auslagen.nord",std::ios::binary);
 arrayOut(out,result);
 if(!out)throw std::runtime_error("Lichtfeld fehlt");
}
}
