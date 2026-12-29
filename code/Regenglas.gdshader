shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform float hub=0.;
uniform float spaet=0.;
uniform float offset=0.;
uniform bool fein=true;
uniform bool nass=false;
varying vec3 glass_point;
varying vec3 eye;
varying vec2 p;
void vertex(){
 p=vec2(VERTEX.x,(1.-UV.y)*.990);
 glass_point=VERTEX;
 eye=(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)*mat3(MODEL_MATRIX);
}
float seed(vec2 x){
 vec3 q=fract(x.xyx*vec3(.1031,.1030,.0973));
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float cleared(vec2 q){
 float r=length(q);
 float angle=atan(q.y,q.x)-asin(clamp(.044/max(r,.046),-.97,.97));
 if(r<.082||r>.683||angle<.021||angle>1.536)return 1.;
 float pass=acos(clamp(1.-2.*(angle-.021)/1.515,-1.,1.))/TAU;
 float age=min(fract(hub-pass),fract(hub+pass));
 float wiped=smoothstep(.018,.58,age);
 return .064+wiped*.736+.13*exp(-abs(fract(r*184.)-.5)*16.);
}
vec3 drops(vec2 pos,float time,float humidity){
 vec2 cell=floor(pos);
 vec2 local=fract(pos)-.5;
 float h=seed(cell);
 float r=seed(cell.yx+39.);
 float phase=fract(time*(.61+1.22*h)+r);
 local+=vec2(fract(h*43.)-.5,r-.5)*.597;
 local.y+=h*.163*phase*phase;
 float radius=.089+.134*h;
 vec2 m=local/(radius*vec2(.833,1.066));
 float d=length(m);
 float keep=smoothstep(.051,.193,phase)*(1.-smoothstep(.735,.982,phase))*step(r,humidity*.837);
 float area=1.-smoothstep(.749,1.12,d);
 float spec=1.-smoothstep(.05,.539,length(m-vec2(.11,-.525)));
 float rim=smoothstep(.612,.856,d)*(1.-smoothstep(.857,1.15,d));
 return vec3(keep*area,keep*spec,keep*rim);
}
// Sehr schwache Spiegelung des Armaturenbretts in der schrägen Scheibe.
// Die Blickrichtung ist in Fahrzeugkoordinaten, damit sich die Reflexe
// bei Lenkeinschlag, Fahrbewegung und am Rand der Scheibe mitbewegen.
void fragment(){
 vec3 tint=mix(vec3(.44,.596,.643),vec3(.232,.309,.442),spaet);
 float bottom=1.-smoothstep(.005,.174,p.y);
 float top=smoothstep(.637,.933,p.y);
 float edge=min(min(.795-.154*p.y-abs(p.x),p.y-.014),.939-p.y);
 float socket=length((p-vec2(-.181,.833))*vec2(1.,.693))-.081;
 edge=min(edge,socket);
 float radius=1.-smoothstep(.002,.047,edge);
 float dotmask=length(fract(p*132.)-.5);
 float frit=max(1.-smoothstep(-.001,.005,edge),(1.-smoothstep(.341*radius,.413*radius+.061,dotmask))*radius);
 float opacity=.011+bottom*.095+top*.118;
 if(fein){
  vec3 ray=normalize(glass_point-eye);
  vec3 v=reflect(ray,vec3(0.,-.82892,.55937));
  vec3 panel=glass_point+v*((glass_point.y-.904)/max(.267,-v.y));
  float vent=1.-smoothstep(.019,.032,abs(panel.z+.954));
  float width=1.-smoothstep(.531,.557,abs(panel.x));
  float dash=1.-smoothstep(.077,.132,abs(panel.z+.82));
  float grain=step(.16,fract(panel.x*48.));
  opacity+=((.019+.026*dash)-vent*width*(.022+.021*grain))*smoothstep(-1.06,-.88,panel.z)*(1.-smoothstep(-.712,-.51,panel.z))*(1.-spaet*.572);
 }
 if(nass){
  float moisture=min(cleared(p+vec2(.724,0.)),cleared(p+vec2(.024,0.)));
  vec3 bead=drops(p*56.,offset*.761,moisture);
  if(fein)bead+=drops(p*111.+vec2(4.,3.),offset*1.14,moisture)*.519;
  tint=mix(tint+.09,vec3(.048,.101,.132),clamp(bead.x*.93,0.,1.))+vec3(.816,1.,1.)*(bead.y*1.869+bead.z*.719);
  opacity+=moisture*.026+bead.x*.269+bead.z*.133+bead.y*.498;
 }
 ALBEDO=mix(tint,vec3(.021,.031,.048),frit);
 ALPHA=clamp(opacity+frit,.0,.962);
 ALBEDO=nordfarbe(ALBEDO);
}
