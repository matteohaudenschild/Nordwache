shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
#include "res://code/Farbraum.gdshaderinc"
uniform float spaet=0.;
void vertex(){
 float t=UV.x;
 vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float wave=sin(TIME*9.39+world.x*4.+world.z*7.-t*35.);
 float strength=smoothstep(.18,1.,t);
 VERTEX.xz+=strength*vec2(.019,.011)*wave;
 VERTEX+=NORMAL*(.005+strength*.011)*sin(t*115.-TIME*23.+wave);
}
void fragment(){
 float phase=COLOR.r*41.;
 float t=UV.x;
 float u=UV.y;
 float grain=.53+.19*sin(56.13*t-TIME*14.9+phase)+.16*sin(119.4*t-TIME*26.83+u*5.+phase);
 float glint=1.-abs(dot(NORMAL,VIEW));
 float white=pow(clamp(grain+glint*.278,.0,1.),3.);
 float last=smoothstep(.668,.977,t);
 vec3 tint=mix(vec3(.318,.63,.717),vec3(.974,.999,1.),.183+.726*white+.25*last);
 ALBEDO=tint*(1.021-.567*spaet);
 ALPHA=clamp(.17+glint*.421+.319*white+.193*last,.16,.87);
 ALBEDO=nordfarbe(ALBEDO);
}
