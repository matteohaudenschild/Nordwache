#pragma once
// Wiederholbare Tropfen und Profilabrieb. Die Richtung der Wölbung liegt
// in Rot/Grün, die Maske in Blau. Die Kamera kann dicht ans Blech gehen.
namespace NasseStrasse {
int channel(float c){return clamp(int(c+.5f),0,255);}
// Acht Profilblöcke pro Kachel, acht Kacheln pro Umdrehung. Die vier
// Längsrillen liegen an denselben X-Werten wie die Ringe im Blender-Netz.
void tread(){
 constexpr int W=512,H=768;
 vector<float> relief(W*H),shade(W*H);
 auto ramp=[](float v){v=clamp(v,0.f,1.f);return v*v*(3.f-2.f*v);};
 auto repeat=[](float t){return t-floorf(t);};
 auto wave=[](float t){return sinf(float(tau)*t);};
 auto line=[&](float t,float wide,float fade){
  return ramp((wide+.5f*fade-abs(repeat(t+.5f)-.5f))/fade);
 };
 mt19937 gen(7825);
 auto grit=[&](){return float(gen())/float(gen.max())-.5f;};
 for(int j=0;j<H;j++)for(int i=0;i<W;i++){
  float x=2.f*(i+.5f)/W-1.f,u=abs(x),v=(j+.5f)/H;
  float y=v*8.f+.064f*wave(v*3)+.037f*wave(v*5+.414f);
  float row=u<.204f?x*2.36f:u<.558f?(u-.204f)*2.825f:(u-.558f)*3.155f;
  float along=y+(x>.0f?.187f:.627f);
  float wide,narrow;
  if(u>.558f){
   // Versetzte Schultern mit einem offenen Ablauf und zwei Einschnitten.
   float a=along+.248f*row+.077f*wave(.69f*row);
   wide=line(a,.064f+.024f*row,.071f)*ramp((1.257f-row)*6.31f);
   float zig=a+.024f*wave(4.31f*row);
   narrow=max(line(zig-.293f,.015f,.026f),line(zig-.596f,.024f,.03f))*ramp((.935f-row)*19.f);
  }else if(u>.204f){
   float a=along+.433f-.282f*row+.053f*wave(row);
   wide=line(a,.048f,.069f)*ramp((row-.068f)*9.f);
   narrow=line(2.f*a+.36f+.038f*wave(row*3.f),.035f,.055f);
  }else{
   float a=y+row*.846f+.02f*wave(row*3.f);
   wide=line(a,.035f,.045f)*ramp((u-.021f)*26.f);
   narrow=line(a+.497f+.044f*wave(row*3.13f),.019f,.027f);
  }
  float main=ramp((.046f-min(abs(u-.204f),abs(u-.558f)))*48.f);
  float cut=max(wide,.462f*narrow);
  float dirt=.048f*grit()+.009f*wave(i*3.12f+.079f*wave(y));
  relief[j*W+i]=(.5f-cut)*2.893f+.19f*grit();
  shade[j*W+i]=clamp((.913f+dirt-.746f*cut)*(1.f-.753f*main),.053f,.986f);
 }
 auto at=[&](int i,int j){return relief[((j+H)%H)*W+clamp(i,0,W-1)];};
 vector<unsigned> pixels(W*H);
 for(int j=0;j<H;j++)for(int i=0;i<W;i++){
  float dx=(at(i-1,j)-at(i+1,j))*.901f;
  float dy=at(i,j-1)-at(i,j+1);
  float inv=119.f/sqrtf(dx*dx+dy*dy+1.f);
  pixels[j*W+i]=0xff000000|(channel(127.5f+inv*dx)<<16)|
       (channel(127.5f+inv*dy)<<8)|channel(255.f*shade[j*W+i]);
 }
 studioRelief(L"Werkstatt/ProfilGL.png",W,H,pixels);
 Bitmap b(W,H,4*W,PixelFormat32bppARGB,(BYTE*)pixels.data());
 if(b.Save(L"art/laufflaeche.png",&png,nullptr)!=Ok)throw runtime_error("Profil erzeugen");
}

void maps(){
 tread();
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
