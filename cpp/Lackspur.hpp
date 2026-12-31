#pragma once
#include "FastNoiseLite.h"
// Ausrisse im Klarlack. Rot gibt tiefe Riefen an, Grün den Abrieb,
// Blau den Bruch einer Streuscheibe. Ein Meter entspricht 1024 Texeln.
namespace Lackspur {
void bake(){
 constexpr int W=1024,H=512;
 vector<float> cuts(W*H),cracks(W*H);
 std::mt19937 engine(4430381);
 auto rnd=[&](float lo,float hi){return lo+(hi-lo)*float(engine())/float(engine.max());};
 auto segment=[](vector<float>& layer,float x0,float y0,float x1,float y1,float strength,float thick){
  float u=x1-x0,v=y1-y0,len=max(.001f,u*u+v*v);
  int ylo=max(0,int(floor(min(y0,y1)-thick-1)));
  int yhi=min(H-1,int(ceil(max(y0,y1)+thick+1)));
  int xlo=max(0,int(floor(min(x0,x1)-thick-1)));
  int xhi=min(W-1,int(ceil(max(x0,x1)+thick+1)));
  for(int y=ylo;y<=yhi;y++)for(int x=xlo;x<=xhi;x++){
   float t=clamp(((x-x0)*u+(y-y0)*v)/len,0.f,1.f);
   float a=x-x0-t*u,b=y-y0-t*v;
   float coverage=clamp(thick+.57f-sqrt(a*a+b*b),0.f,1.f);
   auto& value=layer[y*W+x];
   value=max(value,strength*coverage);
  }
 };
 for(int i=0;i<630;i++){
  float x=rnd(-180.f,1020.f),y=rnd(0.f,H);
  float thick=powf(rnd(0,1),2.7f)*1.79f+.37f;
  float velocity=rnd(-.045f,.048f),grain=rnd(.29f,.95f);
  int count=int(rnd(3,17));
  for(int j=0;j<count;j++){
   float a=x+rnd(2,31),b=y+velocity*(a-x)+rnd(-.61f,.52f);
   float weight=grain*rnd(.51f,1.08f)*min(1.f,.382f*min(j+1,count-j));
   if(rnd(0,1)>.069f)segment(cuts,x,y,a,b,weight,thick*rnd(.59f,1.13f));
   x=a;y=b;
  }
 }
 for(int j=0;j<20;j++){
  float x=512,y=256;
  float phi=(j+rnd(-.22f,.22f))*float(tau/20.);
  float a=phi;
  for(int i=0;i<15;i++){
   float dist=rnd(3,25);
   float xx=x+dist*cosf(a),yy=y+dist*sinf(a);
   float strength=rnd(.65f,.975f);
   segment(cracks,x,y,xx,yy,strength,i>2?.614f:1.04f);
   if(rnd(0,1)<.47f){
    float angle=a+(rnd(0,1)<.5f?-1.f:1.f)*rnd(.64f,1.49f);
    segment(cracks,xx,yy,xx+cosf(angle)*dist*.77f,yy+sinf(angle)*dist*.77f,strength*.76f,.427f);
   }
   a=phi+rnd(-.409f,.409f);
   x=xx;y=yy;
  }
 }
 FastNoiseLite fibres(1169);
 fibres.SetFrequency(1.f);
 fibres.SetNoiseType(FastNoiseLite::NoiseType_OpenSimplex2);
 auto sample=[&](float u,float v){return fibres.GetNoise(u,v);};
 Canvas image(W,H);
 BitmapData lock{};
 Rect rect(0,0,W,H);
 if(image.b.LockBits(&rect,ImageLockModeWrite,PixelFormat32bppARGB,&lock)!=Ok)throw runtime_error("Lackbild");
 auto byte=[](float v){return uint8_t(255*clamp(v,0.f,1.f)+.5f);};
 for(int y=0;y<H;y++){
  auto row=(uint8_t*)lock.Scan0+y*lock.Stride;
  for(int x=0;x<W;x++){
   float stain=sample(x*.0092f,y*.064f)*.38f+sample(x*.019f,y*.469f)*.27f;
   float chips=sample(x*.124f,y*.214f)*.22f+rnd(-.12f,.12f);
   float dust=sample(x*.004f,y*.015f);
   float edge=min(min(x,W-1-x),min(y,H-1-y))/23.f;
   float mask=clamp(edge,0.f,1.f);
   row[x*4+0]=byte(cracks[W*y+x]*mask);
   row[x*4+1]=byte(mask*(.392f+stain+.219f*dust+chips));
   row[x*4+2]=byte(mask*(cuts[W*y+x]+max(.0f,stain+chips-.361f)*1.82f));
   row[x*4+3]=255;
  }
 }
 image.b.UnlockBits(&lock);
 image.save(L"lackspuren");
}
}
