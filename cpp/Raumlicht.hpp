// Lokale Umgebungsverdeckung für den Innenraum, die Ausrüstung und das Tor.
// Die Strahlen werden ausschließlich beim Erstellen der Netze ausgewertet.
#pragma once
#include "Geometrie.hpp"
#include <limits>
#include <thread>

namespace Raumlicht {
float get(V v,int axis){return axis==0?v.x:axis==1?v.y:v.z;}
struct Dreieck{ V a,u,v,center; };
struct Knoten{
 V lo{1e7f,1e7f,1e7f},hi{-1e7f,-1e7f,-1e7f};
 int start=0,end=0,child=-1;
 void add(V p){
  lo={min(lo.x,p.x),min(lo.y,p.y),min(lo.z,p.z)};
  hi={max(hi.x,p.x),max(hi.y,p.y),max(hi.z,p.z)};
 }
 bool intersects(V p,V inv,float distance)const{
  V a=lo-p,b=hi-p;
  float x=a.x*inv.x,y=b.x*inv.x;
  float tmin=max(0.f,min(x,y)),tmax=min(distance,max(x,y));
  if(tmin>tmax)return false;
  x=a.y*inv.y;y=b.y*inv.y;
  tmin=max(tmin,min(x,y));tmax=min(tmax,max(x,y));
  if(tmin>tmax)return false;
  x=a.z*inv.z;y=b.z*inv.z;
  return max(tmin,min(x,y))<=min(tmax,max(x,y));
 }
};
template<class Face>
struct Hierarchie{
 vector<Face> triangles;
 vector<Knoten> nodes;
 void build(int id,int first,int last){
  Knoten box;
  box.start=first;box.end=last;
  for(int j=first;j<last;j++){
   const auto &t=triangles[j];box.add(t.a);box.add(t.a+t.u);box.add(t.a+t.v);
  }
  if(last-first>6){
   V size=box.hi-box.lo;
   int axis=(size.z>size.y&&size.z>size.x)?2:(size.y>size.x?1:0);
   int mid=first+(last-first)/2;
   auto sortby=[=](const auto &a,const auto &b){return get(a.center,axis)<get(b.center,axis);};
   auto begin=triangles.begin();
   std::nth_element(begin+first,begin+mid,begin+last,sortby);
   box.child=(int)nodes.size();
   nodes.resize(nodes.size()+2);
   build(box.child,first,mid);
   build(box.child+1,mid,last);
  }
  nodes[id]=box;
 }
 static float rev(float v){return abs(v)<1e-8f?1e8f:1.f/v;}
 float shoot(V p,V d,float limit)const{
  return shoot(p,d,limit,[](const Face&,float,float){return true;});
 }
 // Zusätzlicher Deckungstest für durchbrochene Flächen, z. B. Haar.
 template<class Rule>
 float shoot(V p,V d,float limit,const Rule& visible)const{
  V inv(rev(d.x),rev(d.y),rev(d.z));
  int stack[48]={0};
  int top=1;
  float result=limit;
  while(top){
   const auto &n=nodes[stack[--top]];
   if(!n.intersects(p,inv,result))continue;
   if(n.child>=0){
    stack[top++]=n.child; stack[top++]=n.child+1;
    continue;
   }
   for(int i=n.start;i<n.end;i++){
    const auto &t=triangles[i];
    V h=d.cross(t.v);
    float det=t.u.dot(h);
    if(abs(det)<1.e-10f)continue;
    V s=p-t.a;
    float invDet=1.f/det;
    float u=s.dot(h)*invDet;
    if(u<0.f||u>1.f)continue;
    V q=s.cross(t.u);
    float v=d.dot(q)*invDet;
    if(v<0.f||u+v>1.f)continue;
    float w=t.v.dot(q)*invDet;
    if(w>1.e-5f&&w<result&&visible(t,u,v))result=w;
   }
  }
  return result;
 }
};
using Baum=Hierarchie<Dreieck>;
bool solid(const string& s){
 for(const char* x:{"glas","autoglas","scheibe","glasbuero","spiegel","spiegel_r","spiegel_l","tropfen","shade","schein","lichtkegel","fenster","licht","signal","laub"})if(s==x)return false;
 return true;
}
// Zwischenräume unter den bewegungslosen Tischobjekten sind viel kleiner
// als ein Texel der Sonnenkarte. Indirektes Licht und die breite Leuchte
// über dem Arbeitsplatz werden daher einmal beim Bauen abgetastet.
void tischlicht(const Baum& tree){
 constexpr int width=1536,height=320,rays=26;
 vector<uint8_t> result(width*height);
 vector<V> cone;
 for(int i=0;i<rays;i++){
  float a=i*2.39996323f,t=(i+.372f)/rays;
  cone.emplace_back(cos(a)*sqrt(t),sqrt(1.f-t),sin(a)*sqrt(t));
 }
 auto rows=[&](int row){
  for(int y=row;y<height;y+=4)for(int x=0;x<width;x++){
   V p{10.41f+((x+.5f)/width-.5f)*4.85f,.91296f,10.8f+((y+.5f)/height-.5f)*.968f};
   V q=V(abs(p.x-10.205f)-.3895f,0,abs(p.z-10.536f)-.1455f);
   if(sqrt(std::pow(max(0.f,q.x),2.f)+std::pow(max(0.f,q.z),2.f))<.029f)p.y+=.0047f;
   float ao=0.f;
   for(V dir:cone){
    float d=tree.shoot(p,dir,.38f);
    ao+=std::pow(1.f-d/.38f,2.f);
   }
   float shade=0.f;
   for(int k=0;k<11;k++){
    V light{10.43f+((k+.5f)/11.f-.5f)*4.94f,2.617f,9.45f+((k*7%11-5.f)/11.f)*.55f};
    float d=tree.shoot(p,(light-p).unit(),1.42f);
    shade+=1.f-d/1.42f;
   }
   float value=1.f-ao*.984f/rays-shade*.425f/11.f;
   result[size_t(y)*width+x]=uint8_t(std::clamp(value,.21f,1.f)*255.f+.5f);
  }
 };
 std::thread a(rows,1),b(rows,2),c(rows,3);
 rows(0);
 a.join();b.join();c.join();
 std::ofstream out("art/pultlicht.nord",std::ios::binary);
 arrayOut(out,result);
 if(!out)throw std::runtime_error("Lichtkarte des Pults fehlt");
}
void bake(const string& key,float limit,float strength,int rays){
 if(!scene.contains(key))return;
 auto &obj=scene.at(key);
 Baum tree;
 for(const auto &[mat,s]:obj)if(solid(mat)){
  for(size_t i=0;i<s.indices.size();i+=3){
   V a=s.verts[s.indices[i]],b=s.verts[s.indices[i+1]],c=s.verts[s.indices[i+2]];
   tree.triangles.push_back({a,b-a,c-a,(a+b+c)/3.f});
  }
 }
 if(tree.triangles.empty())return;
 tree.nodes.reserve(tree.triangles.size());
 tree.nodes.resize(1);tree.build(0,0,(int)tree.triangles.size());
 if(key=="wachpult")tischlicht(tree);
 vector<V> samples;
 for(int j=0;j<rays;j++){
  float t=(j+.37f)/rays;
  float a=2.39996323f*j+.149f;
  samples.emplace_back(cos(a)*sqrt(t),sin(a)*sqrt(t),sqrt(1.f-t));
 }
 std::map<std::array<int,6>,float> field;
 for(auto &[mat,s]:obj){
  if(!solid(mat)||mat=="instrumente"||mat=="bordfunk"||mat=="lenker"||mat=="logo")continue;
  for(size_t i=0;i<s.verts.size();i++){
   V p=s.verts[i],n=s.norms[i];
   if(n.length()<.8f)continue;
   std::array<int,6> hash={(int)lround(p.x*25000),(int)lround(p.y*25000),(int)lround(p.z*25000),
    (int)lround(n.x*44),(int)lround(n.y*44),(int)lround(n.z*44)};
   auto [entry,fresh]=field.try_emplace(hash,1.f);
   if(fresh){
    V start=p+n*std::clamp(limit*.005f,.00017f,.0016f);
    V u=n.cross(abs(n.y)>.9f?Z:Y).unit(),v=n.cross(u);
    float total=0.f;
    for(auto h:samples){
     float a=tree.shoot(start,u*h.x+v*h.y+n*h.z,limit)/limit;
     total+=(1.f-a)*(1.f-a);
    }
    entry->second=std::clamp(1.f-total*strength/float(rays),.47f,1.f);
   }
   if(mat=="handschuh"||mat=="uniformstoff"||mat=="velours"||mat=="zierleiste"||mat=="wurzelholz")s.cols[i].a=entry->second;
   else s.cols[i]=s.cols[i]*entry->second;
  }
 }
 std::cout<<"Raumlicht "<<key<<" "<<field.size()<<" Abtastpunkte\n";
}
void compute(){
 for(int i=0;i<6;i++){
  string ext=i?std::to_string(i-1):"";
  bake("cockpit"+ext,.234f,.763f,38);
  bake("armaturen"+ext,.234f,.763f,38);
  bake("lenkrad"+ext,.062f,.644f,32);
 }
 for(const char* name:{"hand_l","hand_r","nabe","konsole","stuetzhand","funkgeraet","funkdaumen","pistole","schlitten","stock"})
  bake(name,.062f,.542f,28);
 bake("aermel",.045f,.512f,27);
 bake("dachkonsole",.113f,.635f,34);
 bake("wachpult",.255f,.66f,28);
 for(const char* name:{"fuss","zufahrt","dienst","koffer","botschaft"})
  bake(name,.686f,.415f,17);
}
}
