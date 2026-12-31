shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
#include "res://code/Kronenwechsel.gdshaderinc"
uniform bool stamm=false;
uniform sampler2D farbe : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D kombi : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform bool struktur=false;
uniform bool rinde=false;
uniform float regen=0.;
uniform float spaet=0.;
varying float h;
void vertex(){
 h=VERTEX.y;
 fern=.0;
 if(stamm)fern=kronenanteil(kronenabstand(MODEL_MATRIX[3].xyz,CAMERA_POSITION_WORLD,length(MODEL_MATRIX[1].xyz)));
}
void fragment(){
 if(stamm&&fern>laubraster(FRAGCOORD.xy))discard;
 vec3 basic=texture(farbe,UV).rgb*COLOR.rgb;
 vec3 arm=texture(kombi,UV).rgb;
 float wet=regen*.354;
 float soil=smoothstep(-.037,.23,h);
 float occ=mix(.81,1.,arm.r);
 float a=clamp(arm.g*UV2.x,.126,1.);
 float metal=clamp(arm.b*UV2.y,.0,1.);
 ALBEDO=basic*mix(.694,1.,soil)*occ*(1.-wet*.373);
 ROUGHNESS=mix(a,max(.143,a*.291),wet);
 METALLIC=metal;
 SPECULAR=rinde?.143:.291;
 AO=occ;
 if(struktur){
  NORMAL_MAP=texture(relief,UV).rgb;
  NORMAL_MAP_DEPTH=rinde?.844:.691;
 }
 if(rinde){
  ALBEDO*=vec3(1.056,.985,.941);
  EMISSION=basic*.058*(1.-spaet*.731);
 }
}
