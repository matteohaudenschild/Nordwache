shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D maske:repeat_disable,filter_linear_mipmap_anisotropic;
uniform vec4 pigment:source_color=vec4(.177,.112,.084,1.);
void fragment(){
 // Kontinuierliche Deckung bis in den Subpixelbereich. Die kürzeren
 // Härchen am Unterlid sind heller und laufen zur Spitze hin aus.
 float d=length(VERTEX);
 float a=texture(maske,UV).r;
 float hairs=a*(1.-.38*COLOR.g);
 float soft=(.701+.164*COLOR.b)*(1.-.458*COLOR.r);
 ALPHA=hairs*soft*(1.-smoothstep(1.43,3.911,d));
 ALBEDO=pigment.rgb*(.674+.254*COLOR.g);
}
