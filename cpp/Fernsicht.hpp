#pragma once
#include "Geometrie.hpp"
// Für den Spiegel und den letzten Fassaden-Detailgrad genügt ein gemeinsamer
// Vertexfarb-Puffer pro Straßenblock. Kleine Profile sind dort kleiner als ein Pixel.
namespace Fernsicht{
C tint(C input,const string& name){
 if(name=="fenster")return C(0x5b7286).mix(input,.2f);
 if(name=="glasbuero"||name=="altglas")return C(0x5b7286)*(.812f+.18f*input.b);
 if(name=="stern")return 0x9ca5a8;
 if(name=="laeden")return 0x374349;
 if(name=="scheibe")return 0x54758b;
 if(name=="klinker")return C(0xa28674).mix(input,.37f);
 if(name=="rasen")return 0x50603f;
 if(name=="schacht"||name=="kies")return 0x67696b;
 if(name=="asphalt")return 0x585960;
 if(name=="rinde"||name=="holz")return 0x726556;
 if(name=="putz")return input*.87;
 if(name=="platte"||name=="pflaster"||name=="beton"||name=="stein")return input*.81f;
 return input;
}
void compress(const string &src,const string &dst,float min_area){
 auto &target=scene[dst]["fernfarbe"];
 for(auto &[key,s]:scene[src]){
  if(key=="shade"||key=="schein"||key=="lichtkegel"||key=="wasser")continue;
  vector<int> table(s.verts.size(),-1);
  for(size_t t=0;t<s.indices.size();t+=3){
   V a=s.verts[s.indices[t]],b=s.verts[s.indices[t+1]],c=s.verts[s.indices[t+2]];
   if((b-a).cross(c-a).length()<min_area)continue;
   for(int h=0;h<3;h++){
    int j=s.indices[t+h];
    if(table[j]==-1){
     table[j]=int(target.verts.size());
     C col=tint(s.cols[j],key);
     col.a=(key=="fenster"||key=="glasbuero"||key=="altglas")?.7f:1.f;
     target.add(s.verts[j],s.norms[j],col,s.uv[j]);
    }
    target.indices.push_back(table[j]);
   }
  }
 }
 if(target.indices.empty())scene.erase(dst);
}
void vehicle(int i){
 model("silhouette"+std::to_string(i));
 int colors[]={0x922226,0xbdc3c4,0x243751,0x45535d,0xcacdd1,0xc8d7dc};
 float h=(i==4?2.16f:(i==3?1.57f:1.403f));
 box({0,.538,0},{1.78,.74,4.18},colors[i],"fernfarbe");
 box({0,(.859+h)*.5,.319},{1.552,h-.859,2.944},0x243748,"fernfarbe");
 box({0,h,.354},{1.58,.08,2.918},colors[i],"fernfarbe");
 box({0,.32,0},{1.761,.552,3.54},0x212327,"fernfarbe");
 for(int d:{-1,1}){
  panel({d*.589,.728,-2.102},-X*.414,Y*.129,0xe5e7db,"fernfarbe");
  panel({d*.611,.73,2.102},X*.417,Y*.102,0xdd4a38,"fernfarbe");
 }
}
void build(){
 vector<string> names;
 for(auto& [key,shape]:scene)if(string("HRBQ").find(key.front())!=string::npos)names.push_back(key);
 for(auto &k:names)compress(k,"weit_"+k,.242f);
 for(string k:{"botschaft","stadt","hof","detail","umfeld","park","gruen","fuss","zufahrt","strasse"})
  if(scene.count(k))compress(k,"spiegel_"+k,k=="strasse"?.156f:.091f);
 for(int i=0;i<6;i++)vehicle(i);
}
}
