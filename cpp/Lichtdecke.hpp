#pragma once
#include "Raumlicht.hpp"
namespace Foyer::Bake {
constexpr int N=1024,pad=4;
void pack(){
 // Ein ganzzahliges Höhenprofil lässt zwischen benachbarten Inseln Platz
 // für die Filterung. Die Armaturen und die Reliefschrift belegen kein Bild.
 std::array<int,N> line{};
 std::stable_sort(charts.begin(),charts.end(),[](auto a,auto b){return a.w>b.w;});
 int used=0;
 for(auto &c:charts){
  int w=c.w+pad*2,h=c.h+pad*2,x=0,y=N+1;
  for(int i=0;i+w<=N;i++){
   int top=*std::max_element(line.begin()+i,line.begin()+i+w);
   if(top<y){y=top;x=i;}
  }
  if(y+h>N)throw std::runtime_error("Lichtkarte im Empfang zu klein");
  std::fill(line.begin()+x,line.begin()+x+w,y+h);
  c.x=x+pad;c.y=y+pad;used+=c.w*c.h;
  auto &coord=c.s->uv2;
  for(int j=0;j<4;j++){
   float u=c.x+((j==1||j==2)?c.w-.5f:.5f);
   float v=c.y+((j==0||j==1)?c.h-.5f:.5f);
   coord[c.v+j]={u/N,v/N};
  }
 }
 std::cout<<"Lichtdecke "<<charts.size()<<" Flächen mit "<<used<<" Bildpunkten, Höhe "<<*std::max_element(line.begin(),line.end())<<"\n"<<std::flush;
}
using Raumlicht::Baum;
struct Entry {float ao,emission,sky,contact;};
struct Pixel {uint8_t a,b,c,d;};
static_assert(sizeof(Pixel)==4);
constexpr int rays=24;
std::array<V,rays> hemisphere;
int type(C c){return int(c.a*255+.5f);}
float cut(float v){return std::clamp(v,.0f,1.f);}
uint8_t byte(float v){return uint8_t(255*cut(v)+.5f);}
uint32_t mix(uint32_t n){
 n^=n>>16;n*=0x7feb352du;n^=n>>15;n*=0x846ca68bu;n^=n>>16;
 return n;
}
Entry compute(const Baum& tree,V p,V n,uint32_t seed,bool large){
 // Die breiten Glasfelder vorn sind die Quelle des kalten Streulichts.
 // Die Beleuchtung der Sessel und Schrift wird auf denselben Dreiecken
 // berechnet, die Godot später zeichnet.
 V start=p+n*.00136f;
 V x=n.cross(abs(n.y)>.94f?Z:Y).unit(),z=n.cross(x);
 float theta=tau*(mix(seed)&65535u)/65536.f;
 float a=cos(theta),b=sin(theta);
 V first=x*a+z*b,second=z*a-x*b;
 float ao=0.f,contact=0.f;
 int total=large?rays:rays/2;
 for(int k=0;k<total;k++){
  V h=hemisphere[large?k:k*2];
  V v=first*h.x+second*h.y+n*h.z;
  float d=tree.shoot(start,v,1.44f);
  float away=1.-d/1.44f;
  ao+=away*away;
  float hit=cut(1.-d/.212f);
  contact+=hit*hit;
 }
 float open=cut(1.f-ao/total);
 float ground=cut(1.f-contact/total);
 float sky=.0f;
 if(large){
  for(int j=0;j<7;j++){
   float t=(j+.5f)/7.f;
   V source={2.789f+10.881f*t,.23f+3.f*((j*5%7+.5f)/7.f),.1f};
   V v=source-start;
   float len=v.length();
   V d=v/len;
   float f=max(0.f,d.dot(n))*d.z;
   if(f<.007f)continue;
   if(tree.shoot(start,d,len)>=len)sky+=f*10.f/(len*len+4.49f);
  }
  sky=cut(sky/4.872f);
 }
 float energy=.0f;
 for(auto &l:lights){
  V d=l.p-start;float d2=d.dot(d);
  float len=sqrt(max(d2,1.e-6f));
  d=d/len;
  float c=n.dot(d);
  if(c<.001f||d2>37.f)continue;
  float aim=-l.dir.dot(d);
  if(aim<.062f)continue;
  float f=c*l.power*std::pow(aim,l.focus)/(d2+(l.power>.5f?.43f:.139f));
  if(f<.0053f)continue;
  V side=d.cross(abs(d.y)>.938f?Z:Y).unit(),up=side.cross(d);
  int count=large&&f>.064f?4:1;
  float visible=.0;
  for(int j=0;j<count;j++){
   float dx=cos(theta+j*2.39f),dz=sin(theta+j*2.39f);
   V v=l.p+(side*dx+up*dz)*(l.span*(count>1?(.456f+.114f*j):.68f))-start;
   float limit=v.length();
   float reach=tree.shoot(start,v/limit,limit);
   visible+=cut(1.f-(limit-reach)*49.f);
  }
  energy+=f*visible/count;
 }
 // Indirekte Leuchtfugen am Wandpaneel, an der Decke und unter dem Tresen.
 if(p.z< -5.f){
  float xgap=std::max(0.f,abs(p.x-7.f)-3.188f);
  float dy=min(abs(p.y-.302f),abs(p.y-3.404f));
  float dx=abs(abs(p.x-7.f)-3.19f);
  float dist=min(dx,dy+xgap);
  energy+=.987f*std::exp(-11.4f*(dist+abs(p.z+5.816f)));
 }
 if(p.y>3.f){
  float dist=min(abs(abs(p.x-8.13f)-5.68f),abs(abs(p.z+3.f)-2.36f));
  energy+=1.38f*std::exp(-7.3f*(dist+abs(p.y-3.44f)));
 }
 if(abs(p.x-7.f)<2.78f)energy+=1.628f*std::exp(-13.38f*(abs(p.z+3.089f)+abs(p.y-.957f)));
 return {open,cut(sqrt(energy)*.416f),sky,ground};
}
void run(){
 Baum tree;
 for(int i=0;i<rays;i++){
  float t=(i+.41f)/rays,phi=i*2.39996323f;
  hemisphere[i]={cos(phi)*sqrt(t),sin(phi)*sqrt(t),sqrt(1.f-t)};
 }
 for(auto s:solids){
  s->uv2.resize(s->verts.size(),{-1.f,.0f});
  for(size_t j=0;j+2<s->indices.size();j+=3){
   int v=s->indices[j];
   if(type(s->cols[v])==luminous)continue;
   V a=s->verts[v],b=s->verts[s->indices[j+1]],c=s->verts[s->indices[j+2]];
   tree.triangles.push_back({a,b-a,c-a,(a+b+c)/3.f});
  }
 }
 if(tree.triangles.size()<6000)throw std::runtime_error("Einrichtung fehlt");
 tree.nodes.reserve(tree.triangles.size());tree.nodes.resize(1);
 tree.build(0,0,int(tree.triangles.size()));
 pack();
 vector<Entry> texels(size_t(N)*N);
 vector<Pixel> result(size_t(N)*N);
 auto render=[&](size_t row){
  for(auto s:solids){
   for(size_t i=row;i<s->verts.size();i+=4){
    if(s->uv2[i].u>=0.f||type(s->cols[i])==luminous)continue;
    V p=s->verts[i],n=s->norms[i];
    uint32_t seed=uint32_t(int(p.x*7832))^uint32_t(int(p.y*9586))^uint32_t(int(p.z*6753));
    auto e=compute(tree,p,n,seed,false);
    float open=.796f*e.ao+.204f*e.contact;
    s->uv2[i]={-1.f-open,e.emission};
   }
  }
  for(const auto& c:charts){
   auto& m=*c.s;
   V base=m.verts[c.v+3],dx=m.verts[c.v+2]-base,dy=m.verts[c.v]-base,n=m.norms[c.v];
   for(int y=int(row);y<c.h;y+=4)for(int x=0;x<c.w;x++){
    V p=base+dx*(float(x)/(c.w-1))+dy*(float(y)/(c.h-1));
    int at=(y+c.y)*N+c.x+x;
    texels[at]=compute(tree,p,n,uint32_t(at),true);
   }
  }
 };
 std::thread a(render,1),b(render,2),c(render,3);
 render(0);
 a.join();b.join();c.join();
 for(auto& c:charts){
  for(int j=-pad;j<c.h+pad;j++)for(int i=-pad;i<c.w+pad;i++){
   // Enges, kantenbewusstes Filter gegen einzelne Stichproben an Schriften.
   // Polsterung außerhalb der Fläche wiederholt nur deren eigene Randfarbe.
   int x=std::clamp(i,0,c.w-1),y=std::clamp(j,0,c.h-1);
   auto value=[&](int u,int v){return texels[(c.y+std::clamp(v,0,c.h-1))*N+c.x+std::clamp(u,0,c.w-1)];};
   Entry center=value(x,y);
   float den=.0f,ao=0.f,key=0.f,sky=.0f,near=.0f;
   for(int q=-2;q<=2;q++)for(int p=-2;p<=2;p++){
    Entry v=value(x+p,y+q);
    float delta=center.ao-v.ao;
    float w=(3.f-abs(q))*(3.f-abs(p))/(1.f+13.8f*delta*delta);
    ao+=w*v.ao;key+=w*v.emission;sky+=w*v.sky;near+=w*v.contact;den+=w;
   }
   result[(c.y+j)*N+(c.x+i)]={byte(.182f*center.ao+.818f*ao/den),byte(.293f*center.emission+.707f*key/den),byte(sky/den),byte(.327f*center.contact+.673f*near/den)};
  }
 }
 std::ofstream out("art/foyer.nord",std::ios::binary);
 arrayOut(out,result);
 if(!out)throw std::runtime_error("Lichtkarte im Empfang fehlt");
 std::cout<<"Innenraum "<<tree.triangles.size()<<" Dreiecke und "<<lights.size()<<" Lichtquellen\n"<<std::flush;
}
}
