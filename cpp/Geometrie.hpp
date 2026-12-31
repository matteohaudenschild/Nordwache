// Geometrie in Metern, Y zeigt nach oben. Lokale Fahrzeugfront zeigt nach -Z.
#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <bit>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <map>
#include <random>
#include <string>
#include <vector>
#include <numbers>
using std::string;
using std::vector;
using std::max;
using std::min;
using std::abs;
using std::sqrt;
using std::sin;
using std::cos;
constexpr float pi=std::numbers::pi_v<float>, tau=2*pi;
std::mt19937 rng(21793);
float randomf(float a=0,float b=1){return a+(b-a)*float(rng())/float(rng.max());}
struct V{
 float x,y,z;
 constexpr V(float x=0,float y=0,float z=0):x(x),y(y),z(z){}
 V operator+(V a)const{return {x+a.x,y+a.y,z+a.z};}
 V operator-(V a)const{return {x-a.x,y-a.y,z-a.z};}
 V operator-()const{return {-x,-y,-z};}
 V operator*(float f)const{return {x*f,y*f,z*f};}
 V operator/(float f)const{return *this*(1/f);}
 V cross(V a)const{return {y*a.z-z*a.y,z*a.x-x*a.z,x*a.y-y*a.x};}
 float dot(V a)const{return x*a.x+y*a.y+z*a.z;}
 float length()const{return sqrt(dot(*this));}
 V unit()const{return *this/max(.000001f,length());}
 V yaw(float r)const{return {x*cos(r)+z*sin(r),y,z*cos(r)-x*sin(r)};}
};
const V X{1,0,0},Y{0,1,0},Z{0,0,1};
struct UV{float u,v;};
struct C{
 float r,g,b,a;
 C(int c=0xffffff):r((c>>16)/255.f),g((c>>8&255)/255.f),b((c&255)/255.f),a(1){}
 C(float r,float g,float b,float a=1):r(r),g(g),b(b),a(a){}
 C operator*(float f)const{return {r*f,g*f,b*f,a};}
 C mix(C c,float t) const {return {r+(c.r-r)*t,g+(c.g-g)*t,b+(c.b-b)*t};}
};
struct Surface{
 vector<V> verts,norms;
 vector<C> cols;
 vector<UV> uv;
 vector<UV> uv2; // optionale Lichtkoordinaten der bebauten Halle
 vector<int32_t> indices;
 void add(V p,V n,C c,UV t){ verts.push_back(p);norms.push_back(n);cols.push_back(c);uv.push_back(t); }
};
struct Rect{float x,z,w,d,top,radius=0.f;};
static_assert(sizeof(Rect)==24);
struct Tangent{float x,y,z,w;};
// Für die Normalmaps wird pro Ecke eine orthonormale Tangente mit Vorzeichen
// gespeichert. Die Materialgruppen behalten an UV-Nähten eigene Eckpunkte.
vector<Tangent> tangents(const Surface& s){
 size_t n=s.verts.size();
 vector<V> tang(n),bitan(n);
 for(size_t t=0;t<s.indices.size();t+=3){
  int i=s.indices[t],j=s.indices[t+1],k=s.indices[t+2];
  UV a=s.uv[i],b=s.uv[j],c=s.uv[k];
  V e=s.verts[j]-s.verts[i],f=s.verts[k]-s.verts[i];
  float det=(b.u-a.u)*(c.v-a.v)-(b.v-a.v)*(c.u-a.u);
  if(abs(det)<1.e-10f)continue;
  V x=(e*(c.v-a.v)-f*(b.v-a.v))/det,y=(f*(b.u-a.u)-e*(c.u-a.u))/det;
  for(int m:{i,j,k}){tang[m]=tang[m]+x;bitan[m]=bitan[m]+y;}
 }
 vector<Tangent> result;result.reserve(n);
 for(size_t i=0;i<n;++i){
  V norm=s.norms[i],t=tang[i];t=(t-norm*norm.dot(t)).unit();
  if(t.length()<.5f)t=norm.cross(abs(norm.y)>.9f?Z:Y).unit();
  result.push_back({t.x,t.y,t.z,norm.cross(t).dot(bitan[i])<0?-1.f:1.f});
 }
 return result;
}
bool pbrMat(const string& m){
 if(m=="halle"||m=="uniformstoff"||m=="handschuh")return true;
 for(const char* x:{"asphalt","pflaster","stein","platte","rasen","klinker","kies","rinde","putz","stoff","leder","mosaik","beton","plattenweg","sandstein","holz","auflage","dach"})if(m==x)return true;
 return false;
}
using Model=std::map<string,Surface>;
std::map<string,Model> scene;
vector<Rect> bounds;
struct Crossing{float x,z,w,d;};
vector<Crossing> crossings;
struct Instance{V pos;float angle;V scl;};
std::map<string,vector<Instance>> copies;
void place(const string& group,V p,float yaw=0,V scale={1,1,1}){copies[group].push_back({p,yaw,scale});}
Model* mesh=nullptr;
void model(string name){mesh=&scene[name];}
void block(float x,float z,float w,float d,float top=50.f){bounds.push_back({x,z,w,d,top});}
void roundBlock(float x,float z,float radius,float top=50.f){
 bounds.push_back({x,z,2*radius,2*radius,top,radius});
}
void quad(V a,V b,V c,V d,C col,const string &mat="base",float u=1,float v=1,float offset=0,float t=0,float ao=1,V normal={}){
 auto &s=(*mesh)[mat];int i=(int)s.verts.size();
 V n=normal.length()>.5f?normal:(b-a).cross(d-a).unit();
 s.add(a,n,col*ao,{offset,v+t});s.add(b,n,col*ao,{offset+u,v+t});
 s.add(c,n,col,{offset+u,t});s.add(d,n,col,{offset,t});
 s.indices.insert(s.indices.end(),{i,i+2,i+1,i,i+3,i+2});
}
void tri(V a,V b,V c,C col,const string &mat="base"){
 auto &s=(*mesh)[mat];int i=(int)s.verts.size();V n=(b-a).cross(c-a).unit();
 s.add(a,n,col,{0,1});s.add(b,n,col,{1,1});s.add(c,n,col,{.5f,0});
 s.indices.insert(s.indices.end(),{i,i+2,i+1});
}
void panel(V p,V h,V v,C col,const string& m="base",float u=1,float t=1,float ao=1){
 if(m=="fahrbahnfarbe"){
  // Abstand zur nächsten Kante in Metern, an der Mittelachse geteilt.
  // Dadurch bekommt der kurze Querstrich dieselbe Lackkante wie die Fahrspur.
  if(h.length()<v.length()){V old=h;h=v;v=-old;}
  float r=.5f*v.length();V n=h.cross(v).unit(),a=p-h*.5f-v*.5f;
  auto &s=(*mesh)[m];int i=static_cast<int>(s.verts.size());
  for(V q:{a,a+h,a+h+v,a+v})s.add(q,n,col,{0,r});
  V mid=h*.5f-h.unit()*r;
  s.add(p-mid,n,col,{r,r});s.add(p+mid,n,col,{r,r});
  s.indices.insert(s.indices.end(),{i,i+5,i+1,i+1,i+5,i+2,i+2,i+4,i+3,i+3,i+4,i});
  if(mid.length()>.0001f)s.indices.insert(s.indices.end(),{i,i+4,i+5,i+2,i+5,i+4});
  return;
 }
 V a=p-h*.5f-v*.5f;quad(a,a+h,a+h+v,a+v,col,m,u,t,0,0,ao);
}
void cuboid(V p,V dx,V dy,V dz,C c,const string& m="base",float texel=0,float ao=.91f){
 V x=dx*.5f,y=dy*.5f,z=dz*.5f;
 float u=texel?dx.length()/texel:1,v=texel?dy.length()/texel:1,w=texel?dz.length()/texel:1;
 panel(p+z,dx,dy,c,m,u,v,ao);panel(p-z,-dx,dy,c,m,u,v,ao);
 panel(p+x,-dz,dy,c,m,w,v,ao);panel(p-x,dz,dy,c,m,w,v,ao);
 panel(p+y,dx,-dz,c,m,u,w);panel(p-y,dx,dz,c*.76f,m,u,w);
}
void box(V p,V size,C c,const string& m="base",float texel=0,float ao=.91f){cuboid(p,X*size.x,Y*size.y,Z*size.z,c,m,texel,ao);}
void solid(V p,V size,C c,const string& m="base",float texel=0,float ao=.91f){box(p,size,c,m,texel,ao);block(p.x,p.z,size.x,size.z,p.y+.5f*size.y);}
// Begehbare Flächen im Gebäude. Das Material "platte" kommt
// auch an Fassaden vor und ist allein noch kein Höhenmerkmal.
struct Floor { V center; float width,depth; };
vector<Floor> flooring;
void floorAt(float x,float z,float w,float d,C c,const string& m="base",float scale=1,float y=0){
 if(m=="platte")flooring.push_back({{x,y,z},w,d});
 panel({x,y,z},X*w,-Z*d,c,m,w/scale,d/scale);
}
// Aus derselben Maßangabe entstehen die Farbe und das Sichtfeld des Verkehrs.
void zebra(V p,V h,float size,float gap,float stripe,C col){
 V f=h.cross(Y);
 float total=10*gap+stripe;
 crossings.push_back({p.x,p.z,abs(h.x)*size+abs(f.x)*total,abs(h.z)*size+abs(f.z)*total});
 for(int j=-5;j<=5;j++)panel(p+f*(j*gap),h*size,-f*stripe,col,"fahrbahnfarbe");
}
void rod(V a,V b,float w,float h,C col,const string& mat="base"){
 V x=b-a,z=x.cross(abs(x.unit().y)>.95f?Z:Y).unit()*w;
 cuboid((a+b)*.5f,x,z.cross(x).unit()*h,z,col,mat);
}
void tube(V a,V b,float r,float R,C col,int seg=10,const string& mat="base",bool caps=true,float ao=.85f){
 V axis=(b-a).unit();if(axis.length()<.5f)return;
 V x=axis.cross(abs(axis.y)>.96f?Z:Y).unit(),z=x.cross(axis);
 Surface &s=(*mesh)[mat];int i=s.verts.size();
 for(int k=0;k<=seg;k++){
  float t=float(k)/seg,u=t*tau;V e=x*cos(u)+z*sin(u),n=(e*(b-a).length()+axis*(r-R)).unit();
  s.add(a+e*r,n,col*ao,{t,1});s.add(b+e*R,n,col,{t,0});
  if(k){int j=i+(k-1)*2;s.indices.insert(s.indices.end(),{j,j+3,j+1,j,j+2,j+3});}
 }
 if(caps)for(int k=0;k<seg;k++){
  float f=tau/seg;V p=x*cos(f*k)+z*sin(f*k),q=x*cos(f*(k+1))+z*sin(f*(k+1));
  tri(a,a+p*r,a+q*r,col*ao,mat);tri(b,b+q*R,b+p*R,col,mat);
 }
}
void cyl(V p,float r,float height,C c,int seg=20,const string &mat="base"){tube(p-Y*(height/2),p+Y*(height/2),r,r,c,seg,mat);}
void ball(V p,V size,C col,int seg=10,int rings=6,const string& mat="base",float rough=0){
 auto &s=(*mesh)[mat];int start=s.verts.size();
 for(int j=0;j<=rings;j++)for(int i=0;i<=seg;i++){
  float v=float(j)/rings,u=float(i)/seg,f=(v-.5f)*pi,t=u*tau;
  V a={sin(t)*cos(f),sin(f),cos(t)*cos(f)};
  float q=rough&&i&&i<seg&&j&&j<rings?randomf(1-rough,1+rough):1;
  s.add(p+V{a.x*size.x,a.y*size.y,a.z*size.z}*q,V{a.x/size.x,a.y/size.y,a.z/size.z}.unit(),col*((.65f+.35f*v)*q),{u,1-v});
  if(i&&j){int k=start+(j-1)*(seg+1)+i-1;s.indices.insert(s.indices.end(),{k,k+seg+2,k+1,k,k+seg+1,k+seg+2});}
 }
}
void spot(float x,float z,float w,float d,float opacity=.75f,float y=.025f){
 panel({x,y,z},X*w,-Z*d,C(1,1,1,opacity),"shade");
}
void printString(std::ofstream& file,const string& s){uint32_t n=s.size();file.write((char*)&n,4);file.write(s.data(),n);}
template<typename T>void arrayOut(std::ofstream& file,const vector<T> &data){file.write((char*)data.data(),data.size()*sizeof(T));}
// Über getrennte UV-Inseln hinweg glätten, Zierkanten bleiben scharf.
// Der Aufwand fällt nur beim Erstellen der Geometrie an.
void polished(Surface& s){
 std::map<std::array<int,3>,vector<int>> groups;
 for(int i=0;i<int(s.verts.size());++i){
  auto p=s.verts[i];
  groups[{int(lround(p.x*20000)),int(lround(p.y*20000)),int(lround(p.z*20000))}].push_back(i);
 }
 vector<V> normals=s.norms;
 for(auto& [key,corner]:groups){
  if(corner.size()<2)continue;
  for(int i:corner){
   V sum={};V n=normals[i];
   for(int j:corner)if(n.dot(normals[j])>.813f)sum=sum+normals[j];
   if(sum.length()>.5f)s.norms[i]=sum.unit();
  }
 }
}
// Die Formgeneratoren erzeugen zunächst einzelne Flächen. Zusammenlegen
// erst nach Normalen und Raumlicht. Nur bitgleiche Attribute dürfen sich
// einen Index teilen. Materialien mit separaten Tangenten bleiben unverändert.
void index_surface(Surface& src){
 struct Corner{V p,n; C light; UV uv;};
 static_assert(sizeof(Corner)==48);
 using Key=std::array<uint32_t,12>;
 std::map<Key,int> ids;
 Surface dst;
 dst.indices.reserve(src.indices.size());
 for(auto i:src.indices){
  Corner p{src.verts[i],src.norms[i],src.cols[i],src.uv[i]};
  auto [entry,fresh]=ids.try_emplace(std::bit_cast<Key>(p),static_cast<int>(dst.verts.size()));
  if(fresh)dst.add(p.p,p.n,p.light,p.uv);
  dst.indices.push_back(entry->second);
 }
 src=std::move(dst);
}
void saveWorld(const string& path){
 std::ofstream file(path,std::ios::binary);
 if(!file)throw std::runtime_error("Ausgabedatei nicht gefunden");
 auto count=[&](uint32_t n){file.write((char*)&n,4);};
 count(0x4e573035);count(bounds.size());arrayOut(file,bounds);
 count(scene.size());size_t tris=0;
 for(auto& [key,model]:scene){
  printString(file,key);count(model.size());size_t n=0;
  for(auto& [mat,s]:model){
   if(mat=="lack"||mat=="autoglas"||mat=="velours"||mat=="zierleiste")polished(s);
   if(mat=="leder"||mat=="stoff"){
    float q=mat=="leder"?.157f:.267f;
    for(auto& uv:s.uv){uv.u*=q;uv.v*=q;}
   }
   if(!pbrMat(mat))index_surface(s);
   printString(file,mat);count(s.verts.size());count(s.indices.size());
   arrayOut(file,s.verts);arrayOut(file,s.norms);arrayOut(file,s.cols);arrayOut(file,s.uv);arrayOut(file,s.indices);
   bool has=pbrMat(mat),aux=!s.uv2.empty();
   if(aux&&s.uv2.size()!=s.verts.size())throw std::runtime_error("Lichtkoordinaten fehlen");
   count(int(has)+2*int(aux));
   if(has)arrayOut(file,tangents(s));
   if(aux)arrayOut(file,s.uv2);
   n+=s.indices.size()/3;
  }
  tris+=n;std::cout<<key<<" "<<n<<" tris, "<<model.size()<<" batches\n";
 }
 count(copies.size());
 for(auto& [key,group]:copies){printString(file,key);count(group.size());arrayOut(file,group);}
 count(crossings.size());arrayOut(file,crossings);
 std::cout<<tris<<" Dreiecke, "<<bounds.size()<<" Hindernisse, "<<file.tellp()<<" Bytes\n";
}
const C white=0xffffff,metal=0xa7b0b4,steel=0x46525b,iron=0x303d48,coal=0x152536,black=0x0f1822,
 petrol=0x006374,red=0xe83e42,gold=0xd6ac53,glass=0x5d99bc,stone=0xc9c7bc,milk=0xe9ebea;
