shader_type spatial;
render_mode unshaded, cull_back;
#include "res://code/Farbraum.gdshaderinc"
#include "res://code/Frontglas.gdshaderinc"
uniform sampler2D stadt:repeat_enable,filter_linear_mipmap;
uniform sampler2D abend:repeat_enable,filter_linear_mipmap;
uniform float spaet=.0;
varying vec3 world;
varying vec3 wn;
void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
 vec3 n=normalize(wn);
 vec3 dir=normalize(world-CAMERA_POSITION_WORLD);
 vec3 ray=reflect(dir,n);
 float fr=pow(1.-clamp(abs(dot(dir,n)),.0,1.),3.);
 bool booth=world.z>7.44 && world.z<11.63 && world.x>7.32 && world.x<13.62;
 bool inside=booth && CAMERA_POSITION_WORLD.z<11.59 && CAMERA_POSITION_WORLD.z>7.435 &&
              CAMERA_POSITION_WORLD.x>7.39 && CAMERA_POSITION_WORLD.x<13.54;
 vec2 p=vec2(atan(ray.x,ray.z)/TAU+.79,acos(clamp(ray.y,-1.,1.))/PI+.026);
 vec3 hdr;
 if(spaet<.5)hdr=textureLod(stadt,p,1.44).rgb*vec3(.39,.5,.61);
 else hdr=textureLod(abend,p,1.36).rgb*vec3(.263,.228,.292);
 vec3 source=sqrt(1.-exp(-min(hdr,vec3(48.))));
 float reflectance=.195+.51*fr;
 float seam=0.;
 if(booth){
  reflectance=(inside?.089:.22)+.54*fr;
  if(spiegelung>.0 && abs(world.z-frontmitte.z)<.014 && n.z>.998){
   vec2 local=vec2(fract((world.x-7.51)/1.46),UV.y);
   vec2 bow=(local-.5)*(1.-smoothstep(.12,.64,length(local-.5)));
   vec3 traffic=einfahrt(world,bow*vec2(.0016,.007),CAMERA_POSITION_WORLD,7.86);
   source=mix(source,traffic,spiegelung);
   reflectance+=spiegelung*(.254-.091*spaet);
   seam=(1.-smoothstep(.026,.048,min(local.x,1.-local.x)));
  }
 }
 if(abs(n.y)>.82)reflectance=.25+fr*.42;
 float seal=1.-smoothstep(.001,.009,fensterrand(UV));
 float boundary=max(seam,seal);
 vec3 tint=vec3(.031,.082,.093)*(1.-spaet*.695);
 vec3 glass=source*mix(vec3(.765,.917,.974),vec3(.883,.931,.976),fr)+tint;
 glass=mix(glass,vec3(.065,.098,.118),boundary);
 ALBEDO=nordfarbe(glass);
 ALPHA=clamp(reflectance+boundary*.27,.0,.861);
}
