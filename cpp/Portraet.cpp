// Verdeckung der bekleideten Spielfiguren in Ruhepose. Nur beim Bau
// ausführen. Bleibt nach dem Verformen der Oberfläche im Spiel erhalten.
#define NOMINMAX
#include <windows.h>
#include <gdiplus.h>
#include <filesystem>
#include <stdexcept>
#include <numeric>
#include "Raumlicht.hpp"

namespace Portraet {
using std::ifstream;
constexpr int count=6;
constexpr int levels=3;
constexpr int variants=2;
constexpr int pieces=4;
constexpr int masks=levels*(count*pieces+(count-1)*2);
struct Part {
 string label;
 vector<V> verts,norms;
 vector<UV> uv;
 vector<int32_t> indices;
};
struct Outfit {
 std::array<Part,pieces> part;
};
struct Model {
 Outfit outfit[levels][variants];
};
struct Poly:Raumlicht::Dreieck {
 int hair=-1;
};
struct Hair {
 vector<uint8_t> alpha;
 int width=0,height=0;
 void read(const string& filename) {
  std::wstring path(filename.begin(),filename.end());
  Gdiplus::Bitmap bmp(path.c_str());
  width=(int)bmp.GetWidth();
  height=(int)bmp.GetHeight();
  if(width<32||width>8192||height<32||height>8192)throw std::runtime_error("Haartextur fehlt: "+filename);
  Gdiplus::Rect area(0,0,width,height);
  Gdiplus::BitmapData data{};
  if(bmp.LockBits(&area,Gdiplus::ImageLockModeRead,PixelFormat32bppARGB,&data)!=Gdiplus::Ok)
   throw std::runtime_error("Alphakanal fehlt: "+filename);
  alpha.resize(size_t(width)*height);
  for(int y=0;y<height;y++) {
   auto row=(uint8_t*)data.Scan0+y*data.Stride;
   for(int x=0;x<width;x++)alpha[size_t(y)*width+x]=row[x*4+3];
  }
  bmp.UnlockBits(&data);
 }
 float at(float u,float v)const {
  int x=std::clamp(int(width*u),0,width-1);
  int y=std::clamp(int(height*v),0,height-1);
  return alpha[size_t(y)*width+x]/255.f;
 }
};

uint32_t number(ifstream& in) {
 uint32_t v=0;
 if(!in.read((char*)&v,4))throw std::runtime_error("Unerwartetes Datenende");
 return v;
}
string name(ifstream& in) {
 auto n=number(in);
 if(!n||n>88)throw std::runtime_error("Unplausibler Name");
 string result(n,' ');
 in.read(result.data(),n);
 return result;
}
template<class T> void block(ifstream& in,vector<T>& data,int n){
 data.resize(n);
 if(!in.read((char*)data.data(),sizeof(T)*n))throw std::runtime_error("Netz unvollständig");
}
Part read_part(ifstream& in) {
 Part p;
 p.label=name(in);
 auto n=number(in),c=number(in);
 if(n<3||n>200000||c<3||c>1200000||c%3!=0)throw std::runtime_error("Netz ungültig");
 block(in,p.verts,n);
 block(in,p.norms,n);
 block(in,p.uv,n);
 in.ignore(32*n);
 block(in,p.indices,c);
 for(auto i:p.indices)if(i<0||i>=(int)n)throw std::runtime_error("Netzindex ungültig");
 return p;
}

std::array<Model,count> models;
void load() {
 for(int level=0;level<levels;level++){
  auto suffix=level?std::to_string(level):string();
  ifstream f("personen/figuren"+suffix+".nord",std::ios::binary);
  if(number(f)!=0x4e505632||number(f)!=count)throw std::runtime_error("Grundfiguren fehlen");
  for(auto& figure:models){
   auto bones=number(f);
   if(bones!=17)throw std::runtime_error("Gelenkzahl");
   for(uint32_t j=0;j<bones;j++){
    name(f);
    f.ignore(16);
   }
   auto n=number(f);
   if(n!=6)throw std::runtime_error("Oberflächenzahl");
   auto& set=figure.outfit[level][0];
   for(int j=0;j<6;j++){
    auto part=read_part(f);
    if(j<pieces)set.part[j]=std::move(part);
   }
  }
  if(f.peek()!=EOF)throw std::runtime_error("Überzählige Daten");
 }
 ifstream f("personen/garderobe.nord",std::ios::binary);
 if(number(f)!=0x4e575631||number(f)!=5||number(f)!=levels)throw std::runtime_error("Kleidervarianten fehlen");
 f.ignore(5*17*12);
 for(int level=0;level<levels;level++)for(int id=1;id<count;id++)
  for(int j=0;j<2;j++)models[id].outfit[level][1].part[j]=read_part(f);
 if(f.peek()!=EOF)throw std::runtime_error("Datenende Garderobe");
}

struct Scene {
 Raumlicht::Hierarchie<Poly> tree;
 vector<std::array<UV,3>> strands;
 const Hair& hair;
 float cutoff;
 Scene(const Model& model,int variant,const Hair& h,int id):hair(h){
  constexpr float thresholds[count]={.261f,.302f,.385f,.276f,.284f,.391f};
  cutoff=thresholds[id];
  for(int j=0;j<pieces;j++){
   const auto& p=model.outfit[0][j<2?variant:0].part[j];
   for(size_t k=0;k<p.indices.size();k+=3){
    int i=p.indices[k],m=p.indices[k+1],n=p.indices[k+2];
    V a=p.verts[i],b=p.verts[m],c=p.verts[n];
    int index=-1;
    if(j==3) {
     index=(int)strands.size();
     strands.push_back({p.uv[i],p.uv[m],p.uv[n]});
    }
    tree.triangles.push_back({{a,b-a,c-a,(a+b+c)/3.f},index});
   }
  }
  tree.nodes.reserve(tree.triangles.size());
  tree.nodes.resize(1);
  tree.build(0,0,(int)tree.triangles.size());
 }
 float ray(V origin,V dir,float limit)const{
  return tree.shoot(origin,dir,limit,[&](const Poly& p,float u,float v){
   if(p.hair<0)return true;
   const auto& t=strands[p.hair];
   float w=1.f-u-v;
   return hair.at(w*t[0].u+u*t[1].u+v*t[2].u,w*t[0].v+u*t[1].v+v*t[2].v)>=cutoff;
  });
 }
};

constexpr int rays=144;
struct Cone {
 V dirs[rays];
 Cone(){
  for(int i=0;i<rays;i++){
   float t=(i+.45f)/rays;
   float a=2.39996323f*i+.385f;
   dirs[i]={cos(a)*sqrt(t),sin(a)*sqrt(t),sqrt(1.f-t)};
  }
 }
};
const Cone cone;

vector<uint8_t> bake(const Scene& scene,const Part& part,int type,int level){
 auto n=part.verts.size();
 vector<float> light(n,1.f);
 auto rows=[&](size_t worker){
  for(size_t i=worker;i<n;i+=3){
   V p=part.verts[i],normal=part.norms[i];
   if(normal.length()<.8f)continue;
   normal=normal.unit();
   bool head=p.y>1.515f;
   float radius=(type==0&&head)?.069f:(type==2?.09f:(type==3?.084f:.165f));
   // Ein zweiter, kleiner Messbereich gibt Lid, Nasenflügel und
   // Haaransatz Form, ohne die ganze Wange zu verdunkeln.
   float bias=(level==0?.000216f:(level==1?.00174f:.00351f));
   if(type==3)bias*=2.6f;
   if(type==1)bias*=1.53f;
   V start=p+normal*bias;
   V u=normal.cross(abs(normal.y)>.96f?Z:Y).unit(),v=normal.cross(u);
   float dark=0.f,total=0.f;
   for(auto h:cone.dirs){
    V d=u*h.x+v*h.y+normal*h.z;
    float w=1.f+.34f*d.y;
    float r=scene.ray(start,d,radius)/radius;
    float contact=max(.0f,1.f-4.f*r);
    dark+=w*((1.f-r)*.792f+contact*.208f);
    total+=w;
   }
   light[i]=1.f-dark/total;
  }
 };
 std::thread a(rows,1),b(rows,2);
 rows(0);
 a.join();b.join();
 // Einen Durchgang über die Kanten glätten. Harte Normalensprünge
 // bleiben erhalten, über gegenüberliegende Wände fließt kein Licht.
 vector<float> sum(n),den(n);
 for(size_t i=0;i<part.indices.size();i+=3){
  for(int j=0;j<3;j++){
   int m=part.indices[i+j],k=part.indices[i+(j+1)%3];
   float weight=std::clamp(part.norms[m].dot(part.norms[k])*.84f+.16f,0.f,1.f);
   float dist=(part.verts[m]-part.verts[k]).length();
   weight*=std::clamp(1.47f-dist*(type==0?89.f:29.f),.0f,1.f);
   sum[m]+=weight*light[k];sum[k]+=weight*light[m];
   den[m]+=weight;den[k]+=weight;
  }
 }
 vector<uint8_t> packed(n);
 for(size_t i=0;i<n;i++){
  float avg=(light[i]*14.f+sum[i])/(14.f+den[i]);
  packed[i]=static_cast<uint8_t>(std::clamp(int(avg*255.f+.5f),0,255));
 }
 return packed;
}

int run(){
 load();
 std::ofstream out("personen/eigenlicht.nord.part",std::ios::binary);
 auto write=[&](uint32_t value){out.write((char*)&value,4);};
 write(0x4e574f31);write(masks);
 int parts=0;
 uint64_t points=0;
 for(int i=0;i<count;i++){
  const auto& model=models[i];
  const auto& key=model.outfit[0][0].part[3].label;
  if(!key.starts_with("hair_")||key.find_first_not_of("abcdefghijklmnopqrstuvwxyz_0123456789")!=string::npos)
   throw std::runtime_error("Frisur unbekannt");
  Hair hair;
  hair.read("personen/"+key+".png");
  for(int v=0;v<(i==0?1:2);v++){
   Scene scene(model,v,hair,i);
   for(int level=0;level<levels;level++){
    const auto& set=model.outfit[level][v];
    for(int j=0;j<(v==0?pieces:2);j++){
     const auto& p=set.part[j];
     auto values=bake(scene,p,j,level);
     write(i);write(v);write(level);write(j);
     printString(out,p.label);
     write((uint32_t)values.size());
     arrayOut(out,values);
     parts++;
     points+=values.size();
    }
   }
   std::cout<<"Figur "<<i<<" Variante "<<v<<" · "<<points<<" Punkte"<<std::endl;
  }
 }
 out.close();
 if(!out||parts!=masks)throw std::runtime_error("Ungültige Lichtdaten");
 if(!MoveFileExW(L"personen/eigenlicht.nord.part",L"personen/eigenlicht.nord",MOVEFILE_REPLACE_EXISTING))
  throw std::runtime_error("Datei nicht ersetzbar");
 std::cout<<parts<<" Einträge, "<<points*rays<<" Strahlen"<<std::endl;
 return 0;
}
}
int main(){
 ULONG_PTR token=0;
 Gdiplus::GdiplusStartupInput config;
 if(Gdiplus::GdiplusStartup(&token,&config,nullptr)!=Gdiplus::Ok)return 2;
 int result=1;
 try{result=Portraet::run();}
 catch(const std::exception& e){std::cerr<<e.what()<<std::endl;}
 Gdiplus::GdiplusShutdown(token);
 return result;
}
