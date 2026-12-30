// SubViewport in Displayfarben. Das Fresnel-Modell mischt in den gleichen
// Farbwerten wie die vorbereiteten Umgebungsbilder.
uniform sampler2D frontbild:source_color,repeat_disable,filter_linear;
uniform vec3 frontmitte;
uniform vec3 aufnahmepunkt;
uniform vec2 frontmass=vec2(1.);
uniform float spiegelung=.0;
float fensterrand(vec2 uv){
 vec2 p=min(uv,1.-uv);
 return min(p.x,p.y);
}
vec3 einfahrt(vec3 pos,vec2 warp,vec3 eye,float depth){
 // Den Blickstrahl bis zu der Ebene verfolgen, auf der sich die
 // gegenüberliegende Häuserreihe oder der Verkehr hauptsächlich bewegt.
 float current=max(.5,eye.z-frontmitte.z);
 float former=max(.5,aufnahmepunkt.z-frontmitte.z);
 vec2 hit=pos.xy+(pos.xy-eye.xy)*(depth/current);
 vec2 previous=mix(aufnahmepunkt.xy,hit,former/(former+depth));
 vec2 uv=vec2(.5)+(frontmitte.xy-previous)/frontmass+warp;
 vec3 c=texture(frontbild,uv).rgb;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
 c=max(vec3(.0),1.055*pow(max(c,vec3(.0)),vec3(.4166667))-.055);
#endif
 return c;
}
