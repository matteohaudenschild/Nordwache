shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D tiefe:hint_depth_texture,filter_nearest,repeat_disable;
uniform vec3 tuer;
void fragment(){
 vec2 mat=vec2(INV_PROJECTION_MATRIX[2].w,INV_PROJECTION_MATRIX[3].w);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 mat=vec2(mat.x*2.,mat.y-mat.x);
#endif
 float raw=textureLod(tiefe,SCREEN_UV,0.).x;
 float range_m=1./max(.0001,dot(vec2(raw,1.),mat));
 vec3 world=(INV_VIEW_MATRIX*vec4(VERTEX*(range_m/max(.0001,-VERTEX.z)),1.)).xyz;
 vec2 spot=(world.xz-MODEL_MATRIX[3].xz)*mat2(MODEL_MATRIX[0].xz,MODEL_MATRIX[2].xz);
 float d=length(vec2(spot.x,max(.0,abs(spot.y)-tuer.x+.097)));
 float h=tuer.y;
 float shade=tuer.z*(.33-.294*h)*(1.-smoothstep(.0,.376+h*.928,d));
 shade*=1.-smoothstep(.032,.077,abs(world.y));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 shade=1.-sqrt(max(.0,1.-shade));
#endif
 ALBEDO=vec3(.0);
 ALPHA=shade;
}
