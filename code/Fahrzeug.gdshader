shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
#include "res://code/Stadtlicht.gdshaderinc"
uniform sampler2D stadt : repeat_enable, filter_linear_mipmap;
uniform sampler2D abend : repeat_enable, filter_linear_mipmap;
uniform sampler2D folie : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D praegeform : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D profil : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D schilder : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D stern : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D taufilm: repeat_enable, filter_linear_mipmap;
uniform sampler2D einsaetze: source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D optik: source_color, repeat_disable, filter_linear_mipmap;
uniform int bauform=0;
uniform vec4 linse=vec4(.440,.740,.704,.041);
uniform vec4 heck=vec4(.470,.882,.398,.142);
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
 vec3 c=nordfarbe(COLOR.rgb);
 float rough=.64;
 float metal=.0;
 float spec=.27;
 vec3 e=vec3(0.);
 float lamp=bewegt?an:0.;
 bool signal_on=blinker*lokal.x>0. || abs(blinker)==2. || abs(blinker)==4.;
 bool direction=signal_on && (abs(blinker)>2.5 || mod(TIME,.731)<.352);
 if(typ==21.){
  // Der geprägte Bereich dreht sich gemeinsam mit dem Rad. Die Lauffläche
  // behält die Profilkarte des Herstellers und ihre eigenen UV-Koordinaten.
  vec3 wall=texture(praegeform,UV).rgb;
  vec2 slope=wall.xy-.5;
  float ring=length(UV-.5);
  float letters=max(.0,wall.z-.386);
  float outer=smoothstep(.384,.482,ring);
  c*=.888+.076*lower+.357*letters-.105*outer-.114*regen;
  c*=1.+dot(slope,vec2(-1.22,-1.33));
  NORMAL_MAP=vec3(wall.xy,1.);
  NORMAL_MAP_DEPTH=.74;
  rough=.826-.217*regen-.168*letters;
  metal=.025;
  spec=.24;
 }else if(typ>=15.){
  // UVs in der jeweiligen Formfläche. Auch Felgen und übernommene
  // Fahrzeuge verwenden denselben Atlas, ohne zusätzliche Zeichenaufrufe.
  vec4 part=texture(einsaetze,UV);
  c=part.rgb;
  if(typ==15.){
   rough=.571-.47*part.a;
   spec=.271;
   metal=.338;
   e=c*(.152+.089*lower);
  }else if(typ==16.){
   rough=.219;
   metal=.623;
   spec=.337;
   e=c*(.303+.248*environment_tone(ref,1.53));
  }else if(typ==17.){
   rough=.427;
   metal=.163;
   c=mix(c,nordfarbe(COLOR.rgb),.457);
   if(abs(lokal.z)>1.77 && lackfarbe.a>.5)c=mix(c,lackfarbe.rgb,.281);
   e=c*.091;
  }else if(typ==18.){
   rough=.174;
   spec=.362;
   metal=.377;
   e=c*.148+environment_tone(ref,.98)*.083;
   e+=vec3(.894,.952,1.)*lamp*part.a*1.14;
  }else{
   rough=.243;
   metal=.193;
   e=c*(.138+.43*lamp);
  }
 }else if(typ==14.){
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
  float reflection=.24+.497*fr+.07*regen;
  vec3 env=environment_tone(ref,.69+1.36*(1.-lower));
  vec4 street=strassenlicht(wpos,ref,spaet,1.08+1.24*(1.-lower));
  vec3 city=street.rgb*street.rgb*1.034+street.rgb*.19;
  env=mix(env,city,street.a*(.917-.175*regen));
  float lum=dot(c,vec3(.247,.615,.138));
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
  lum=sqrt(max(0.,lum));
#endif
  c*=mix(.61,1.,lower)*(1.-coat);
  c*=.884+.047*smoothstep(-.75,.65,n.y);
  c*=mix(1.,.814,smoothstep(.563,.93,lum));
  c*=mix(.79,1.,smoothstep(.2,.8,wpos.y));
  c*=.93+.07*smoothstep(-.09,.16,n.y);
  e=env*reflection*mix(1.,.68,lum)+.026*env.rgb*max(0.,n.y);
  c*=1.-street.a*(.096+.082*fr);
  e+=.024*vec3(.817,.879,.956)*smoothstep(.05,.81,n.y);
  e+=env*beads*.089;
  rough=.232-.068*regen-.049*beads;
  float zenith=max(n.y,0.);
  vec3 rim_color=vec3(.67,.756,.926)*(.159*zenith+.068);
  e+=spaet*(rim_color*(.269+c*.972)+vec3(.139,.099,.051)*max(n.x,0.)*(.142+lum*.653));
  c*=1.-.134*(1.-smoothstep(.162,.485,lokal.y));
  // Dachlack und die tiefen, stärker verschmutzten Bereiche reflektieren unterschiedlich.
  rough+=(1.-lower)*.12;
  spec=.284;
  metal=.231;
  if(typ==11.){
   // Seidenmatte Folie streut den Glanz der Sonne breiter als der Klarlack.
   rough=.348-.054*regen-.024*beads;
   metal=.065;
   spec=.181;
  }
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
  if(bauform==4 && lokal.z< -2.186 && abs(lokal.x)>.649 && lokal.y>.363 && lokal.y<.452){
   vec2 pane=(vec2(abs(lokal.x),lokal.y)-vec2(.738,.411))/vec2(.178,.088);
   vec2 tap=vec2(.625,.8333)+clamp(pane,-.482,.482)*vec2(.25,-.3333);
   vec4 lamp_map=texture(einsaetze,tap);
   c=lamp_map.rgb;
   rough=.19;
   metal=.313;
   e=c*.27+vec3(.976,.953,.978)*lamp*lamp_map.a*1.14;
  }else if(lokal.z< -1.78 && lokal.y>.53 && abs(lokal.x)>.37){
   float u=(abs(lokal.x)-linse.x)/(linse.y-linse.x);
   float y=lokal.y-linse.z;
   if(bauform!=2 && bauform!=4)y-=.015*(u-.5);
   vec2 guide=clamp(vec2(bauform==4?u:fract(u*2.),.5-y/linse.w),.012,.988);
   vec2 zone=vec2(bauform==4?.5:.0,.0);
   vec4 lamp_map=texture(optik,guide*.5+zone);
   c=lamp_map.rgb*.954;
   metal=.394;
   spec=.427;
   rough=.172;
   float ring=lamp_map.a;
   e=environment_tone(ref,.74)*(.113+.31*fr)+c*.324;
   e+=vec3(.864,.933,1.08)*lamp*(ring*1.623+ring*ring*.53+.049);
  }
 }else if(typ==5.){
  float dot_lens=.727+.273*smoothstep(.03,.34,abs(fract(lokal.x*69.)-.5));
  c=vec3(.566,.624,.686)*dot_lens;
  e=(.176+lamp*1.36+(bewegt?.52:0.))*vec3(.86,.939,1.)*dot_lens;
  if(direction && abs(lokal.x)>.637)e=vec3(2.94,.76,.048);
  rough=.15;
  metal=.24;
 }else if(typ==6.||typ==7.){
  vec2 pane=(vec2(abs(lokal.x),lokal.y)-heck.xy)/heck.zw;
  vec2 uv=bauform==4?pane.yx:pane;
  uv.y=1.-uv.y;
  uv=clamp(uv,.012,.988);
  vec4 jewel=texture(optik,vec2(uv.x,.5+.5*uv.y));
  // Auch beim Bremsen bleiben die drei Lichtleiter einzeln sichtbar.
  float led=typ==7.? .795+jewel.a*.28:jewel.a;
  c=jewel.rgb*vec3(.65,.66,.688);
  e=c*.116+environment_tone(ref,1.25)*(.068+.247*fr);
  e+=vec3(1.,.072,.022)*led*(.044+.52*lamp+2.35*bremsen);
  if(pane.x<-.008 || pane.y<-.01 || pane.y>1.015){
   c=vec3(.458,.027,.02);
   e=vec3(.79,.035,.01)*(.07+.122*lamp+(typ==7.?1.39:.054)*bremsen);
  }else if(direction && pane.x>.616 && pane.y>.437){
   e=vec3(2.39,.738,.017)*(.635+jewel.a);
  }else if(rueckwaerts && pane.y<.348 && (pane.x<.66 || bauform==4)){
   c=vec3(.8);
   e=vec3(1.33,1.297,1.17)*(.644+jewel.a);
  }
  rough=.167;
  spec=.47;
 }else if(typ==8.){
  if(direction)e=vec3(2.63,.69,.038);
  rough=.21;
 }else if(typ==9.){
  rough=.207;
  e=environment_tone(ref,1.7)*(.055+fr*.188);
  if(bauform==4 && lokal.z< -2.158 && abs(lokal.x)<.572 && lokal.y<.524){rough=.74;spec=.108;e*=.21;}
  // Die klare äußere Leuchtenabdeckung fängt einen schmalen Reflex ein.
  if(lokal.z< -1.68 && abs(lokal.x)>linse.x-.067 && abs(lokal.x)<linse.y+.096 && abs(lokal.y-linse.z)<linse.w*.56+.064){
   float axial=abs(lokal.x)-linse.x;
   float arc=lokal.y-linse.z-.026-.028*axial+.099*axial*axial;
   float strip=exp(-abs(arc)*396.);
   e+=environment_tone(ref,.61)*(.095+.16*fr)+strip*vec3(.096,.117,.127);
   rough=.139;
   spec=.4;
  }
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
 EMISSION=mix(nordfarbe(e),e,.079)*ao*darken;
 METALLIC=metal;
 SPECULAR=spec;
 ROUGHNESS=rough;
 AO=ao;
}
