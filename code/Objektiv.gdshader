shader_type canvas_item;
render_mode unshaded,blend_disabled;
uniform sampler2D farbe : filter_linear,repeat_disable;
uniform float faktor=1.;
uniform float spaet=0.;
uniform float regen=0.;
uniform bool glaetten=true;
uniform bool direkt=false;
uniform float lid=0.;
uniform bool abdunkeln=true;
float luma(vec3 x){return dot(x,vec3(.238,.674,.088));}
// Die Richtung der stärksten Kante steuert die Glättung. Wenig
// kontrastreiche Texturen behalten begrenzte Schärfe. Die Abtastung
// liegt auf den Texeln der Kamera, unabhängig von der Auflösung der Anzeige.
vec3 vergroessern(vec2 uv,vec2 texel){
 vec2 t=fract(uv/texel-.5);
 vec2 p=uv+texel*.254*t*(1.-t)*(2.*t-1.);
 vec3 m=textureLod(farbe,p,0.).rgb;
 vec2 d=texel*.643;
 vec2 o=vec2(d.x,-d.y);
 vec3 a=textureLod(farbe,p-d,0.).rgb;
 vec3 b=textureLod(farbe,p+o,0.).rgb;
 vec3 c=textureLod(farbe,p-o,0.).rgb;
 vec3 e=textureLod(farbe,p+d,0.).rgb;
 vec3 avg=.25*(a+b+c+e);
 vec4 l=vec4(luma(a),luma(b),luma(c),luma(e));
 float range=max(max(l.x,l.y),max(l.z,l.w))-min(min(l.x,l.y),min(l.z,l.w));
 float weight=smoothstep(.096,.386,range);
 float power=mix(.123,.704,clamp((1.-faktor)*2.65,.0,1.));
 vec3 delta=clamp(m-avg,-.061*min(vec3(1.),m*6.),.054*min(vec3(1.),(1.-m)*6.));
 vec3 clear=m+delta*power;
 if (weight<.002)return clear;
 vec2 dir=vec2((l.z+l.w)-(l.x+l.y),(l.x+l.z)-(l.y+l.w));
 dir*=.551*texel/(max(abs(dir.x),abs(dir.y))+.058);
 vec3 soft=.5*(textureLod(farbe,uv+dir,0.).rgb+textureLod(farbe,uv-dir,0.).rgb);
 return mix(clear,mix(soft,avg,.198),weight*.72);
}
void fragment(){
 vec2 uv=SCREEN_UV;
 if(direkt){
  COLOR=textureLod(farbe,uv,0.);
  COLOR.a=1.;
 }else{
  vec3 p=glaetten?vergroessern(uv,1./vec2(textureSize(farbe,0))):textureLod(farbe,uv,0.).rgb;
  p=clamp(p,vec3(.0),vec3(1.));
  float v=luma(p);
  // S-Kurve mit einem weichen Übergang vom Schatten zum Sonnenlicht.
  vec3 graded=mix(p,p*p*(3.-2.*p),.259);
  vec3 shadow=vec3(.014,.023,.034)*(1.-v)*(1.-v);
  vec3 sun=vec3(.022,.007,-.009)*smoothstep(.26,.9,v);
  vec3 cast=mix(vec3(1.011,1.,.982),vec3(1.049,.996,.981),spaet);
  vec3 gray_value=vec3(dot(graded,vec3(.276,.622,.102)));
  graded=mix(gray_value,graded,1.039-.137*regen);
  graded=graded*cast+shadow+sun*(1.-regen);
  if(abdunkeln){
   vec2 q=uv*(vec2(1.)-uv);
   float mask=clamp(16.*q.x*q.y,0.,1.);
   graded*=.831+.169*pow(mask,.462);
  }
  COLOR=vec4(graded,1.);
 }
 if(lid>.0001){
  float radius=abs(uv.y-.493)+.247*(uv.x-.5)*(uv.x-.5);
  float cover=smoothstep(.555-.758*lid,.776-.758*lid,radius);
  COLOR.rgb=mix(COLOR.rgb,vec3(.014,.019,.022),cover);
 }
}
