#pragma once
#include "Geometrie.hpp"
#include "Belag.hpp"
#include "Lichtplan.hpp"
#include "Regenschutz.hpp"
// Radauflage aus den fertigen Straßenflächen. 12,5 cm pro Zelle und
// ein Millimeter pro Höhenstufe. Farbmarkierungen tragen keine Last.
namespace Fahrgrund {
constexpr int N=4096,R=8,X0=256,Z0=231;
constexpr int bias=128;
int start(float x,int origin){return std::clamp(int(ceil((x+origin)*R-.5f)),0,N);}
float world(int i,int origin){return (i+.5f)/R-origin;}
void raster(vector<uint8_t>& base,const Surface& s,bool deckel){
 // Alle Bodenplatten und Schachtabdeckungen sind achsenparallele Vierecke.
 for(size_t j=0;j+3<s.verts.size();j+=4){
  const auto& p=s.verts[j];
  if(s.norms[j].y<.94f||p.y<-.073f||p.y>.049f)continue;
  const auto& q=s.verts[j+2];
  if(abs(p.y-q.y)>.0005f)continue;
  int i0=start(min(p.x,q.x),X0),i1=start(max(p.x,q.x),X0);
  int j0=start(min(p.z,q.z),Z0),j1=start(max(p.z,q.z),Z0);
  float x=.5f*(p.x+q.x),z=.5f*(p.z+q.z);
  auto height=uint8_t(bias+int(round(1000.f*p.y)));
  for(int v=j0;v<j1;v++)for(int u=i0;u<i1;u++){
   if(deckel){
    float dx=world(u,X0)-x,dz=world(v,Z0)-z;
    if(dx*dx+dz*dz>.337f*.337f)continue;
   }
   auto& cell=base[v*N+u];
   cell=max(cell,height);
  }
 }
}
void bake(){
 vector<uint8_t> base(size_t(N)*N,0);
 for(const auto& [id,model]:scene){
  for(const auto& [mat,s]:model){
   if(mat=="asphalt"||mat=="schacht"||mat=="rost"||mat=="pflaster"||mat=="mosaik"||
      mat=="plattenweg"||mat=="rasen")raster(base,s,mat=="schacht");
  }
 }
 // Hofplatten, Torwache und Empfang sind nicht durchgängig mit
 // "pflaster" belegt. Für Kamera, Schuhe und Räder zählt die Oberseite.
 for(auto [p,w,d]:flooring){
  if(p.y<-.073f||p.y>.049f)continue;
  auto h=uint8_t(bias+int(round(1000.f*p.y)));
  int x0=start(p.x-w*.5f,X0),x1=start(p.x+w*.5f,X0);
  int z0=start(p.z-d*.5f,Z0),z1=start(p.z+d*.5f,Z0);
  for(int z=z0;z<z1;z++)for(int x=x0;x<x1;x++)base[z*N+x]=max(base[z*N+x],h);
 }
 // Dieselben Senken, in denen sich Regenwasser sammelt. Das Profil
 // mittelt die Höhen über die Aufstandsfläche eines Reifens.
 using namespace Belag;
 vector<Detail> input(size_t(Belag::size)*Belag::size);
 std::ifstream file("art/abrieb.nord",std::ios::binary);
 if(!file.read((char*)input.data(),input.size()*sizeof(Detail)))throw std::runtime_error("Fahrgrund ohne Abriebkarte");
 constexpr int cells=R*16;
 int patch[cells][cells];
 for(int z=0;z<cells;z++)for(int x=0;x<cells;x++){
  float drop=0;
  for(int dz=0;dz<8;dz++)for(int dx=0;dx<8;dx++){
   const auto& s=input[(z*8+dz)*Belag::size+x*8+dx];
   drop+=(128.f-s.senke)*.051f+(128.f-s.staub)*.013f-.014f*s.riss;
  }
  patch[z][x]=std::clamp(int(round(drop/64.f)),-6,5);
 }
 // Dieselbe Wasserverteilung wie in Wasserfilm.gdshaderinc, über einen
 // Reifenaufstand gemittelt. Die Lichtkarte zeichnet die trockeneren
 // Rollspuren. Deren Einfluss in 16 Stufen für eine 16-m-Kachel auswerten.
 constexpr int filmN=Lichtplan::N,repeat=16*filmN/512;
 static_assert(filmN*2==N&&Belag::size==repeat*16);
 if(Lichtplan::tile.size()!=size_t(filmN)*filmN)throw std::runtime_error("Lichtkarte fehlt");
 vector<std::array<uint8_t,16>> puddles(repeat*repeat);
 for(int z=0;z<repeat;z++)for(int x=0;x<repeat;x++){
  for(int wear=0;wear<16;wear++){
   float depth=0;
   for(int dz=0;dz<16;dz++)for(int dx=0;dx<16;dx++){
    auto p=input[(z*16+dz)*Belag::size+x*16+dx];
    float depression=(p.senke-.34f*p.riss)/255.f-.065f*wear/15.f;
    depth+=Belag::smooth((depression-.499f)/.186f);
   }
   puddles[z*repeat+x][wear]=Belag::b(depth/256.f);
  }
 }
 static_assert(Regenschutz::N==filmN);
 auto roof=Regenschutz::bake();
 vector<uint8_t> water(size_t(filmN)*filmN);
 for(int z=0;z<filmN;z++)for(int x=0;x<filmN;x++){
  int index=z*filmN+x;
  int row=(z+repeat-(Z0*4)%repeat)%repeat;
  auto mask=(Lichtplan::tile[index].wear+8)/17;
  auto pool=puddles[row*repeat+x%repeat][mask];
  int covered=0;
  for(int j=0;j<2;j++)for(int i=0;i<2;i++){
   auto h=base[(2*z+j)*N+2*x+i];
   covered+=(h>=bias-29&&h<=bias-14);
  }
  water[index]=roof[index]?0:uint8_t((covered*pool+2)/4);
 }
 std::ofstream waterfile("art/wasserfilm.nord",std::ios::binary);
 arrayOut(waterfile,water);
 if(!waterfile)throw std::runtime_error("Wasserverteilung fehlt");
 size_t asphalt=0;
 for(int z=0;z<N;z++)for(int x=0;x<N;x++){
  auto& value=base[z*N+x];
  if(value==0)value=bias;
  if(value>=bias-29&&value<=bias-14){
   value+=patch[(z+cells-Z0*R%cells)%cells][x%cells];
   ++asphalt;
  }
 }
 if(asphalt<2000000)throw std::runtime_error("Straßenraster ist unvollständig");
 std::ofstream out("art/fahrgrund.nord",std::ios::binary);
 arrayOut(out,base);
 if(!out)throw std::runtime_error("Höhenraster fehlt");
 std::cout<<"Fahrgrund "<<asphalt<<" Asphaltzellen\n";
}
}
