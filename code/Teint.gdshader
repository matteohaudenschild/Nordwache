shader_type spatial;
render_mode cull_back, specular_schlick_ggx, diffuse_burley;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D farbe : source_color, filter_linear_mipmap_anisotropic;
uniform float streulicht=.0;
uniform bool auge=false;
uniform vec4 iris:source_color=vec4(.34,.221,.158,1.);
#include "res://code/Braue.gdshaderinc"
#include "res://code/Augen.gdshaderinc"

float korn(vec2 p){
 vec3 v=fract(p.xyx*vec3(.1231,.1159,.0973));
 v+=dot(v,v.yzx+17.361);
 return fract((v.x+v.z)*v.y);
}
void fragment(){
 vec3 c=texture(farbe,UV).rgb;
 vec3 n=normalize(NORMAL);
 float view=clamp(dot(n,VIEW),0.,1.);
 float falloff=1.-view;
 float distance_m=length(VERTEX);
 if(auge){
  vec3 iris_farbe;
  vec3 glanz;
  auge_licht(c,UV,UV2,n,VIEW,distance_m,iris_farbe,glanz);
  ALBEDO=iris_farbe;
  EMISSION=glanz;
  ROUGHNESS=.219;
  SPECULAR=.245;
 }else{
  float cavity=COLOR.r;
  float blocked=1.-COLOR.a;
  float warmth=COLOR.g;
  vec2 zone=UV2;
  float inner=1.-smoothstep(18.,44.,abs(UV2.x));
  zone.y-=mimik.w*(.82+inner*1.56);
  zone.x+=sign(UV2.x)*min(.0,mimik.w)*(-1.61*inner);
  float brow=braue(zone,COLOR.b);
  float grain=0.;
  float fade=1.-smoothstep(.47,1.74,distance_m);
  if(fade>.0){
   vec2 xy=UV*1462.;
   vec2 uv=fract(xy);
   float noise=(korn(floor(xy))-.5);
   float pore=1.-smoothstep(.048,.265,length(uv-vec2(.457+noise*.414,.5+noise*.257)));
   grain=(noise*.062-pore*.084)*fade;
  }
  float contrast=dot(c,vec3(.233,.671,.096));
  c=mix(c,vec3(contrast),.073);
  c*=vec3(.931,.935,.934)*(1.+grain);
  c*=mix(vec3(1.),vec3(.799,.714,.634),cavity);
  c*=mix(vec3(1.),vec3(.389,.298,.269),blocked);
  c*=mix(vec3(1.),vec3(1.104,.955,.922),warmth);
  c=mix(c,ton.rgb*(1.105-brow*.369),brow);
  vec3 scatter=c*vec3(1.21,.893,.742);
  ALBEDO=c;
  EMISSION=scatter*(.041+.069*falloff+.042*warmth)+c*streulicht;
  AO=.621+.379*COLOR.a;
  SPECULAR=(.229-.072*cavity-.077*brow)*(1.-blocked*.661);
  ROUGHNESS=.58+.095*cavity+.066*falloff-grain*.503+.104*brow;
 }
}
