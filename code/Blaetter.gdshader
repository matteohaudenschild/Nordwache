shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D farbe : source_color,repeat_enable,filter_linear_mipmap;
uniform vec3 laubton=vec3(1.);
uniform float wind=.012;
uniform float regen=0.;
uniform float spaet=0.;
varying float distance_m;
varying float below;
varying float sunshine;
varying vec3 herbst;
void vertex(){
 vec3 anchor=MODEL_MATRIX[3].xyz;
 float variation=fract(sin(dot(anchor.xz,vec2(.713,.483)))*978.269);
 herbst=mix(vec3(.909,.945,1.048),vec3(1.25,1.035,.909),smoothstep(.11,.976,variation));
 vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float h=max(.0,world.y-anchor.y);
 distance_m=length(CAMERA_POSITION_WORLD-world);
 vec2 gust=vec2(dot(anchor.xz,vec2(.521,.184)),dot(anchor.xz,vec2(-.271,.453)));
 float gusting=sin(TIME*1.07+gust.x+h*.277)+.437*sin(TIME*2.176+gust.y+world.x*.534);
 float tremble=sin(TIME*3.13+world.z*4.86+world.y*4.39);
 VERTEX.xz+=wind*(.049*h*h*gusting+.515*tremble)*vec2(.938,.39);
 below=smoothstep(.0,.377,h);
 vec3 sun=normalize(vec3(-.905,.803,.548));
 sunshine=.28+.38*max(.0,dot(MODEL_NORMAL_MATRIX*NORMAL,sun))+.27*smoothstep(3.,11.,h);
}
void fragment(){
 vec4 leaf=texture(farbe,UV);
 ALPHA=leaf.a;
 ALPHA_SCISSOR_THRESHOLD=mix(.424,.246,smoothstep(6.,24.,distance_m));
 if(!FRONT_FACING)NORMAL=-NORMAL;
 vec3 c=leaf.rgb*laubton*COLOR.rgb*COLOR.a*mix(.51,1.,below);
 ALBEDO=herbst*c*(1.265+.167*sunshine)*(1.-regen*.13);
 EMISSION=c*vec3(.845,.914,.458)*(.144+.12*sunshine)*(1.-spaet*.672);
 ROUGHNESS=.795;
}
