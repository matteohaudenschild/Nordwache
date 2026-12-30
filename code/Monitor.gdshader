shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform float empfindlichkeit=0.;
uniform sampler2D signalbild:source_color,repeat_disable,filter_linear;
void fragment(){
 vec2 d=min(UV,vec2(1.)-UV);
 float frame=smoothstep(.002,.021,min(d.x,.56*d.y));
 float glaze=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
 float scan=sin(UV.y*905.)*.041*(1.-smoothstep(.002,.006,fwidth(UV.y)));
 float falloff=clamp(1.05-.29*dot(UV-.5,UV-.5),.72,1.);
 vec3 led=texture(signalbild,UV).rgb;
 // Eine feste Verstärkung der Schatten im Abendbetrieb. Einblendungen
 // am unteren Bildrand sollen ihre Kontraste behalten.
 float norm=1.-smoothstep(.82,.85,UV.y);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 led+=empfindlichkeit*led*(1.-led)*.54*norm;
#else
 led+=empfindlichkeit*led*(1.-led)*1.44*norm;
#endif
 vec3 tint=mix(vec3(.91,.993,1.03),vec3(1.),smoothstep(.82,.85,UV.y));
 vec3 reflection=nordfarbe(vec3(.75,.89,.97)*(.079+.064*smoothstep(.26,.65,UV.x-UV.y)+.255*glaze));
 ALBEDO=(led*tint*(1.+scan-glaze*.16)*falloff+reflection)*(.56+.44*frame);
}
