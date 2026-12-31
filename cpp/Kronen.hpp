#pragma once
#include <fstream>
#include <map>
#include <array>
#include <cstdint>
#include <stdexcept>
// Schatten und Blätter für die Ferne aus dem identischen 3D-Netz ableiten.
// Z-Puffer mit vier Abtastungen pro Bildpunkt, zwölf Ansichten pro Baumart.
namespace Kronen{
using Pixel=uint32_t;
using Trio=array<float,3>;
uint32_t number(ifstream& in){
 uint32_t n=0;
 if(!in.read(reinterpret_cast<char*>(&n),4)||n>64000000)throw runtime_error("Kiez-Textur");
 return n;
}
string name(ifstream& in){
 string s(number(in),' ');
 if(!in.read(s.data(),s.size()))throw runtime_error("Kiez-Materialname");
 return s;
}
struct Map{
 int w=0,h=0;
 vector<Pixel> data;
 void load(ifstream& in,int bytes){
  HGLOBAL mem=GlobalAlloc(GMEM_MOVEABLE,bytes);
  if(!mem)throw bad_alloc();
  in.read(reinterpret_cast<char*>(GlobalLock(mem)),bytes);
  GlobalUnlock(mem);
  IStream* buffer=nullptr;
  if(CreateStreamOnHGlobal(mem,TRUE,&buffer)!=S_OK)throw runtime_error("PNG-Puffer");
  {
   Bitmap img(buffer);
   w=img.GetWidth();h=img.GetHeight();
   if(!w||!h||w>4096||h>4096)throw runtime_error("Baumtextur");
   Gdiplus::Rect rc(0,0,w,h);
   BitmapData lock{};
   if(img.LockBits(&rc,ImageLockModeRead,PixelFormat32bppARGB,&lock)!=Ok)throw runtime_error("PNG dekodieren");
   data.resize(w*h);
   for(int y=0;y<h;y++)memcpy(&data[y*w],(char*)lock.Scan0+y*lock.Stride,w*4);
   img.UnlockBits(&lock);
  }
  buffer->Release();
 }
 Pixel at(float u,float v)const{
  int x=int((u-floor(u))*w),y=int((v-floor(v))*h);
  return data[min(h-1,y)*w+min(w-1,x)];
 }
};
struct Vertex{
 Trio pos,normal;
 array<float,4> tangent;
 array<float,2> uv;
 array<float,4> color;
 array<float,2> param;
};
struct Set{
 vector<Vertex> points;
 vector<int> faces;
 Map* tex;
 bool leaf;
};
struct Sample{
 float x,y,z;
 float u,v;
 float r,g,b;
};
constexpr int S=384,N=S*2,Cols=4,Rows=3,Views=Cols*Rows;
inline int channel(float c){return clamp(int(c+.5f),0,255);}
void atlas(const string& title,const vector<Set>& parts){
 vector<Pixel> dst(S*Cols*S*Rows,0);
 bool gold=title=="ginkgo";
 for(int frame=0;frame<Views;++frame){
  vector<float> depth(N*N,-100);
  vector<Pixel> raster(N*N,0);
  float ca=cos(tau*frame/Views),sa=sin(tau*frame/Views);
  for(auto& set:parts){
   vector<Sample> values;values.reserve(set.points.size());
   for(auto& p:set.points){
    auto [x,y,z]=p.pos;
    const auto& n=p.normal;
    float dir=n[0]*sa+n[2]*ca;
    float t=.58f+.123f*n[1]+.078f*dir;
    float r=t*p.color[0],g=t*p.color[1],b=t*p.color[2];
    if(set.leaf){
     float light=sqrt(clamp(p.param[0],.0f,1.f));
     float upper=clamp(p.param[1],.0f,1.f);
     t=(.42f+.66f*light)*(.88f+.12f*upper)*(.938f+.117f*n[1]+.043f*dir);
     r=t*(gold?.658f:1.027f);
     g=t*(gold?.778f:1.079f);
     b=t*(gold?.778f:1.212f);
    }
    // Der Betrachter steht unter den Kronen. Eine perspektivische
    // Projektion vermeidet von unten sichtbare, abgeschnittene Äste.
    float depth=x*sa+z*ca;
    float ratio=19.45f/(19.45f-depth);
    float sx=(x*ca-z*sa)*ratio;
    float sy=1.61f+(y-1.61f)*ratio;
    values.push_back({(.5f+sx/13.f)*N,(12.65f-sy)*N/13.f,depth,
      p.uv[0],p.uv[1],r,g,b});
   }
   for(size_t j=0;j<set.faces.size();j+=3){
    auto a=values.at(set.faces[j]),b=values.at(set.faces[j+1]),c=values.at(set.faces[j+2]);
    float det=(b.x-a.x)*(c.y-a.y)-(b.y-a.y)*(c.x-a.x);
    if(abs(det)<.001f)continue;
    int x0=max(0,int(min({a.x,b.x,c.x}))),x1=min(N-1,int(max({a.x,b.x,c.x})));
    int y0=max(0,int(min({a.y,b.y,c.y}))),y1=min(N-1,int(max({a.y,b.y,c.y})));
    for(int y=y0;y<=y1;++y)for(int x=x0;x<=x1;++x){
     float dx=x+.5f-a.x,dy=y+.5f-a.y;
     float wb=(dx*(c.y-a.y)-dy*(c.x-a.x))/det;
     float wc=(dy*(b.x-a.x)-dx*(b.y-a.y))/det;
     float wa=1.f-wb-wc;
     if(wa<0.f||wb<0.f||wc<0.f)continue;
     int k=y*N+x;
     float d=a.z*wa+b.z*wb+c.z*wc;
     if(d<depth[k])continue;
     Pixel p=set.tex->at(wa*a.u+wb*b.u+wc*c.u,wa*a.v+wb*b.v+wc*c.v);
     if((p>>24)<118)continue;
     int r=channel((wa*a.r+wb*b.r+wc*c.r)*((p>>16)&255));
     int g=channel((wa*a.g+wb*b.g+wc*c.g)*((p>>8)&255));
     int l=channel((wa*a.b+wb*b.b+wc*c.b)*(p&255));
     raster[k]=0xff000000|(r<<16)|(g<<8)|l;
     depth[k]=d;
    }
   }
  }
  for(int y=0;y<S;y++)for(int x=0;x<S;x++){
   int c=0,r=0,g=0,b=0;
   for(int row:{0,1})for(int col:{0,1}){
    Pixel v=raster[(y*2+row)*N+2*x+col];
    if(!v)continue;
    r+=(v>>16)&255;g+=(v>>8)&255;b+=v&255;c++;
   }
   if(c==0)continue;
   dst[(y+S*(frame/4))*S*4+x+S*(frame%4)]=(Pixel(c*255/4)<<24)|((r/c)<<16)|((g/c)<<8)|(b/c);
  }
 }
 for(int pass=0;pass<4;pass++){
  auto src=dst;
  for(size_t i=S*4;i<src.size()-S*4;i++){
   if(src[i])continue;
   for(int d:{-1,1,-4*S,4*S})if(src[i+d]){dst[i]=src[i+d]&0xffffff;break;}
  }
 }
 // Maximaler Platzbedarf pro Zeile für den eng anliegenden Godot-Umriss.
 array<int,17> span{};
 for(int y=0;y<S*Rows;y++)for(int x=0;x<S*Cols;x++){
  if(!(dst[y*S*Cols+x]>>24))continue;
  int row=(y%S)*16/S;
  int extent=2+int(ceil(abs((x%S+.5f)/S-.5f)*100.f));
  span[row]=max(span[row],extent);
  span[row+1]=max(span[row+1],extent);
 }
 cout<<title;for(auto u:span)cout<<" "<<max(2,u);cout<<"\n";
 Bitmap image(Cols*S,Rows*S,S*4*Cols,PixelFormat32bppARGB,(BYTE*)dst.data());
 wstring path=L"art/krone_"+wstring(title.begin(),title.end())+L".png";
 if(image.Save(path.c_str(),&png,nullptr)!=Ok)throw runtime_error("Baumansicht schreiben");
}
void bake(){
 ifstream in("art/kiez.nord",ios::binary);
 uint32_t magic;
 if(!in.read(reinterpret_cast<char*>(&magic),4)||magic!=0x53544D31)throw runtime_error("art/kiez.nord");
 map<string,Map> images;
 int total=number(in);
 for(int j=0;j<total;++j){
  auto id=name(in);
  auto bytes=number(in);
  if(id.starts_with("plane-tree")||id.starts_with("european-beech")||id.starts_with("ginkgo-tree"))images[id].load(in,bytes);
  else in.seekg(bytes,ios::cur);
 }
 vector<pair<string,bool>> surfaces;
 total=number(in);
 for(int i=0;i<total;++i){
  string albedo=name(in);name(in);name(in);
  surfaces.emplace_back(albedo,number(in)!=0);number(in);
 }
 total=number(in);
 for(int j=0;j<total;j++){
  string id=name(in);
  bool tree=id=="ginkgo"||id=="platane"||id=="buche";
  vector<Set> parts;
  int meshes=number(in);
  for(int m=0;m<meshes;m++){
   auto material=surfaces.at(number(in));
   int n=number(in),count=number(in);
   if(!tree){in.seekg(72*n+4*count,ios::cur);continue;}
   Set set;
   set.points.resize(n);set.faces.resize(count);
   auto column=[&](auto field){for(auto& v:set.points)in.read((char*)&(v.*field),sizeof(v.*field));};
   column(&Vertex::pos);column(&Vertex::normal);column(&Vertex::tangent);column(&Vertex::uv);column(&Vertex::color);column(&Vertex::param);
   in.read((char*)set.faces.data(),4*count);
   set.tex=&images.at(material.first);set.leaf=material.second;
   parts.push_back(std::move(set));
  }
  if(tree)atlas(id,parts);
 }
}
}
