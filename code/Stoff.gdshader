shader_type spatial;
render_mode cull_disabled;
uniform sampler2D motiv : source_color, filter_linear_mipmap_anisotropic;
void vertex(){
 float t=VERTEX.x*4.-TIME*3.1;
 VERTEX.z+=.13*VERTEX.x*(sin(t)*.67+sin(.41*t+VERTEX.y*2.)*.43);
 VERTEX.y+=.034*VERTEX.x*sin(t*.71)-.018*VERTEX.x*VERTEX.x;
 NORMAL=normalize(vec3(-.2*cos(t)*VERTEX.x,0.,1.));
}
void fragment(){
 ALBEDO=texture(motiv,UV).rgb*(.83+.14*sin(UV.x*10.-TIME*3.1));
 ROUGHNESS=.85;
}
