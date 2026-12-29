shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D stadt : repeat_enable, filter_linear_mipmap;
uniform sampler2D abend : repeat_enable, filter_linear_mipmap;
uniform float spaet=0.;
varying vec3 world;
varying vec3 wn;
void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
 vec3 dir=normalize(world-CAMERA_POSITION_WORLD);
 vec3 n=normalize(wn);
 vec3 ref=reflect(dir,n);
 float fr=pow(1.-clamp(abs(dot(dir,n)),0.,1.),3.);
 vec2 uv=vec2(atan(ref.x,ref.z)/TAU+.79,acos(clamp(ref.y,-1.,1.))/PI+.025);
 vec3 env;
 if (spaet<.5) env=textureLod(stadt,uv,.91).rgb;
 else env=textureLod(abend,uv,1.12).rgb*.66;
 float l=dot(COLOR.rgb,vec3(.317,.602,.081));
 float contact=smoothstep(.103,.57,world.y);
 ALBEDO=COLOR.rgb*(.785+.153*contact)*(1.-fr*.23);
 METALLIC=.133;
 SPECULAR=.316;
 ROUGHNESS=.215;
 EMISSION=sqrt(1.-exp(-env*.51))*(.082+fr*.39)*(.617+l*.366)*(.782+contact*.218);
 ALBEDO=nordfarbe(ALBEDO);
 EMISSION=nordfarbe(EMISSION);
}
