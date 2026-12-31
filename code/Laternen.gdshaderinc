// Weltkoordinaten der Leuchten. Ein Texel pro Vier-Meter-Feld enthält
// Beginn und Anzahl der benachbarten Lichtquellen. Danach folgen die
// Positionen im selben Puffer. Die Tabelle entsteht in Laternen.hpp.
uniform sampler2D laternen:filter_nearest,repeat_disable;

vec3 strassenlampe(vec3 punkt,vec3 look,vec3 rgb,vec2 normalmap,vec4 pore,float wet,float ao){
 vec2 uv=punkt.xz+vec2(256.,231.);
 ivec2 cell=ivec2(floor(uv*.25));
 if(any(lessThan(cell,ivec2(0))) || any(greaterThan(cell,ivec2(127))))return vec3(0.);
 vec2 window=texelFetch(laternen,cell,0).rg;
 int n=int(window.y);
 if(n==0)return vec3(0.);
 vec3 eye=normalize(look);
 vec2 slope=(normalmap-.5)*mix(.536,.057,wet)+(pore.ar-.5)*mix(.113,.041,wet);
 vec3 facing=normalize(vec3(slope.x,1.,-slope.y));
 vec2 axis=eye.xz/max(.001,length(eye.xz));
 float shine=.0;
 float value=.0;
 for(int i=0;i<32;i++){
  if(i>=n)break;
  int p=int(window.x)+i;
  vec4 emitter=texelFetch(laternen,ivec2(p%128,p/128),0);
  vec3 ray=emitter.xyz-punkt;
  float r2=dot(ray.xz,ray.xz);
  if(r2>=185.640625)continue;
  float y2=ray.y*ray.y;
  float rim=1.-smoothstep(68.,185.640625,r2);
  float level=(y2/(y2+r2))*rim*emitter.w;
  vec3 l=normalize(ray);
  value+=level*dot(facing,l)*(.163+.837*level);
  // Die Leuchtfläche spiegelt sich entlang der Blickrichtung als
  // länglicher Reflex. Eine trockene Fläche streut das Licht breit.
  if(wet>.01){
   vec3 halfway=l+eye;
   vec2 offset=halfway.xz/max(.001,halfway.y)-facing.xz;
   float u=dot(offset,axis);
   float v=dot(offset,vec2(axis.y,-axis.x));
   float width=1.+wet*wet*3.23;
   float q=1./(1.+(u*u*5.42+v*v*18.61)*width);
   shine+=q*q*level;
  }
 }
 vec3 warm=vec3(1.,.691,.394);
 float surface=clamp(.895+.219*(pore.a-.5)+.192*(pore.r-.5),.718,1.116);
 vec3 diffuse=vec3(.039)+min(vec3(.615),rgb)*1.58;
 float gloss=wet*(.422+1.695*wet)*(.78+.823*pow(1.-clamp(eye.y,.0,1.),2.));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 diffuse=vec3(.079)+rgb*.635;
 gloss*=.681;
 warm=vec3(1.,.809,.593);
#endif
 return warm*(surface*value*diffuse+shine*gloss)*(.284+.716*ao);
}
