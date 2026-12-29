// Lokale Umgebungsverdeckung für den Innenraum, die Ausrüstung und das Tor.
// Die Strahlen werden ausschließlich beim Erstellen der Netze ausgewertet.
#pragma once
#include "Geometrie.hpp"
#include <limits>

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
struct Baum{
 vector<Dreieck> triangles;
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
    if(w>1.e-5f&&w<result)result=w;
   }
  }
  return result;
 }
};
bool solid(const string& s){
 for(const char* x:{"glas","autoglas","scheibe","glasbuero","spiegel","spiegel_r","spiegel_l","tropfen","shade","schein","lichtkegel","fenster","licht","signal","laub"})if(s==x)return false;
 return true;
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
   if(mat=="velours"||mat=="zierleiste")s.cols[i].a=entry->second;
   else s.cols[i]=s.cols[i]*entry->second;
  }
 }
 std::cout<<"Raumlicht "<<key<<" "<<field.size()<<" Abtastpunkte\n";
}
void compute(){
 bake("cockpit",.234f,.763f,38);
 bake("lenkrad",.062f,.644f,32);
 for(const char* name:{"hand_l","hand_r","stuetzhand","funkgeraet","pistole","schlitten","stock"})
  bake(name,.062f,.542f,28);
 for(const char* name:{"fuss","zufahrt","dienst","koffer","botschaft"})
  bake(name,.686f,.415f,17);
}
}
