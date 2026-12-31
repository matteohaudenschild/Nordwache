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

uniform vec4 lackfarbe : source_color = vec4(0.);
uniform float blinker=0.;
uniform sampler2D polster: hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool einblick=false;
uniform bool bewegt=false;
uniform vec4 scheibe=vec4(0.);
uniform vec4 quer=vec4(0.);
uniform float hub=0.;
uniform vec4 saeule=vec4(0.);
uniform float drehwinkel=0.;
uniform bool rueckwaerts=false;
#include "res://code/Verformung.gdshaderinc"
uniform sampler2D lackspuren: repeat_disable, filter_linear_mipmap;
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
varying vec3 roh;
// Lokaler Lackabtrag in der Richtung der Relativbewegung. Die Narbe
// liegt am ursprünglichen Blech und wandert bei weiterer Verformung mit.
vec4 schuerfung(vec3 at){
 float loss=.0;
 float edge=.0;
 float glass=.0;
 float trail=.0;
 for(int i=0;i<6;i++){
  if(i>=anzahl)break;
  vec4 v=druck(i);
  vec4 shape=kerbe(i);
  vec2 q=at.xz-v.xy;
  vec2 normal=v.zw/max(.0001,length(v.zw));
  vec2 side=vec2(normal.y,-normal.x);
  float u=dot(side,q);
  float z=dot(normal,q);
  float h=at.y-shape.x-.019*u-.013*sin(11.*u+.7*v.x)*shape.w;
  float sweep=shape.y;
  float scale=.157+.172*shape.w;
  float d=u-clamp(u,min(.0,sweep),max(.0,sweep));
  vec3 r=vec3(d/scale,h/(.101+.109*shape.w),z/.299);
  float weight=1.-dot(r,r);
  if(weight<=.0)continue;
  vec2 tap=vec2((u-.5*sweep)/(.85+abs(sweep)),h/.51)+.5;
  vec3 mark=textureLod(lackspuren,clamp(tap,.003,.997),.0).rgb;
  float body=weight*shape.z;
  float chip=smoothstep(.442,.694,mark.r+mark.g*.622);
  float scratch=smoothstep(.256,.58,mark.r);
  loss=max(loss,smoothstep(.143,.725,body*(.14+1.17*chip*chip+.566*mark.g*mark.g)));
  edge=max(edge,scratch*smoothstep(.018,.343,body));
  trail=max(trail,mark.g*body);
  glass=max(glass,mark.b*smoothstep(.03,.414,body));
 }
 return vec4(loss,edge,glass,trail);
}
#include "res://code/Heckwischer.gdshaderinc"
float glass_curve(float x,float h){
 float r=x*x;
 return h*(scheibe.y+h*(scheibe.z+h*scheibe.w))+r*(quer.x+h*quer.y+r*quer.z);
}
void blade(inout vec3 p,inout vec3 n,float angle,vec2 origin){
 float c=cos(angle),s=sin(angle);
 vec2 a=vec2(p.x-origin.x,origin.y);
 vec2 b=mat2(vec2(c,s),vec2(-s,c))*a;
 float previous=glass_curve(p.x,p.y-scheibe.x);
 p.xy+=(b-a)*vec2(1.,quer.w);
 p.z+=previous-glass_curve(p.x,p.y-scheibe.x);
 vec3 axis=vec3(0.,-sqrt(1.-quer.w*quer.w),quer.w);
 n=n*c+cross(axis,n)*s+axis*(dot(axis,n)*(1.-c));
}
#include "res://code/Scharnier.gdshaderinc"
#include "res://code/Spiegelarm.gdshaderinc"
void vertex(){
 if(UV2.y>7.){
  UV2.y-=8.;
  klappen(VERTEX,NORMAL,UV);
 }
 bool lenker=UV2.x>=32.;
 bool konsole=UV2.y<-2.;
 if(konsole)UV2.y+=4.;
 if(lenker && abs(drehwinkel)>.00001){
  vec3 axis=vec3(0.,saeule.w,sqrt(1.-saeule.w*saeule.w));
  vec3 q=VERTEX-saeule.xyz;
  float c=cos(drehwinkel),s=sin(drehwinkel);
  VERTEX=saeule.xyz+q*c+cross(axis,q)*s+axis*(dot(axis,q)*(1.-c));
  NORMAL=NORMAL*c+cross(axis,NORMAL)*s+axis*(dot(axis,NORMAL)*(1.-c));
 }
 if(UV2.x==25.){
  if(VERTEX.z>.0){
   if(heckhub>.00001)rueckarm(VERTEX,NORMAL,UV,bauform);
  }else if(hub>.00001)blade(VERTEX,NORMAL,hub,UV);
 }
 roh=VERTEX;
 schaden=verformen(VERTEX,NORMAL);
 if(UV2.y>2.5){
  UV2.y-=4.;
  schwenken(VERTEX,NORMAL);
 }
 if(einblick && (konsole || lenker))VERTEX=vec3(0.);
 wpos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 lokal=VERTEX;
 typ=floor(UV2.x+.5)-(lenker?32.:0.);
 if(bauform==4 && roh.z>2.212 && abs(roh.x)>.81 && roh.y>.631 && roh.y<1.38 && (typ==4. || typ==8.))typ=6.;
}
vec3 environment_tone(vec3 r,float blur){
 vec2 uv=vec2(atan(r.x,r.z)/TAU+.79,.015+.963*acos(clamp(r.y,-1.,1.))/PI);
 vec3 c;
 if(spaet<.5)c=textureLod(stadt,uv,blur).rgb*vec3(.46,.51,.55);
 else c=textureLod(abend,uv,blur+.35).rgb*vec3(.314,.289,.24);
 return sqrt(max(c,vec3(0.))/(vec3(1.)+c))*(1.-regen*.19);
}
#include "res://code/Heckoptik.gdshaderinc"
#include "res://code/Kennzeichen.gdshaderinc"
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
 float power=leuchtkraft(roh);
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
  c*=1.067+.166*lower+.638*letters-.146*outer-.114*regen;
  c*=1.+dot(slope,vec2(-1.22,-1.33));
  NORMAL_MAP=vec3(wall.xy,1.);
  NORMAL_MAP_DEPTH=.74;
  rough=.826-.217*regen-.168*letters;
  metal=.025;
  spec=.24;
 }else if(typ==22. || typ==25.){
  // Schwarzer Kunststoff der Bügelgriffe und des Wischerarms.
  c*=.713;
  e=environment_tone(ref,1.88)*(.08+.122*fr);
  spec=.283;
  rough=.561-.111*regen;
 }else if(typ==31.){
  // Parametrische Stoffbahnen. Die UVs liegen quer zum Keder und
  // längs in Metern. Seitenwangen und Kopfstützen haben feineres Leder.
  bool card=COLOR.a>.58;
  bool mat=COLOR.a>.44 && !card;
  bool head=COLOR.a<.18;
  float u=abs(UV.x);
  float inset=(mat || head)?.0:1.-smoothstep(.608,.641,u);
  vec2 panel=mat?UV:vec2(UV.x*(head?.146:.241),UV.y);
  vec2 weave=texture(polster,panel*vec2(4.21,4.27)).rg*2.-1.;
  float seam=abs(u-.685);
  float fx=max(fwidth(u),.00011);
  float fy=max(fwidth(UV.y),.0001);
  float stitch=fract(UV.y*109.);
  float stitch_mask=1.-smoothstep(.297,.447,abs(stitch-.5));
  float thread=1.-smoothstep(.002,.005+fx,seam);
  thread*=mix(stitch_mask,.685,smoothstep(.0021,.0081,fy))*min(1.,.008/fx);
  float ridge=1.-smoothstep(.0,.008+fx,abs(u-.642));
  float sewn=1.-smoothstep(.0008,.0018+fy,abs(UV.y-(COLOR.a>.305?-.231:.271)));
  float strip=(mat || head)?.0:clamp(thread+.42*sewn*inset,.0,1.);
  float dash=(.794+.156*max(.0,n.y)+.057*fr);
  float crease=(mat || head)?.0:.425*ridge+.241*sewn*inset;
  float press=.0;
  if(inset>.0){
   vec2 stitch_uv=vec2(panel.x*.861+panel.y*.53,panel.x*.861-panel.y*.53)*9.1;
   vec2 hemlines=abs(fract(stitch_uv)-.5);
   float cord=1.-smoothstep(.007,.019+max(fx,fy),min(hemlines.x,hemlines.y));
   float prox=1.-smoothstep(.012,.049,fx);
   press=prox*inset*cord*(bauform==2 || bauform==3?.22:.105);
  }
  float grain=dot(weave,vec2(.34,-.16));
  vec3 tone=COLOR.rgb*((dash+grain)*(1.-crease-press));
  vec3 cotton=dienst?vec3(.317,.571,.592):vec3(.604,.602,.56);
  if(bauform==0 && !dienst)cotton=vec3(.638,.245,.236);
  tone=mix(tone,cotton,strip*.751);
  c=nordfarbe(max(vec3(.015),tone));
  float side=lokal.x<.0?-tueren.y:tueren.w;
  float daylight=.62+.29*clamp(side,.0,1.)+.12*abs(n.y);
  float bounce=mat?.14:.41+.118*max(.0,n.y)+.117*fr;
  e=tone*(daylight*bounce*(1.-.72*spaet));
  e+=vec3(.093,.116,.134)*fr*(.44+inset*.38);
  if(einblick)e+=vec3(.087,.079,.065)*(.27+.5*spaet);
  rough=.635+.28*inset+.13*float(mat);
  metal=.016;
  spec=.24-.132*inset;
  NORMAL_MAP=vec3(weave*.43+.5,1.);
  NORMAL_MAP_DEPTH=.35+.26*inset;
  if(card){
   vec3 tint=COLOR.rgb;
   float level=.693+.093*n.y+.251*fr;
   if(COLOR.a>.908){
    float cell=.88+.12*sin(UV.x*38.)*cos(UV.y*24.);
    e=vec3(.69,.091,.022)*cell*(.357+.6*length(tueren.xy+tueren.zw));
    rough=.282;
   }else if(COLOR.a>.748){
    // Waben im Lochblech werden in der Entfernung ausgeblendet.
    vec2 grid=UV*vec2(17.,19.63);
    float pixel=length(fwidth(grid));
    grid.x+=.5*mod(floor(grid.y),2.);
    float dot_r=length(fract(grid)-.5);
    float pattern=mix(.75,mix(.32,1.,smoothstep(.24,.35,dot_r)),1.-smoothstep(.07,.53,pixel));
    float cone=smoothstep(.22,.621,length(UV));
    c=nordfarbe(tint*pattern);
    e=tint*(.153+.337*cone+.208*fr)*pattern;
    rough=.62;
   }else{
    float fy2=fwidth(UV.y);
    float cord=abs(UV.y+.685);
    float t=.41+.59*step(.23,fract(UV.x*39.));
    float line=(1.-smoothstep(.01,.023+fy2,cord))*min(1.,.017/max(.0001,fy2));
    tint=mix(tint,cotton,.644*line*t);
    c=nordfarbe(tint*max(.24,level+grain));
    e=tint*(.123+.186*side+.165*fr)*(1.-.52*spaet);
    rough=.866;
   }
  }
 }else if(typ==26.){
  // Der Dachhimmel bekommt durch die Seitenfenster indirektes Licht.
  // Weder Sonnenglanz noch ein heller Himmelsreflex auf dem Innenstoff.
  rough=.863;
  spec=.071;
  float edge=smoothstep(.15,.83,abs(lokal.x));
  e=nordfarbe(COLOR.rgb)*(.256+.318*edge)*(1.-spaet*.672);
  c*=.466+.44*edge;
 }else if(typ==23.){
  // Der Griff hat lackierte Flanken, eine schmale polierte Fase und
  // die Unterbrechung zwischen Zylinder und beweglichem Bügel.
  vec3 env=environment_tone(ref,.734);
  vec3 base=lackfarbe.a>.5?lackfarbe.rgb:vec3(.764,.812,.867);
  float inset=1.-smoothstep(.007,.017+fwidth(UV.x)*.5,abs(UV.x-.316));
  float bevel=smoothstep(.35,.571,UV.y)*(1.-smoothstep(.73,.915,UV.y));
  float accent=(bauform==1 || dienst)?.72:.41;
  c=mix(.761*base,c,bevel*accent);
  c*=1.-.91*inset;
  rough=.255-.089*bevel;
  metal=.36+.31*bevel;
  spec=.403;
  e=env*(.247+.283*fr+.332*bevel)*(1.-.65*inset);
 }else if(typ==30.){
  vec4 street=strassenlicht(wpos,ref,spaet,.038);
  vec3 local_ref=street.rgb;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
  local_ref=sqrt(max(local_ref,vec3(0.)));
#endif
  vec3 silver=mix(environment_tone(ref,.22),local_ref,street.a);
  e=(.861+.08*fr)*silver*vec3(.923,.967,1.);
  c=vec3(.017,.024,.026);
  spec=.245;
  rough=.084;
  metal=.685;
 }else if(typ==24.){
  float diode=.66+.34*abs(sin(lokal.x*346.));
  e=direction?vec3(3.21,.893,.043)*diode:environment_tone(ref,1.14)*.43;
  c=direction?vec3(.953,.246,.027):c*diode*.71;
  metal=.21;
  rough=.177;
  spec=.423;
 }else if(typ==27.){
  // Abgesetzte Facetten des Aluminiumreflektors im Lampentopf.
  vec3 env=environment_tone(ref,.38);
  float reflection=.182+1.068*smoothstep(-.625,.616,ref.y);
  float thin=pow(.5+.5*cos((UV.x+.26*UV.y)*41.),6.);
  float rib=thin*(1.-smoothstep(.043,.195,fwidth(UV.x)));
  rough=.137+.053*rib;
  metal=.864;
  spec=.527;
  e=env*(reflection+.163*rib)*(.351+c*.634);
  e+=vec3(.864,.933,1.08)*lamp*(.22+.469*reflection);
  c*=.775+.225*reflection;
  if(bauform==2){
   float radius=length(UV)*.498;
   float gap=1.-smoothstep(.032,.09,abs(radius-.88));
   float iris=1.-smoothstep(.62,.705,radius);
   float thread=1.-smoothstep(.016,.052,abs(radius-.59));
   e*=.59*(1.-iris*.76-.69*gap);
   e+=vec3(.409,.635,.86)*thread*.832+vec3(.046,.125,.211)*iris;
   e+=vec3(.865,.94,1.05)*lamp*(iris+.36*thread);
   c*=.371-.281*iris-.297*gap;
  }
 }else if(typ==28.){
  // Sphärische LED-Linse. Die Iris liegt hinter der gekrümmten
  // Oberfläche. Glanz und innerer Ring laufen beim Vorbeigehen versetzt.
  vec2 rel=UV+.188*vec2(dot(ray,MODEL_MATRIX[0].xyz),dot(ray,MODEL_MATRIX[1].xyz));
  float r=length(rel);
  float w=clamp(fwidth(r),.001,.31);
  float band=1.-smoothstep(.019,.053+w*.68,abs(r-.786));
  float lens=1.-smoothstep(.34,.537+w,r);
  float halo=1.-smoothstep(.215,.882+w,r);
  float glint=pow(clamp(1.-length((rel-vec2(.17,.398))*vec2(1.3,3.8)),.0,1.),2.);
  vec3 light=vec3(.873,.944,1.027);
  vec3 sapphire=vec3(.048,.159,.246);
  rough=.097;
  metal=.34;
  spec=.501;
  c=vec3(.036,.054,.072)*(.814-lens*.49);
  e=environment_tone(ref,.282)*(.41+.42*fr)+sapphire*(.382+halo*.585)+light*(glint*.836+band*.491);
  e+=light*lamp*(1.839*lens+.963*halo+.705*band+.305);
 }else if(typ==29.){
  metal=.463;
  spec=.424;
  rough=.241;
  e=environment_tone(ref,.934)*(.134+.176*fr);
 }else if(typ==20.){
  // Fassung, Schrauben und Lamellen. Die Wölbung ergibt sich aus
  // mehreren Schnitten an der realen Front statt aus der Textur.
  float alloy=COLOR.a;
  float steel=smoothstep(.262,.769,alloy);
  float polished=smoothstep(.426,.849,alloy);
  float grain=cos(roh.y*3359.+3.*sin(183.*roh.z));
  float fine=1.-smoothstep(.00017,.0014,fwidth(roh.y));
  vec3 metal_ref=environment_tone(ref,1.44-1.19*polished);
  vec3 city=metal_ref;
  if(polished>.154){
   vec4 street=strassenlicht(wpos,ref,spaet,.437);
   vec3 tint_rgb=street.rgb;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
   tint_rgb=sqrt(max(tint_rgb,vec3(0.)));
#endif
   city=mix(metal_ref,tint_rgb,.774*street.a);
  }
  float ridge=clamp(.721+.481*n.y,.279,1.23);
  float ambient=.044+.657*steel+.264*fr;
  e=city*ambient*(ridge+.087*fine*grain*steel);
  e+=COLOR.rgb*(.051+.108*steel)*(1.-.71*spaet);
  c*=.567+.193*steel+.154*ridge;
  metal=.082+.741*steel;
  spec=.24+.218*steel;
  rough=.594-.338*steel-.087*polished-.065*regen;
 }else if(typ>=15.){
  // UVs in der jeweiligen Formfläche. Auch Felgen und übernommene
  // Fahrzeuge verwenden denselben Atlas, ohne zusätzliche Zeichenaufrufe.
  vec4 part=texture(einsaetze,UV);
  c=part.rgb;
  if(typ==15.){
   vec2 axis=vec2(dot(ray,MODEL_MATRIX[0].xyz),-dot(ray,MODEL_MATRIX[1].xyz));
   float near_view=1.-smoothstep(3.,7.,distance(wpos,CAMERA_POSITION_WORLD));
   vec4 insert=texture(einsaetze,UV+axis*vec2(.0031,.0041)*near_view);
   float hollow=1.-smoothstep(.085,.324,part.a);
   float rib=smoothstep(.257,.448,insert.a);
   float rim=hollow*rib;
   vec3 shade=vec3(.024,.031,.039);
   float brush=.431+.567*smoothstep(-.561,.419,n.y);
   c=mix(c,nordfarbe(shade),.662*hollow);
   vec3 glow=environment_tone(ref,1.303);
   e=glow*(.183*rim+.16*part.a)*brush;
   e+=vec3(.051,.055,.061)*hollow*(.413+.173*near_view)*(1.-spaet*.717);
   rough=.633-.522*part.a-.061*regen;
   spec=.12+.34*part.a;
   metal=.166+.421*part.a;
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
  c=kennzeichen(UV,roh.z>.0);
  // Der zunehmende Kontrast am geprägten Rand und die rückstrahlende
  // weiße Grundfarbe bleiben an derselben Stelle, auch nach einem Stoß.
  float enamel=smoothstep(.165,.743,c.g);
  float bright=smoothstep(.263,.769,c.g);
  float face=1.-smoothstep(.0,.648,fr);
  float seal=1.-smoothstep(.0,.039,min(UV.y,1.-UV.y));
  float hot=.726+.274*face;
  float led=exp(-6.19*UV.y)*(.74+.26*cos(14.*UV.x));
  vec2 rise=vec2(dFdx(bright),dFdy(bright));
  vec2 px=fwidth(UV*vec2(518.,111.));
  float strength=1.-smoothstep(1.68,6.47,max(px.x,px.y));
  NORMAL=normalize(NORMAL+vec3(rise*vec2(.354,-.354)*strength,.0));
  e=c*(.022+enamel*(.062+.159*face*face));
  e+=c*(.242+.567*led)*lamp*step(.0,roh.z);
  e+=c*.095*spaet*face;
  c*=hot*(.951-.36*seal);
  rough=.411-.104*enamel-.07*regen;
  metal=.082;
  spec=.245+.123*enamel;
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
  float reflection=.32+.513*fr+.078*regen;
  vec3 env=environment_tone(ref,.69+1.36*(1.-lower));
  vec4 street=strassenlicht(wpos,ref,spaet,.47+1.07*(1.-lower));
  vec3 city=street.rgb;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
  // Die lokale Farbaufnahme wurde vom Renderer schon linearisiert.
  // Vor dem Mischen mit dem HDR-Panorama denselben Helligkeitsraum nutzen.
  city=sqrt(max(city,vec3(0.)));
#endif
  city*=.513+.733*city;
  env=mix(env,city,street.a*(.953-.097*regen));
  float lum=dot(c,vec3(.247,.615,.138));
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
  lum=sqrt(max(0.,lum));
#endif
  c*=mix(.61,1.,lower)*(1.-coat);
  c*=.884+.047*smoothstep(-.75,.65,n.y);
  c*=mix(1.,.814,smoothstep(.563,.93,lum));
  c*=mix(.79,1.,smoothstep(.2,.8,wpos.y));
  c*=.93+.07*smoothstep(-.09,.16,n.y);
  float shoulder=smoothstep(.525,.86,lokal.y)*(1.-smoothstep(.96,1.11,lokal.y));
  float polish=1.-.185*float(typ==11.);
  e=env*reflection*mix(1.,.83,lum)*polish*(.907+.153*shoulder)+.029*env.rgb*max(0.,n.y);
  c*=1.-street.a*(.104+.082*fr);
  e+=.024*vec3(.817,.879,.956)*smoothstep(.05,.81,n.y);
  e+=env*beads*.089;
  rough=.205-.051*regen-.048*beads;
  float zenith=max(n.y,0.);
  vec3 rim_color=vec3(.67,.756,.926)*(.159*zenith+.068);
  e+=spaet*(rim_color*(.269+c*.972)+vec3(.139,.099,.051)*max(n.x,0.)*(.142+lum*.653));
  c*=1.-.134*(1.-smoothstep(.162,.485,lokal.y));
  // Dachlack und die tiefen, stärker verschmutzten Bereiche reflektieren unterschiedlich.
  rough+=(1.-lower)*.12;
  spec=.31;
  metal=.264;
  if(typ==11.){
   // Seidenmatte Folie streut den Glanz der Sonne breiter als der Klarlack.
   rough=.348-.054*regen-.024*beads;
   metal=.065;
   spec=.181;
  }
  // Das Blech der Türen bleibt geometrisch getrennt. Bei schmalen
  // Spalten die bedeckte Fläche eines Pixels statt nur die Mitte verwenden.
  if(COLOR.a<.874){
   float px=max(.00001,-VERTEX.z*2.*abs(INV_PROJECTION_MATRIX[1].y)/VIEWPORT_SIZE.y);
   float range=min(.076,px*.917*inversesqrt(max(.18,abs(dot(ray,n)))));
   float d=COLOR.a<.002?-.00265:max(.0,(COLOR.a*255.-1.)*.0005);
   d=min(d,.15-(UV2.x-typ));
   float edge=smoothstep(-range,range,d+.0053)-smoothstep(-range,range,d);
   c=mix(c,nordfarbe(vec3(.032,.039,.047)),edge);
   e*=1.-edge;
   rough=mix(rough,.64,edge);
   spec=mix(spec,.19,edge);
   metal*=1.-edge;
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
 }else if(typ==4. && abs(lokal.x)<.12 && length(lokal.yz)<.27){
  // Radkoordinaten, die gebürsteten Ringe drehen sich mit dem Rad.
  float radius=length(lokal.yz);
  bool disc=COLOR.r<.386;
  bool facing=COLOR.r>.664;
  vec3 env=environment_tone(ref,disc?2.16:(facing?.87:1.88));
  float stripe=sin(radius*2681.)*(1.-smoothstep(.00045,.00149,fwidth(radius)));
  float bright=clamp(.431+.61*n.y-.134*n.x,.087,1.);
  if(disc){
   float inner=1.-smoothstep(.067,.093,radius);
   c*=.785-.445*inner+.083*stripe;
   e=env*(.184+.176*bright)*(1.-.65*inner);
   rough=.447-.039*stripe;
   metal=.639;
   spec=.283;
  }else if(facing){
   c*=.798+.062*stripe;
   e=env*(.308+.374*bright);
   metal=.819;
   spec=.415;
   rough=.217+.034*stripe;
  }else{
   c*=.617+.192*bright;
   e=env*(.108+.22*bright);
   metal=.672;
   rough=.319;
   spec=.337;
  }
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
   vec4 lamp_map=texture(optik,guide*vec2(.5,.25)+zone);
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
  vec2 look=vec2(dot(ray,MODEL_MATRIX[0].xyz),dot(ray,MODEL_MATRIX[1].xyz));
  rueckglas(roh,look,ref,fr,lamp,direction,c,e,rough,metal,spec);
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
 bool bulb=(typ==5. || typ==6. || typ==7. || typ==8. || typ==18. || typ==27. || typ==28. || typ==29. ||
   (typ==4. && roh.z<-1.78 && roh.y>.53 && abs(roh.x)>.37));
 if(bulb && power<.996){
  e*=power;
  c*=.514+.486*power;
  rough+=.096*(1.-power);
 }
 if(anzahl>0 && roh.y<1.17 && typ!=21. && typ!=25.){
  vec4 tear=schuerfung(roh);
  float base=clamp(.067*schaden+.896*tear.x,.0,1.);
  if(bulb || (typ==9. && abs(roh.z)>1.73 && abs(roh.x)>.393)){
   float crack=clamp(tear.z*1.83+tear.w*.37,.0,1.);
   c=mix(c,nordfarbe(vec3(.79,.86,.906)),crack);
   e=e*(1.-.53*tear.x)+crack*vec3(.155,.183,.22);
   rough=mix(rough,.643,base);
  }else{
   vec3 primer=mix(vec3(.177,.196,.206),vec3(.472,.482,.49),tear.w);
   float fleck=clamp(.55*tear.y+.379*tear.w,.0,1.);
   vec3 wear=mix(nordfarbe(primer),nordfarbe(vec3(.749,.74,.698)),fleck);
   float plastic=step(1.59,abs(roh.z))*(1.-smoothstep(.525,.86,roh.y));
   float bare=clamp(.96*tear.x+.736*tear.y,.0,1.);
   wear=mix(wear,nordfarbe(vec3(.129,.128,.139)),plastic*(.72-.398*tear.y));
   c=mix(c,wear,clamp(base+.86*tear.y,.0,1.));
   c*=1.-.278*schaden*(1.-bare);
   if(bare>.03)e+=environment_tone(ref,1.73)*(.146+.081*fr)*tear.y*(1.-plastic);
   e*=1.-.753*base-.137*tear.y;
   rough=mix(rough,.772,base);
   metal=mix(metal,.72-.693*plastic,bare);
  }
 }
 float darken=mix(.63,1.,smoothstep(.032,.19,wpos.y));
 ALBEDO=c*ao*darken;
 EMISSION=mix(nordfarbe(e),e,.079)*ao*darken;
 METALLIC=metal;
 SPECULAR=spec;
 ROUGHNESS=rough;
 AO=ao;
}
