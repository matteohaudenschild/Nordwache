shader_type spatial;
render_mode cull_back, specular_schlick_ggx, diffuse_burley;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D farbe : source_color, filter_linear_mipmap_anisotropic;
uniform float streulicht=.0;
uniform bool auge=false;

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
  // Schmale Reflexe auf der Hornhaut. Auf dem kleinen Kugelnetz wird
  // die Breite mit dem Pixelabstand angehoben, die Energie bleibt begrenzt.
  vec3 ray=reflect(-VIEW,n);
  float diameter=length(fwidth(ray));
  float broad=clamp(diameter*.59,.022,.184);
  vec2 pane=(ray.xy-vec2(-.270,.232))*vec2(.884,1.321);
  float blur=length(pane);
  float glint=1.-smoothstep(.012,.065+broad,blur);
  float secondary=1.-smoothstep(.0,.044+broad,length(pane-vec2(.132,.009)));
  float shine=max(.0,ray.y)*(.083+.064*falloff);
  shine+=(glint*.859+secondary*.266)*(.072/(broad+.054));
  shine*=smoothstep(.45,.82,ray.z)*(1.-smoothstep(1.59,6.11,distance_m));
  float socket=1.-.39*smoothstep(-.017,.327,n.y);
  c*=mix(.54,.91,view)*socket;
  ALBEDO=c;
  EMISSION=c*(.113+.54*streulicht)+nordfarbe(vec3(.837,.913,.969)*shine);
  ROUGHNESS=.23;
  SPECULAR=.352;
 }else{
  // UV2.x beschreibt die Abschattung der Augenhöhlen, UV2.y den
  // weicheren Lichtübergang an Ohrmuscheln, Nasenflügeln und Wangen.
  float cavity=clamp(UV2.x,.0,1.);
  float warmth=clamp(UV2.y,.0,1.);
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
  c*=mix(vec3(1.),vec3(.587,.511,.478),cavity);
  c*=mix(vec3(1.),vec3(1.104,.955,.922),warmth);
  vec3 scatter=c*vec3(1.21,.893,.742);
  ALBEDO=c;
  EMISSION=scatter*(.041+.069*falloff+.042*warmth)+c*streulicht;
  SPECULAR=.213-.075*cavity;
  ROUGHNESS=.601+.095*cavity+.066*falloff-grain*.503;
 }
}
