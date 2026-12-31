shader_type spatial;
render_mode cull_back, specular_schlick_ggx, diffuse_burley;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D marke:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform float sende=.0;
void fragment(){
 vec3 c=nordfarbe(COLOR.rgb);
 bool metal=UV2.x>.5 && UV2.x<1.5;
 float rim=1.-clamp(dot(NORMAL,VIEW),.0,1.);
 if(UV2.x>2.5){
  vec3 led=mix(nordfarbe(vec3(.051,.571,.358)),nordfarbe(vec3(1.,.199,.073)),sende);
  c=led*.72;
  EMISSION=led*(.537+1.87*sende);
 }else if(UV2.x>1.5){
  vec4 print=texture(marke,UV);
  c=mix(c,print.rgb,print.a*.953);
 }
 ALBEDO=c;
 METALLIC=metal?.739:.0;
 SPECULAR=metal?.427:.243;
 ROUGHNESS=metal?.332:.647-rim*.145;
}
