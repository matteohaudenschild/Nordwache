shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
uniform sampler2D stadt : repeat_enable, filter_linear_mipmap;
uniform sampler2D abend : repeat_enable, filter_linear_mipmap;
uniform sampler2D folie : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D profil : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D schilder : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D stern : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D taufilm: repeat_enable, filter_linear_mipmap;
uniform float nummer=0.;
uniform vec4 lackfarbe : source_color = vec4(0.);
uniform float blinker=0.;
uniform bool bewegt=false;
uniform bool rueckwaerts=false;
// x,z = Aufschlagpunkt, zw = maximale Verschiebung in Metern
uniform vec4 falte=vec4(0.);
uniform vec4 knick=vec4(0.);
uniform float spaet=0.0;
uniform float regen=0.0;
uniform float bremsen=0.0;
uniform float an=0.0;
uniform bool dienst=false;
varying vec3 wpos;
varying vec3 wn;
varying vec3 lokal;
varying flat float typ;
varying float schaden;
float dent(inout vec3 p, inout vec3 n, vec4 v){
 if(dot(v.zw,v.zw)<.00001)return 0.;
 vec3 offset=p-vec3(v.x,.579,v.y);
 vec3 delta=vec3(v.z,0.,v.w);
 vec3 h=offset*vec3(1.48,2.52,1.48);
 float bend=max(0.,1.-dot(h,h));
 float crease=.838+.162*sin(1.56+offset.y*48.+dot(offset.xz,vec2(12.,9.)));
 float factor=bend*bend;
 p+=delta*factor*crease;
 n=normalize(n+4.*h*bend*dot(n,delta));
 return factor*length(delta)*6.32;
}
void vertex(){
 schaden=dent(VERTEX,NORMAL,falte);
 schaden+=dent(VERTEX,NORMAL,knick);
 wpos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 lokal=VERTEX;
 typ=floor(UV2.x+.5);
}
vec3 environment_tone(vec3 r,float blur){
 vec2 uv=vec2(atan(r.x,r.z)/TAU+.79,.015+.963*acos(clamp(r.y,-1.,1.))/PI);
 vec3 c;
 if(spaet<.5)c=textureLod(stadt,uv,blur).rgb*vec3(.46,.51,.55);
 else c=textureLod(abend,uv,blur+.35).rgb*vec3(.314,.289,.24);
 return sqrt(max(c,vec3(0.))/(vec3(1.)+c))*(1.-regen*.19);
}
void fragment(){
 vec3 n=normalize(wn);
 vec3 ray=normalize(wpos-CAMERA_POSITION_WORLD);
 vec3 ref=reflect(ray,n);
 float fr=pow(1.-clamp(-dot(ray,n),.0,1.),4.);
 float ao=clamp(UV2.y,.09,1.);
 float lower=smoothstep(.04,.66,wpos.y);
 vec3 c=COLOR.rgb;
 float rough=.64;
 float metal=.0;
 float spec=.27;
 vec3 e=vec3(0.);
 float lamp=bewegt?an:0.;
 bool signal_on=blinker*lokal.x>0. || abs(blinker)==2. || abs(blinker)==4.;
 bool direction=signal_on && (abs(blinker)>2.5 || mod(TIME,.731)<.352);
 if(typ==14.){
  c=texture(stern,UV).rgb;
  metal=.49;
  rough=.212;
 }else if(typ==13.){
  vec2 zone=vec2(mod(nummer,4.),floor(nummer*.25));
  c=texture(schilder,dienst?UV:(zone+clamp(UV,.005,.995))/vec2(4.,16.)).rgb;
  e=c*(.015+.25*lamp*step(.0,lokal.z));
  rough=.319;
 }else
 if (typ==1. || typ==11.) {
  if(typ==11.)c=texture(folie,UV).rgb;
  else if(lackfarbe.a>.5)c=lackfarbe.rgb;
  float beads=0.;
  float near_view=1.-smoothstep(3.,10.,distance(wpos,CAMERA_POSITION_WORLD));
  if(regen>.01 && near_view>.0){
   vec3 rain=texture(taufilm,vec2(lokal.x+.829*lokal.y,lokal.z-.912*lokal.y)*2.12).rgb;
   vec2 wave=(rain.rg-.502)*regen*near_view;
   vec3 u=normalize(cross(n,abs(n.y)>.93?vec3(.8,0.,.2):vec3(0.,1.,0.)));
   n=normalize(n+.692*(u*wave.x+cross(n,u)*wave.y));
   NORMAL=normalize(mat3(VIEW_MATRIX)*n);
   ref=reflect(ray,n);
   fr=pow(1.-clamp(-dot(ray,n),.0,1.),4.);
   beads=rain.b*regen*near_view;
  }
  float coat=(.033+.33*fr)*(.53+.47*lower);
  float reflection=.22+.511*fr+.091*regen;
  vec3 env=environment_tone(ref,.69+1.36*(1.-lower));
  float lum=dot(c,vec3(.247,.615,.138));
  c*=mix(.61,1.,lower)*(1.-coat);
  c*=.884+.047*smoothstep(-.75,.65,n.y);
  c*=mix(1.,.839,smoothstep(.563,.93,lum));
  c*=mix(.79,1.,smoothstep(.2,.8,wpos.y));
  c*=.93+.07*smoothstep(-.09,.16,n.y);
  e=env*reflection*mix(.99,.52,lum)+.032*env.rgb*max(0.,n.y);
  e+=env*beads*.089;
  rough=.184-.061*regen-.048*beads;
  float zenith=max(n.y,0.);
  vec3 rim_color=vec3(.67,.756,.926)*(.159*zenith+.068);
  e+=spaet*(rim_color*(.269+c*.972)+vec3(.139,.099,.051)*max(n.x,0.)*(.142+lum*.653));
  c*=1.-.134*(1.-smoothstep(.162,.485,lokal.y));
  // Dachlack und die tiefen, stärker verschmutzten Bereiche reflektieren unterschiedlich.
  rough+=(1.-lower)*.12;
  spec=.415;
  metal=.231;
 }else if(typ==2.){
  vec3 env=environment_tone(ref,.85);
  c*=.42;
  e=env*vec3(.39,.5,.56)*(.52+fr*.86);
  rough=.16;
  spec=.36;
 }else if(typ==3.){
  vec3 map=texture(profil,UV).rgb;
  c*=.664+.265*lower+.086*(map.g+map.r)-.16*regen;
  c*=1.-.33*max(n.y,0.);
  NORMAL_MAP=map;
  NORMAL_MAP_DEPTH=.67;
  rough=.843-regen*.29;
  spec=.19;
 }else if(typ==4.){
  metal=.783;
  rough=.246;
  spec=.43;
  e=c*environment_tone(ref,1.58)*(.27+.36*fr);
  if(lamp>.5 && lokal.z < -1.78 && lokal.y>.53 && abs(lokal.x)>.349)e+=vec3(.895,.988,1.111)*1.61;
 }else if(typ==5.){
  c=mix(vec3(.852,.907,.991),c,lamp);
  e=(.185+lamp*2.52+(bewegt?.378:0.))*vec3(.908,.964,1.);
  if(direction && abs(lokal.x)>.637)e=vec3(2.94,.76,.048);
  rough=.15;
  metal=.24;
 }else if(typ==6.||typ==7.){
  float lit=typ==7.? .25+.65*lamp+bremsen*1.556: .031+.126*lamp+bremsen*.55;
  e=vec3(1.,.04,.021)*lit+environment_tone(ref,1.84)*(.075+.163*fr);
  if(direction && abs(lokal.x)>.608 && lokal.y>.748)e=vec3(2.91,.713,.029);
  else if(rueckwaerts && abs(lokal.x)<.72 && abs(lokal.x)>.38)e=vec3(1.33,1.297,1.17);
  rough=.196;
  spec=.47;
 }else if(typ==8.){
  if(direction)e=vec3(2.63,.69,.038);
  rough=.21;
 }else if(typ==9.){
  rough=.207;
  e=environment_tone(ref,1.7)*(.055+fr*.188);
 }else if(typ==10.) {
  rough=.817;
  c*=.78;
 }
 if(schaden>.002){
  vec3 q=lokal*vec3(52.,321.,44.);
  float scratch=step(.49,sin(q.y+1.86*sin(q.y*.66)+q.x*.139+q.z*.17)*cos(q.x*.159+q.z*.108));
  float scuff=clamp(schaden*(.576+scratch*.842),0.,1.);
  c=mix(c,vec3(.46,.456,.443)*(.433+scratch*.541),scuff);
  e*=1.-scuff*.833;
  rough=mix(rough,.804,scuff);
 }
 float darken=mix(.63,1.,smoothstep(.032,.19,wpos.y));
 ALBEDO=c*ao*darken;
 EMISSION=e*ao*darken;
 METALLIC=metal;
 SPECULAR=spec;
 ROUGHNESS=rough;
 AO=ao;
}
