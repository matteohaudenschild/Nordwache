// Ortsfeste Reflexion der zuletzt berechneten Spiegelkamera.
// Das homogene Teilen erfolgt erst im Fragment, damit es auch auf großen
// Straßendreiecken und bei schrägen Blickwinkeln perspektivisch stimmt.
uniform mat4 spiegelblick;
varying vec3 spiegelpunkt;
vec3 spiegele(vec3 pos){
 vec4 p=spiegelblick*vec4(pos,1.);
 return vec3(p.x,-p.y,p.w);
}
vec3 spiegelprobe(vec3 ort,vec2 unruhe){
 vec2 uv=.5+.5*ort.xy/max(.012,ort.z)+unruhe;
 vec2 rand=min(uv,1.-uv);
 return vec3(clamp(uv,vec2(.004),vec2(.996)),smoothstep(.0,.038,min(rand.x,rand.y))*step(.02,ort.z));
}
