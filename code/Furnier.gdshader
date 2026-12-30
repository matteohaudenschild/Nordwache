shader_type spatial;
// Lackiertes Furnier. Die Maserung aus der Aufnahme bleibt in beiden
// Renderern im gleichen Farbraum, die Tönung erfolgt vor der Beleuchtung.
render_mode cull_back, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D farbe : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D umgebung : repeat_disable, filter_linear_mipmap_anisotropic;
uniform bool leder=false;
varying vec3 pos;
void vertex(){pos=VERTEX;}
void fragment(){
 vec2 uv=leder?UV:UV.yx;
 vec3 t=texture(farbe,uv).rgb;
 vec3 props=texture(arm,uv).rgb;
 vec3 tint=t*vec3(1.17,1.67,2.38)+t.rrr*vec3(1.01,1.14,.91);
 vec2 pult=(pos.xz-vec2(10.41,10.8))/vec2(4.85,.968)+.5;
 float local_ao=texture(umgebung,pult).r;
 float factor=smoothstep(.907,.9124,pos.y);
 float occlusion=mix(1.,local_ao,factor);
 if(leder)tint=t*vec3(1.29,1.39,1.51);
 ALBEDO=nordfarbe(min(vec3(.94),tint)*COLOR.rgb*mix(.36,1.,occlusion));
 vec3 bump=texture(relief,uv).rgb;
 NORMAL_MAP=leder?bump:bump.grb;
 NORMAL_MAP_DEPTH=leder?.98:.56;
 AO=props.r*occlusion;
 SPECULAR=.36*occlusion;
 ROUGHNESS=leder?.83:clamp(.24+props.g*.52,.24,.71);
 CLEARCOAT=leder?.0:.085*occlusion;
 CLEARCOAT_ROUGHNESS=.49;
}
