#pragma once
#include "FastNoiseLite.h"
#include "Geometrie.hpp"
// Periodische Detailkarte über 16 m. Mikrorelief, offene Fugen, Abrieb und
// flache Senken teilen die vier Kanäle. Keine prozedurale Berechnung pro Bild.
namespace Belag {
struct Detail {uint8_t staub,riss,senke,kies;};
static_assert(sizeof(Detail)==4);
constexpr int size=1024;
float mix(float a,float b,float f){return a+(b-a)*f;}
float sat(float v){return std::clamp(v,0.f,1.f);}
float smooth(float v){float s=sat(v);return s*s*(3.f-2.f*s);}
uint8_t b(float v){return uint8_t(sat(v)*255+.5);}
void bake(){
 FastNoiseLite noise(7411),grains(846),cell(519),warp(2019);
 noise.SetNoiseType(FastNoiseLite::NoiseType_OpenSimplex2);
 noise.SetFractalType(FastNoiseLite::FractalType_FBm);
 noise.SetFractalOctaves(5);
 noise.SetFrequency(.38f);
 grains.SetNoiseType(FastNoiseLite::NoiseType_ValueCubic);
 grains.SetFrequency(29.f);
 cell.SetNoiseType(FastNoiseLite::NoiseType_Cellular);
 cell.SetCellularDistanceFunction(FastNoiseLite::CellularDistanceFunction_Euclidean);
 cell.SetCellularReturnType(FastNoiseLite::CellularReturnType_Distance2Sub);
 cell.SetFrequency(1.115f);
 warp.SetNoiseType(FastNoiseLite::NoiseType_Perlin);
 warp.SetFrequency(4.41f);
 vector<Detail> map(size_t(size)*size);
 for(int j=0;j<size;j++)for(int i=0;i<size;i++){
  float u=(i+.5f)*16/size,v=(j+.5f)*16/size;
  float xw=smooth((u-13.f)/3.f),zw=smooth((v-13.f)/3.f);
  auto tile=[&](auto fn){
   float a=fn(u,v),b=xw>0?fn(u-16,v):a;
   if(zw==0)return mix(a,b,xw);
   float c=fn(u,v-16),d=xw>0?fn(u-16,v-16):c;
   return mix(mix(a,b,xw),mix(c,d,xw),zw);
  };
  float grain=tile([&](float x,float z){return grains.GetNoise(x,z);});
  float rough=tile([&](float x,float z){return noise.GetNoise(x*4.27f,z*4.27f);});
  float patch=tile([&](float x,float z){return noise.GetNoise(x,z);});
  float low=tile([&](float x,float z){return noise.GetNoise(x*.63f+37.73f,z*.63f);});
  float joint=tile([&](float x,float z){
    float d=cell.GetNoise(x+warp.GetNoise(x,z)*.066f,z+warp.GetNoise(z,x)*.073f)+1.f;
    return 1.f-smooth(d*36.f);
  });
  float crack=joint*smooth((low+.15f*rough-.07f)*6.f)*(.71f+grain*.36f);
  map[size*j+i]={b(.51f+.45f*rough+.52f*patch+.31f*grain),b(crack),b(.498f+.594f*low+.327f*patch+.173f*rough),b(.48f+1.16f*grain+.275f*rough)};
 }
 std::ofstream out("art/abrieb.nord",std::ios::binary);
 arrayOut(out,map);
 if(!out)throw std::runtime_error("Detailkarte fehlt");
}
}
