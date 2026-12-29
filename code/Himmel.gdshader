shader_type sky;
#include "res://code/Farbraum.gdshaderinc"
uniform vec3 sonnenseite = vec3(.45,.7,.5);
uniform float spaet = 0.;
uniform float regen=0.;
uniform sampler2D panoramatag : repeat_enable, filter_linear_mipmap;
uniform sampler2D panoramaabend : repeat_enable, filter_linear_mipmap;
void sky(){
 vec3 d=EYEDIR;
 float sonne=clamp(dot(d,normalize(sonnenseite)),0.,1.);
 float a=atan(d.x,d.z)-atan(sonnenseite.x,sonnenseite.z);
 vec2 p=vec2(.595+a/TAU,acos(clamp(d.y,-1.,1.))/PI);
 vec3 s=vec3(0.);
 if(spaet<.5) {
  vec3 rgb=textureLod(panoramatag,p,0.).rgb;
  s=pow(1.-exp(-rgb*vec3(2.42,2.88,3.54)),vec3(.528));
  s=mix(s,vec3(.838,.879,.912),.6*smoothstep(.15,.0,d.y));
 }else{
  vec3 rgb=textureLod(panoramaabend,p,0.).rgb;
  s=pow(1.-exp(-rgb*vec3(.115,.12,.17)),vec3(.61));
  s+=vec3(.416,.141,.064)*exp(-abs(d.y)*5.);
 }
 s+=vec3(1.,.823,.615)*(pow(sonne,320.)*.38+smoothstep(.99979,.99998,sonne)*1.6);
 float value=dot(s,vec3(.23,.653,.117));
 vec3 covered=vec3(.272,.322,.389)+vec3(.641,.644,.661)*clamp(value,.0,1.);
 covered*=mix(1.,.616,spaet);
 COLOR=mix(s,covered*(1.-.11*abs(d.y)),regen*.918);
 COLOR=nordfarbe(COLOR);
}
