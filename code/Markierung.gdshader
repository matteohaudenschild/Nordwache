shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D patina:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D licht:repeat_disable,filter_linear_mipmap;
uniform sampler2D splitt:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D relief:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform float spaet=0.;
uniform float regen=0.;
uniform float spiegel=0.;
const float nass=1.;
uniform sampler2D nassbild:source_color,repeat_disable,filter_linear;
#include "res://code/Spiegelort.gdshaderinc"
varying vec3 world;
#include "res://code/Wasserfilm.gdshaderinc"
#include "res://code/Laternen.gdshaderinc"
void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 spiegelpunkt=spiegele(vec3(world.x,-.018,world.z));
}
void fragment(){
 vec4 detail=texture(patina,world.xz/16.);
 vec4 plan=texture(licht,(world.xz+vec2(256.,231.))/512.);
 vec2 uv=world.xz*.323;
 vec3 surface=texture(relief,uv).rgb;
 // Gebrochene Körnung zwischen 2 und 8 mm. UV.x kodiert den Abstand zur Kante.
 float grain=texture(splitt,uv).g;
 float mottle=texture(splitt,world.zx*vec2(-.105,.105)+.47).g;
 float edge=1.-smoothstep(.0,.012+.008*detail.r,UV.x);
 float wear=clamp(.19*plan.b+.14*(.56-detail.r)+.29*(.55-detail.a),-.094,.33);
 float pigment=smoothstep(.316,.413,grain+(mottle-.51)*.41-.366*wear-edge*.079);
 float chips=smoothstep(.002,.009,UV.x+.023*(mottle-.5)+.011*(detail.a-.48));
 float coverage=mix(.265,.894,pigment)*(1.-wear)*(1.-.86*detail.g)*(.294+.706*chips);
 float light=plan.g*spaet;
 float shade=plan.r*(1.-plan.a*.36*(1.-spaet));
 vec3 base=vec3(.373,.377,.386)*(.962+1.6*(grain-.51));
 vec3 coat=COLOR.rgb*(.918+.472*(grain-.51)+.23*(mottle-.51));
 vec3 rgb=mix(nordfarbe(base),nordfarbe(coat),clamp(coverage,.0,1.))*shade;
 surface.rg=mix(surface.rg,vec2(.5),.214+.204*coverage);
 EMISSION=light*vec3(1.,.693,.318)*(.045+rgb*.478)*.167;
 float wet=0.;
 if(regen>.01)EMISSION+=wasserfilm(world-CAMERA_POSITION_WORLD,detail,plan.b,light,plan.r,rgb,surface,wet);
 if(spaet>.001)EMISSION+=strassenlampe(world,CAMERA_POSITION_WORLD-world,rgb,surface.rg,detail,wet,plan.r)*spaet;
 ALBEDO=rgb;
 NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(surface.x-.5,.717,.5-surface.y));
 ROUGHNESS=clamp(.767-.074*coverage-.387*wet-.05*plan.b,.205,.94);
 SPECULAR=.31;
}
