#pragma once
// Materialdaten der Cockpitscheiben. Kein Farbraumwechsel beim Einlesen.
// Die Wischer fahren mit denselben Armen und Winkeln wie in Bewegung.gd.
namespace Scheibenfilm {
int channel(float u){return clamp(int(255.f*u+.5f),0,255);}
float step(float t){t=clamp(t,.0f,1.f);return t*t*(3.f-2.f*t);}
float sq(float t){return t*t;}
float pos(float u){return u-floorf(u);}
void store(const wchar_t* name,vector<unsigned>& pixels,int w,int h){
 Bitmap b(w,h,w*4,PixelFormat32bppARGB,reinterpret_cast<BYTE*>(pixels.data()));
 if(b.Save(name,&png,nullptr)!=Ok)throw runtime_error("Glastextur");
}
void wischfeld(){
 // R und G sind die Hinwegzeiten der Gummilippen. Ihre jeweilige
 // Rückfahrt hat die Phase 1-t. Beide arbeiten unabhängig voneinander.
 // B speichert die Schlieren und den letzten, etwas dickeren Wischrand.
 constexpr int W=1536,H=944;
 vector<unsigned> field(W*H);
 for(int j=0;j<H;j++)for(int i=0;i<W;i++){
  float x=((i+.5f)/W-.5f)*1.632f, y=(j+.5f)/H*.991f;
  float residue=.0f;
  auto pass=[&](float a){
   float r=hypotf(a,y);
   if(r<.04f)return 255;
   float len=sqrtf(max(.0f,sq(r)-sq(.044f)));
   if(len<.079f||len>.681f)return 255;
   float phi=atan2f(y,a)-asinf(.044f/r)-.021f;
   if(phi<.0f||phi>1.515f)return 255;
   float t=acosf(clamp(1.f-2.f*phi/1.515f,-1.f,1.f))/float(tau);
   float wiggle=.039f*sinf(r*174.f)+.02f*sinf(r*85.f)+.0001f*sinf(phi*2.7f);
   float mark=fabsf(pos(134.7f*r+wiggle*1.1f+.031f*sinf(phi))-.5f);
   float band=step((.183f-mark)/.163f)*(.45f+.31f*cosf(227.1f*r));
   float rim=step((.0047f-min(len-.079f,.681f-len))/.0038f);
   float top=step((.0106f-min(phi,1.515f-phi)*len)/.0088f);
   float blade=.344f+.277f*cosf(121.35f*r)+.146f*cosf(441.74f*r);
   residue=max(residue,.194f*blade+.417f*band+.719f*max(rim,top));
   return clamp(int(504.f*t+.5f),0,252);
  };
  int left=pass(x+.724f),right=pass(x+.024f);
  field[j*W+i]=0xff000000u|(left<<16)|(right<<8)|channel(residue);
 }
 store(L"art/wischfeld.png",field,W,H);
}
void tropfen(){
 // 68 cm pro Kachel. Oberflächenneigung, Flächenanteil und Ankunftszeit
 // stammen vom selben Tropfen. Auch nach der Mipmap-Filterung gilt für
 // den Zeitpunkt der gewichtete Mittelwert der bedeckten Fläche.
 constexpr int N=1024;
 vector<float> height(N*N),time(N*N);
 vector<unsigned> pixels(N*N);
 mt19937 gen(463994);
 auto pick=[&](){return float(gen())/float(gen.max());};
 auto id=[](int x,int y){return (y&(N-1))*N+(x&(N-1));};
 for(int i=0;i<5134;i++){
  float x=N*pick(),y=N*pick(),birth=pick();
  float radius=.702f+sq(sq(pick()))*4.116f;
  float scale=.82f+pick()*.62f;
  float drag=radius>3.1f?sq(pick())*.932f:0.f;
  float tail=radius*(scale+drag*1.34f);
  float shear=(pick()-.5f)*.39f;
  float angle=float(tau)*pick();
  for(int j=int(y-scale*radius-1);j<=int(y+tail+1);j++){
   float dy=(j-y)/radius;
   float v=dy/(scale+max(dy,.0f)*drag*.342f);
   for(int k=int(x-2*radius-1);k<=int(x+2*radius+1);k++){
    float u=((k-x)/radius+shear*v+.057f*sinf(2.f*v+angle))*(1.f+drag*.31f*max(.0f,v));
    float d=1.f-u*u-v*v+.061f*sinf(v*6.43f+u*4.58f+angle);
    if(d<=.0f)continue;
    int at=id(k,j);
    float h=radius*.657f*sqrtf(d);
    if(height[at]<h){height[at]=h;time[at]=birth;}
   }
  }
 }
 for(int j=0;j<N;j++)for(int i=0;i<N;i++){
  int at=id(i,j);
  float w=step(height[at]*2.f);
  float dx=height[id(i-1,j)]-height[id(i+1,j)];
  float dy=height[id(i,j-1)]-height[id(i,j+1)];
  float inv=.487f*w/sqrtf(dx*dx+dy*dy+.924f);
  int r=channel(128.f/255.f+inv*dx),g=channel(128.f/255.f+inv*dy);
  unsigned a=unsigned(channel(w*time[at]));
  pixels[at]=(a<<24)|(r<<16)|(g<<8)|channel(w);
 }
 store(L"art/glasregen.png",pixels,N,N);
}
void build(){wischfeld();tropfen();}
}
