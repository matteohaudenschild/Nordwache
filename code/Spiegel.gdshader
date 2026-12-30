shader_type spatial;
render_mode unshaded;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D spiegelbild:source_color,repeat_disable,filter_linear;
uniform vec2 ausschnitt;
uniform float seite;
uniform bool eigene_kamera=false;
uniform float aussenspiegel=.485;
uniform float toter_winkel;
void fragment(){
 vec2 uv=vec2(ausschnitt.x+UV.x*ausschnitt.y,UV.y*aussenspiegel+.041);
 if(eigene_kamera){
  vec2 q=vec2(1.-UV.x,UV.y)-.5;
  uv=.5+q*(.974+.07*dot(q,q));
 }
 vec3 image=texture(spiegelbild,uv).rgb;
 vec2 p=UV*2.-1.;
 image*=1.025-.066*dot(p,p);
 image+=nordfarbe(vec3(.007,.012,.017));
 if(toter_winkel>.5){
  vec2 q=(UV-vec2(.5+seite*.321,.244))*vec2(1.92*.485/aussenspiegel,1.);
  float t=max(max(.83*abs(q.x)-.5*q.y,.51*q.y)-.047,-q.y-.104);
  float mask=(1.-smoothstep(.0,.017,t))*(.91-.68*(1.-smoothstep(.0,.01,t+.026)));
  vec3 tint=toter_winkel>1.5?vec3(1.,.181,.037):vec3(1.,.626,.059);
  image=mix(image,nordfarbe(tint),mask);
 }
 ALBEDO=image;
}
