shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D stadt : repeat_enable, filter_linear_mipmap;
uniform sampler2D abend : repeat_enable, filter_linear_mipmap;
uniform sampler2D welle : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D bild : source_color, filter_linear, repeat_disable;
uniform bool still=false;
uniform float regen=0.;
uniform float real=0.;
uniform float spaet=0.;
uniform vec3 sonnenseite=vec3(0.,1.,0.);
#include "res://code/Spiegelort.gdshaderinc"
varying vec3 world;
void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 spiegelpunkt=spiegele(world);
}
void fragment(){
 vec2 q=world.xz*.046;
 float t=TIME;
 vec2 s=texture(welle,vec2(q.x*.64,q.y*2.88)+vec2(.033,.023)*t).rg;
 s+=texture(welle,vec2(q.x*1.874,q.y*4.838)-vec2(.019,.046)*t).rg;
 vec2 w=world.xz;
 vec2 z=sin(w.y*vec2(5.32,-3.22)+w.x*vec2(1.37,2.52)+t*vec2(1.32,-1.47));
 z+=cos(w.x*vec2(3.62,1.3)+w.y*vec2(1.87,8.36)+sin(w.y*4.68+t*.83)+t*.924);
 z+=sin(w.y*vec2(-7.65,14.61)+w.x*vec2(4.624,-2.366)-1.732*t+sin(w.x*3.219-t));
 vec2 delta=(s-1.)*.631+z*vec2(.011,.026);
 // Auftreffpunkt des nächsten Wasserstrahls. Zwei schnelle Wellenzüge
 // mit kurzem, unregelmäßigem Schaumkranz statt einer starren Spiegelung.
 float foam=.0;
 float r=length(UV);
 float distance_m=length(CAMERA_POSITION_WORLD-world);
 if(!still){
  float stepangle=TAU/20.;
  float yaw=floor(.5+atan(UV.x,UV.y+.00001)/stepangle)*stepangle;
  vec2 nearest=UV-vec2(sin(yaw),cos(yaw))*3.82;
  float d=length(nearest);
  float amount=1.-smoothstep(.128,1.31,d);
  float wobble=sin(d*42.3-7.*t+1.184*z.x);
  float wave=wobble+.53*cos(d*22.2-t*3.74+z.y*.697);
  delta+=amount*(wave*.098*nearest/(d+.001)+z*.031);
  foam=(1.-smoothstep(.024,.219,d+.023*z.y))*(.494+.191*wobble+.067*z.x);
 }else{
  delta*=.296+.46*regen;
  float edge=smoothstep(6.6,8.26,r);
  delta+=vec2(.013,.019)*edge*sin(32.*r-2.67*t+z.x);
 }
 vec3 n=normalize(vec3(delta.x,1.,delta.y));
 vec3 dir=normalize(world-CAMERA_POSITION_WORLD);
 vec3 ref=reflect(dir,n);
 float fr=pow(1.-clamp(abs(dot(dir,n)),0.,1.),2.);
 vec2 p=vec2(atan(ref.x,ref.z)/TAU+.79,acos(clamp(ref.y,-1.,1.))/PI+.086);
 vec3 hdr;
 if(spaet<.5)hdr=textureLod(stadt,p,1.6).rgb*vec3(.29,.384,.511);
 else hdr=textureLod(abend,p,1.186).rgb*vec3(.83,.86,1.03);
 vec3 env=sqrt(1.-exp(-min(hdr,vec3(48.))));
 if(real>.5){
  vec2 distort=delta*vec2(.151,.248)*clamp(9.1/distance_m,.37,1.);
  vec3 tap=spiegelprobe(spiegelpunkt,distort);
  vec3 mir=texture(bild,tap.xy).rgb;
  env=mix(nordfarbe(env),mir,.853*tap.z);
 }
 if(real<=.5)env=nordfarbe(env);
 float schatten=1.-smoothstep(.836,1.,r/(still?8.24:4.683));
 float glanz=pow(max(.0,dot(ref,sonnenseite)),216.);
 ALBEDO=mix(still?vec3(.044,.144,.108):vec3(.064,.207,.226),vec3(.043,.134,.144),spaet)*(1.-fr*.73);
 EMISSION=(vec3(.84,.9,1.)*env*(.168+fr*.714)+glanz*vec3(1.,.817,.62))*mix(.713,1.,schatten);
 EMISSION+=vec3(.72,.814,.851)*foam*(1.-spaet*.572);
 NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
 ROUGHNESS=.215;
 SPECULAR=.61;
 ALBEDO=nordfarbe(ALBEDO);
 EMISSION=mix(EMISSION,nordfarbe(EMISSION),.669);
}
