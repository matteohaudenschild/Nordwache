shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform float staerke=0.;
uniform float innen=0.;
uniform float spaet=0.;
uniform float fluss=0.;
uniform vec3 fahrt;
uniform vec3 drehung;
uniform sampler2D dach:repeat_disable,filter_nearest;
uniform sampler2D licht:repeat_disable,filter_linear;
varying flat vec4 farbe;
void vertex(){
 vec3 seed=INSTANCE_CUSTOM.xyz;
 float v=INSTANCE_CUSTOM.w;
 vec3 box=vec3(19.2,8.74,19.2);
 vec3 drift=vec3(.69+v*.78,-7.2-v*4.2,-.81);
 // Genaue ganze Umläufe nach 256 s. Damit ändert der Zeitüberlauf
 // weder die räumliche Verteilung noch die Fallgeschwindigkeit.
 drift=round(drift*(256./box))*(box/256.);
 vec3 center=CAMERA_POSITION_WORLD;
 vec3 offset=mod(seed*box+drift*fluss-center+.5*box,box)-.5*box;
 vec3 position=center+offset;
 float d=length(offset);
 vec2 address=(position.xz+vec2(256.,231.))/512.;
 float roof=textureLod(dach,address,0.).x*25.5;
 float near_limit=.475+innen*1.216;
 float visible=smoothstep(near_limit,near_limit+1.151,d)*(1.-smoothstep(6.26,9.49,d));
 visible*=1.-smoothstep(3.616,4.359,abs(offset.y));
 visible*=smoothstep(.019,.208,position.y-roof);
 if(visible<.003){
  POSITION=vec4(0.,0.,2.,1.);
  farbe=vec4(0.);
 }else{
  vec3 ray=offset/d;
  vec3 relative=drift-fahrt-cross(drehung,offset);
  vec3 lateral=relative-ray*dot(ray,relative);
  float speed=length(lateral);
  vec3 along=lateral/max(.0001,speed);
  vec3 across=cross(ray,along);
  float shutter=.0079+.0076*seed.x;
  float diameter=.0012+.0029*v;
  float defocus=.0046*(1.-smoothstep(.671,2.1,d));
  float width=max(d*.00227,diameter)+defocus;
  float extension=max(width,shutter*speed);
  float len=clamp(extension,.004,.362);
  vec3 pos=position+across*VERTEX.x*width+along*VERTEX.y*len;
  POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(pos,1.);
  float light=textureLod(licht,address,1.).g*spaet;
  vec3 grey=mix(vec3(.797,.858,.927),vec3(.521,.604,.712),spaet);
  vec3 tint=mix(grey,vec3(1.,.839,.586),light);
  float power=(.254+.346*v)*(.322+.678*min(1.,.136/len));
  power*=min(1.,1.32*diameter/width)*(.868+light*.845);
  farbe=vec4(nordfarbe(tint),visible*staerke*power);
 }
}
void fragment(){
 vec2 p=abs(UV*2.-1.);
 float width=1.-smoothstep(.104,.968,p.x);
 float height=1.-smoothstep(.299,1.,p.y);
 ALBEDO=farbe.rgb;
 ALPHA=farbe.a*width*height;
}
