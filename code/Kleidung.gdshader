shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, diffuse_burley;
#include "res://code/Farbraum.gdshaderinc"
#include "res://code/Dienstkleidung.gdshaderinc"
uniform sampler2D falten:repeat_disable,filter_linear_mipmap_anisotropic;
uniform bool naehte=false;
uniform sampler2D farbe:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D gewebe:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D relief:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform float streulicht=.0;
uniform vec4 ziel:source_color=vec4(.275,.346,.37,1.);
uniform vec3 basis=vec3(1.);
uniform int schnitt=0;
uniform int variante=0;

uniform vec4 polster=vec4(0.);
void vertex(){
 if(polster.x>0. && UV2.x<.5){
  // Schürze und Rock können an der Vorderkante weich auslaufen.
  float support=1.-smoothstep(polster.z,polster.z+polster.w,VERTEX.z);
  float limit=polster.x+polster.y*VERTEX.z;
  VERTEX.y+=max(0.,limit-VERTEX.y)*support;
 }
}

void fragment(){
 vec3 n=normalize(NORMAL);
 vec3 c=texture(farbe,UV).rgb*basis;
 float upper=UV2.x;
 float source=dot(c,vec3(.273,.617,.11));
 vec3 rgb=c;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 rgb=c*c;
 source=dot(rgb,vec3(.273,.617,.11));
#endif
 if(schnitt==0)c=dienststoff(c,UV,COLOR.rgb,source);
 if(variante>0){
  float value=source;
  float part=upper;
  // Helligkeit des ursprünglichen Stoffes einschließlich Knöpfen und
  // Falten erhalten. Beim Parka bleibt das Hemd ein eigenes Stoffteil.
  if(schnitt==1 || schnitt==3){
   float stripe=smoothstep(.016,.14,rgb.r-rgb.g);
   value=(.034+source*.872)*(.42+stripe*.58);
   part=upper;
  }else if(schnitt==2){
   part*=1.-UV2.y;
  }else if(schnitt==6){
   float overall=smoothstep(.015,.095,rgb.b-rgb.r);
   part=mix(.0,.867,overall);
   value=source*1.142;
  }else if(schnitt==5){
   float patch=smoothstep(.018,.138,rgb.r-rgb.b*.39);
   float thread=smoothstep(.0,.121,rgb.g-rgb.r);
   value=mix(source,.085,patch*.939);
   part=upper*(1.-patch*.062);
   value*=mix(.96,1.07,thread);
  }
  float lit=clamp(sqrt(max(value,.0))*(schnitt==4?4.1:3.23),.134,1.96);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
  lit=sqrt(lit);
#endif
  vec3 dye=ziel.rgb*lit;
  vec3 cloth=mix(c,dye,schnitt==5?.991:.934);
  if(variante==10){
   float satin=smoothstep(.007,.12,rgb.r-rgb.g);
   cloth=ziel.rgb*(.824+.376*satin+min(.77,source*2.39));
   cloth=mix(cloth,nordfarbe(vec3(.923,.877,.691)),smoothstep(.324,.621,source));
  }
  c=mix(c,cloth,part);
 }
 // Die drei Gäste behalten unabhängig von der Reihenfolge ihre
 // Kleidung. Zwei Personen tragen den gleichen Schnitt mit anderer
 // Stoffwahl. Helle Knöpfe und offene Nähte bleiben erhalten.
 if(variante==0 && schnitt==3){
  float knopf=smoothstep(.157,.531,source);
  vec3 top=nordfarbe(vec3(.318,.519,.565));
  vec3 rock=nordfarbe(vec3(.161,.19,.243));
  c=mix(rock,top,upper)*(.836+1.84*min(source,.133));
  c=mix(c,nordfarbe(vec3(.881,.839,.74)),knopf);
 }else if(schnitt==2 && UV2.y>.5){
  float stripe=smoothstep(.004,.109,rgb.r-rgb.g);
  vec3 hemd=nordfarbe(vec3(.273,.364,.417));
  if(variante>0)hemd=nordfarbe(variante%2==1?vec3(.497,.471,.414):vec3(.354,.315,.364));
  c=hemd*(.697+.881*stripe+.83*source);
  c=mix(c,nordfarbe(vec3(.862,.899,.887)),smoothstep(.104,.418,source));
 }
 float distance_m=length(VERTEX);
 float detail=1.-smoothstep(1.05,4.78,distance_m);
 vec3 panel=vec3(.5,.5,1.);
 if(naehte)panel=texture(falten,UV).rgb;
 float shade=mix(.591,1.05,pow(panel.b,.785));
 // Ein eigenes Tangentensystem aus den verformten Nahtkanten verhindert,
 // dass die Baumwollstruktur beim Gehen über Ärmel oder Schulter rutscht.
 vec3 px=dFdx(VERTEX);
 vec3 py=dFdy(VERTEX);
 vec2 du=dFdx(UV);
 vec2 dv=dFdy(UV);
 float threads=.0;
 if(detail>.001 || (distance_m<13. && naehte)){
  vec2 weave=UV*7.45;
  vec3 across=cross(py,n);
  vec3 up=cross(n,px);
  vec3 t=across*du.x+up*dv.x;
  vec3 b=across*du.y+up*dv.y;
  float scale=inversesqrt(max(max(dot(t,t),dot(b,b)),1.e-20));
  vec2 angle=(panel.rg*2.-1.)*vec2(.913,-.913)*(1.-smoothstep(7.,13.,distance_m));
  if(detail>.001){
   angle+=(texture(relief,weave).xy*2.-1.)*(.425*detail);
   float cotton=texture(gewebe,weave).g;
   threads=(cotton-.62)*.517*detail;
  }
  n=normalize(n+(t*angle.x+b*angle.y)*scale);
 }
 float rim=1.-max(.0,dot(n,VIEW));
 float edge=rim*rim*rim;
 float self_shadow=mix(.462,1.,COLOR.a);
 c*=(1.+threads)*min(shade,1.)*self_shadow;
 AO=panel.b*(.689+.311*COLOR.a);
 AO_LIGHT_AFFECT=.114;
 ALBEDO=c;
 NORMAL=n;
 ROUGHNESS=clamp(.801+threads*.73,.57,.97);
 SPECULAR=.203;
 EMISSION=c*(streulicht+.038*edge)+nordfarbe(vec3(.067,.093,.132))*edge;
}
