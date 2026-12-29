shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform float spaet=0.;
varying float ao;
void vertex(){
 vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float h=max(.0,VERTEX.y);
 float wave=sin(TIME*2.+world.x*4.+world.z)+.42*sin(TIME*5.4-world.z*17.);
 VERTEX.xz+=vec2(.123,.077)*wave*h*smoothstep(.03,.151,h);
 ao=.37+.63*smoothstep(.0,.109,h);
 if(h<.046)ao=max(ao,.771);
 NORMAL=vec3(0.,1.,0.);
}
void fragment(){
 vec3 c=COLOR.rgb*mix(vec3(.64,.684,.767),vec3(.961,1.,1.04),ao);
 ALBEDO=c;
 EMISSION=c*mix(.065,.024,spaet);
 ROUGHNESS=.851;
 ALBEDO=nordfarbe(ALBEDO);
 EMISSION=nordfarbe(EMISSION);
}
