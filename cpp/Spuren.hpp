#pragma once
// Wiederholbare Tropfen und Profilabrieb. Die Richtung der Wölbung liegt
// in Rot/Grün, die Maske in Blau. Die Kamera kann dicht ans Blech gehen.
namespace NasseStrasse {
int channel(float c){return clamp(int(c+.5f),0,255);}
void maps(){
 mt19937 rand(37635);
 auto unit=[&](){return float(rand())/float(rand.max());};
 auto square=[](float x){return x*x;};
 auto ramp=[](float x){x=clamp(x,.0f,1.f);return x*x*(3.f-2.f*x);};
 constexpr int N=512;
 vector<float> height(N*N,0);
 for(int i=0;i<4615;++i){
  float x=N*unit(),y=N*unit(),radius=.547f+square(square(unit()))*3.57f;
  float yr=radius*(.866f+unit()*.55f);
  for(int j=int(y-yr-1);j<=int(y+yr+1);j++)for(int k=int(x-radius-1);k<=int(x+radius+1);k++){
   float dx=(k-x)/radius,dy=(j-y)/yr;
   float h=1.f-dx*dx-dy*dy;
   if(h<=0)continue;
   float &v=height[((j+N)%N)*N+(k+N)%N];
   v=max(v,radius*sqrt(h)*.658f);
  }
 }
 vector<unsigned> wet(N*N);
 auto at=[&](int i,int j){return height[((j+N)%N)*N+(i+N)%N];};
 for(int j=0;j<N;++j)for(int i=0;i<N;++i){
  float x=at(i-1,j)-at(i+1,j),y=at(i,j-1)-at(i,j+1);
  float s=121.f/sqrt(x*x+y*y+.651f);
  auto r=channel(128.f+s*x),g=channel(128.f+s*y),b=channel(249.f*ramp(2.f*at(i,j)));
  wet[j*N+i]=0xff000000|(r<<16)|(g<<8)|b;
 }
 Bitmap coat(N,N,N*4,PixelFormat32bppARGB,(BYTE*)wet.data());
 if(coat.Save(L"art/tau.png",&png,nullptr)!=Ok)throw runtime_error("Tropfen erzeugen");
 constexpr int W=128,H=256;
 vector<unsigned> mark(W*H);
 for(int y=0;y<H;y++)for(int x=0;x<W;x++){
  float u=(x+.5f)/W,v=(y+.5f)/H;
  float s=fabs(u-.5f)*2.f;
  float phase=s*.58f+v*6.f;
  float depth=.962f-.45f*ramp((sin(phase*tau)-.83f)*6.f);
  for(float z:{.178f,.541f,.866f})depth*=1.f-.951f*ramp((.042f-abs(s-z))*52.f);
  float wear=(.5f+.5f*unit())*ramp((1.f-s+unit()*.062f)*9.f);
  float v1=channel(252.f*depth*wear*(.864f+.233f*sin(x*3.65f)));
  float dust=channel(221.f*wear*(.81f+.166f*cos(x*1.98f)));
  float fog=channel(253.f*square(max(0.f,1.f-s*s-4.f*square(v-.5f)))*(.887f+.113f*unit()));
  mark[y*W+x]=0xff000000|(int(v1)<<16)|(int(dust)<<8)|int(fog);
 }
 Bitmap rubber(W,H,W*4,PixelFormat32bppARGB,(BYTE*)mark.data());
 if(rubber.Save(L"art/spur.png",&png,nullptr)!=Ok)throw runtime_error("Spuren erzeugen");
}
}
