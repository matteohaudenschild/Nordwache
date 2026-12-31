shader_type spatial;
render_mode cull_back, specular_schlick_ggx, diffuse_burley;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D aufdruck:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform bool stoff=false;
uniform sampler2D bild:source_color,repeat_disable,filter_linear_mipmap_anisotropic;

void fragment(){
 vec2 scale=stoff?vec2(92.,39.2):vec2(84.,60.);
 vec2 xy=abs(UV-.5)*scale;
 float border=min(scale.x*.5-xy.x,scale.y*.5-xy.y);
 vec3 navy=nordfarbe(vec3(.077,.117,.18));
 vec2 uv=clamp((UV-.5)*(stoff?1.012:1.054)+.5,.0,1.);
 vec4 ink=texture(aufdruck,uv);
 vec2 frame=(uv*vec2(672.,480.)-vec2(43.,143.))/vec2(216.,252.);
 vec2 inset=min(frame,vec2(1.)-frame);
 if(!stoff && min(inset.x,inset.y)>.0)ink.rgb=texture(bild,frame).rgb;
 vec2 weave=UV*scale;
 float fade=1.-smoothstep(.25,1.73,length(VERTEX));
 float aa=max(fwidth(border),.12);
 float seam=1.-smoothstep(.142,.306+.62*aa,abs(border-1.42));
 float thread=.5+.5*cos((weave.x+weave.y)*3.93);
 float ridges=sin(dot(weave,vec2(14.6,6.92)))*.5+.5;
 if(UV2.x>1.5){
  ALBEDO=nordfarbe(vec3(.492,.531,.57)+vec3(.236)*smoothstep(.76,1.,UV.y));
  METALLIC=.82;
  ROUGHNESS=.25;
 }else if(UV2.x>.5){
  ALBEDO=stoff?navy:nordfarbe(vec3(.174,.236,.27));
  METALLIC=.0;
  ROUGHNESS=.74;
 }else if(stoff){
  vec3 cloth=mix(navy,ink.rgb,ink.a);
  cloth*=.928+.152*ridges*fade;
  ALBEDO=mix(cloth,nordfarbe(vec3(.32,.435,.514)),seam*(.12+thread*.52*fade));
  ROUGHNESS=.837;
  METALLIC=.0;
 }else{
  vec3 card=mix(nordfarbe(vec3(.59,.648,.697)),ink.rgb,smoothstep(.71-aa,1.34+aa,border));
  ALBEDO=card*(1.-seam*.142);
  ROUGHNESS=.358;
  SPECULAR=.43;
  METALLIC=.0;
 }
}
