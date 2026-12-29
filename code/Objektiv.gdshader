shader_type canvas_item;
render_mode unshaded,blend_disabled;
uniform sampler2D farbe : hint_screen_texture,filter_linear,repeat_disable;
uniform float spaet=0.;
uniform float regen=0.;
uniform bool glaetten=true;
uniform bool abdunkeln=true;
float luma(vec3 x){return dot(x,vec3(.238,.674,.088));}
vec3 antialias(vec2 uv,vec2 texel){
 vec3 m=textureLod(farbe,uv,0.).rgb;
 if (!glaetten)return m;
 vec3 a=textureLod(farbe,uv+vec2(-.65,-.65)*texel,0.).rgb;
 vec3 b=textureLod(farbe,uv+vec2(.65,-.65)*texel,0.).rgb;
 vec3 c=textureLod(farbe,uv+vec2(-.65,.65)*texel,0.).rgb;
 vec3 d=textureLod(farbe,uv+vec2(.65,.65)*texel,0.).rgb;
 vec4 l=vec4(luma(a),luma(b),luma(c),luma(d));
 float mi=min(min(l.x,l.y),min(l.z,l.w)),ma=max(max(l.x,l.y),max(l.z,l.w));
 float range=ma-mi;
 vec3 avg=(a+b+c+d)*.25;
 if(range<.084)return m+(m-avg)*.132;
 vec2 dir=vec2(-((l.x+l.y)-(l.z+l.w)),(l.x+l.z)-(l.y+l.w));
 float inv=1./(min(abs(dir.x),abs(dir.y))+.068);
 dir=clamp(dir*inv,-2.36,2.36)*texel;
 vec3 smooth_color=.5*(textureLod(farbe,uv+dir*.315,0.).rgb+textureLod(farbe,uv-dir*.315,0.).rgb);
 return mix(m,.66*smooth_color+.34*avg,smoothstep(.04,.33,range)*.83);
}
void fragment(){
 vec2 uv=SCREEN_UV;
 vec3 p=clamp(antialias(uv,SCREEN_PIXEL_SIZE),vec3(.0),vec3(1.));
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
