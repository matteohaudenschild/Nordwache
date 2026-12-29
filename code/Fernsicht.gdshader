shader_type spatial;
render_mode unshaded,cull_back;
#include "res://code/Farbraum.gdshaderinc"
uniform float spaet=0.;
uniform vec3 sonnenseite=vec3(-.6,.72,.3);
uniform float regen=0.;
varying vec3 tint;
void vertex(){
 vec3 n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float sun=max(.0,dot(n,sonnenseite));
 float occlusion=.81+.19*smoothstep(.15,2.3,wp.y);
 vec3 day=vec3(.482,.512,.563)+vec3(.121)*max(0.,n.y)+sun*vec3(.425,.4,.32);
 vec3 night=vec3(.271,.302,.383)+sun*vec3(.325,.224,.151);
 tint=COLOR.rgb*mix(day,night,spaet)*occlusion*(1.-regen*.169);
 if(COLOR.a<.85){
  float up=clamp(wp.y*.083,0.,1.);
  tint+=vec3(.116,.161,.192)*up*(1.-.7*spaet);
  tint+=spaet*vec3(.255,.138,.049)*step(.3,fract(UV.x*91.7+.033*wp.y));
 }
}
void fragment(){ALBEDO=tint; ALBEDO=nordfarbe(ALBEDO);
}
