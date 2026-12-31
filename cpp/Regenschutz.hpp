#pragma once
#include "Geometrie.hpp"
// Regenschutz in Dezimetern über dem Viertelmeter-Raster des Lichtplans.
// Nur dauerhaft platzierte Baukörper und Überdachungen erfassen.
namespace Regenschutz {
constexpr int N=2048;
int lo(float p,int origin){return std::clamp(int(ceil((p+origin)*4.f-.5001f)),0,N);}
float coord(int u,int origin){return (u+.5f)*.25f-origin;}
void project(vector<uint8_t>& out,V a,V b,V c){
 if(max(a.y,max(b.y,c.y))<2.1f)return;
 V u=b-a,v=c-a;
 float area=u.x*v.z-u.z*v.x;
 if(abs(area)<.014f)return;
 float inv=1.f/area;
 int i0=lo(min(a.x,min(b.x,c.x)),256),i1=lo(max(a.x,max(b.x,c.x)),256);
 int j0=lo(min(a.z,min(b.z,c.z)),231),j1=lo(max(a.z,max(b.z,c.z)),231);
 for(int j=j0;j<j1;j++)for(int i=i0;i<i1;i++){
  float x=coord(i,256)-a.x,z=coord(j,231)-a.z;
  float s=(x*v.z-z*v.x)*inv,t=(z*u.x-x*u.z)*inv;
  if(s<-.00001f||t<-.00001f||s+t>1.00001f)continue;
  float y=a.y+s*u.y+t*v.y;
  if(y<2.1f)continue;
  auto& at=out[j*N+i];
  at=max(at,uint8_t(min(255,int(10.f*y+.5f))));
 }
}
vector<uint8_t> bake(){
 vector<uint8_t> plan(size_t(N)*N,0);
 for(const auto& [id,obj]:scene){
  if(id!="botschaft"&&id!="dienst"&&id!="strasse"&&id!="foyer"&&
     id[0]!='Q'&&id[0]!='B'&&id[0]!='H'&&id[0]!='R')continue;
  for(const auto& [kind,m]:obj){
   if(kind=="schein"||kind=="lichtkegel"||kind=="licht"||kind=="shade")continue;
   auto& f=m.indices;
   for(size_t n=0;n+2<f.size();n+=3)
    project(plan,m.verts[f[n]],m.verts[f[n+1]],m.verts[f[n+2]]);
  }
 }
 // Eine schmale Fuge zwischen Dachfeldern ist kein Schacht ins Innere.
 auto joined=plan;
 int count=0;
 for(int y=1;y<N-1;y++)for(int x=1;x<N-1;x++){
  int n=y*N+x;
  if(!plan[n]){
   auto across=min(plan[n-1],plan[n+1]),along=min(plan[n-N],plan[n+N]);
   if(along&&across)joined[n]=min(along,across);
  }
  count+=joined[n]>0;
 }
 std::ofstream file("art/regenschutz.nord",std::ios::binary);
 arrayOut(file,joined);
 if(!file||count<100000||count>3500000)throw std::runtime_error("Dachkarte fehlt");
 std::cout<<"Regenschutz "<<count<<" bedeckte Zellen\n";
 return joined;
}
}
