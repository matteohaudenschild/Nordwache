shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
uniform sampler2D farbe : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D arm : repeat_enable, filter_linear_mipmap;
uniform vec3 pegel = vec3(1.);
uniform float staerke = 0.7;
uniform float rauheit = .9;
uniform float masse = 0.;
uniform float korn = 0.;
uniform sampler2D licht : repeat_disable, filter_linear_mipmap;
uniform float strasse=0.;
uniform float spaet=0.;
uniform bool lokal=false;
uniform float regen=0.;
uniform float spiegel=0.;
uniform float nass=0.;
uniform sampler2D nassbild: source_color, repeat_disable, filter_linear;
varying vec3 world;
varying float auf;


void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 auf=clamp((MODEL_NORMAL_MATRIX*NORMAL).y,0.,1.);
}
vec2 tropfen(vec2 p,float t){
 vec2 cell=floor(p);
 float seed=fract(sin(dot(cell,vec2(12.69,52.715)))*624.212);
 float u=fract(t*1.019+seed);
 vec2 d=fract(p)-.5+vec2(.144*sin(seed*16.),.17*cos(seed*50.));
 float v=length(d)-u*.361;
 return d*max(0.,1.-abs(v)*26.)*(1.-u)*step(.26,seed);
}
void fragment(){
 vec3 grund=texture(farbe,UV).rgb;
 vec3 kan=texture(arm,UV).rgb;
 vec3 rgb=grund*pegel*COLOR.rgb;
 if(korn>.001){
  vec3 fleck=texture(farbe,world.xz*.052+world.yy*.13).rgb;
  float variation=dot((fleck)*pegel,vec3(.31,.53,.16));
  rgb*=clamp(1.+korn*(variation-masse),.7,1.34);
 }
 float r=0.;
 vec3 surface=texture(relief,UV).rgb;
 float wet=0.;
 if (!lokal) {
  vec4 plan=texture(licht,(world.xz+vec2(256.,231.))/512.);
  float ground=1.-smoothstep(.2,2.4,world.y);
  float occlusion=1.-(1.-plan.r)*ground;
  float indirect=1.-plan.a*.36*(1.-spaet)*ground*auf;
  rgb*=occlusion*indirect;
  float light=plan.g*ground*spaet;
  EMISSION=light*vec3(1.,.693,.318)*(.045+rgb*.478);
  r=plan.b*strasse*auf;
  rgb*=1.-r*.184;
  if (regen>.01 && auf>.6 && nass>.05 && world.y<.34) {
   vec3 path=world-CAMERA_POSITION_WORLD;
   float fresnel=pow(1.-clamp(-normalize(path).y,.0,1.),2.);
   vec2 noise=texture(farbe,world.xz*.137+vec2(.284,.217)).rg;
   float pool=smoothstep(.764,1.021,dot(noise*pegel.rg,vec2(.484,.526))-.063*r);
   wet=nass*regen*(.431+.569*pool);
   vec2 ripple=tropfen(world.xz*1.84,TIME*1.16);
   vec2 bump=(surface.rg-.5)*mix(.21,.036,pool)+ripple*.067;
   vec2 uv=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
   vec3 image=mix(vec3(.424,.513,.597),vec3(.278,.252,.324),spaet);
   if (spiegel>.5) image=texture(nassbild,clamp(uv+bump,vec2(.008),vec2(.992))).rgb;
   float amount=wet*(.123+.552*fresnel+.123*pool);
   EMISSION+=(image*amount+vec3(.12,.134,.18)*wet*.174)*occlusion+light*vec3(.216,.155,.066);
   rgb*=1.-wet*.471;
   surface.rg+=ripple*.39;
  }
 }
 ALBEDO=min(rgb,vec3(.985))*mix(.65,1.,kan.r);
 NORMAL_MAP=surface;
 NORMAL_MAP_DEPTH=staerke;
 ROUGHNESS=clamp(kan.g*rauheit-r*.131-wet*.423,.19,.99);
 SPECULAR=.29;
 AO=kan.r;
}
