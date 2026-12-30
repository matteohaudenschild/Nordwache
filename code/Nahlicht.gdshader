shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform sampler2D tiefe : hint_depth_texture, filter_nearest, repeat_disable;

void vertex(){
 POSITION=vec4(VERTEX.xy,1.,1.);
}

// Aus dem Tiefenpuffer zurück in Kamerameter. Jeder Nachbar muss auf
// seinem eigenen Pixelzentrum liegen, auch bei schrägen Flächen.
float depth_m(vec2 uv,vec2 unproject){
 float raw=textureLod(tiefe,uv,0.).x;
 return 1./max(.0001,dot(vec2(raw,1.),unproject));
}

vec3 at(vec2 uv, vec2 scale,vec2 unproject){
 float d=depth_m(uv,unproject);
 return vec3((uv-.5)*scale,-1.)*d;
}

float mask(vec2 uv,vec2 off,vec2 lens,vec2 unproject,vec3 p,vec3 up,float inv,vec2 pix){
 vec2 q=clamp(uv+round(off)*pix,.5*pix,1.-.5*pix);
 vec3 v=at(q,lens,unproject)-p;
 float d2=dot(v,v);
 float fall=max(.0,1.-d2*inv);
 float vdot=max(.0,dot(up,v)*inversesqrt(d2+.0000001)-.064);
 return vdot*fall*fall;
}

void fragment(){
 vec2 uv=SCREEN_UV;
 vec2 pix=1./VIEWPORT_SIZE;
 vec2 scale=abs(vec2(INV_PROJECTION_MATRIX[0].x,INV_PROJECTION_MATRIX[1].y))*2.;
 // OpenGL benutzt den Bereich -1 bis 1, Vulkan 0 bis 1.
 vec2 mat=vec2(INV_PROJECTION_MATRIX[2].w,INV_PROJECTION_MATRIX[3].w);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 mat=vec2(mat.x*2.,mat.y-mat.x);
#endif
 vec3 p=at(uv,scale,mat);
 float dose=.0;
 if(p.z> -47.){
  vec3 left=p-at(uv-vec2(pix.x,0.),scale,mat);
  vec3 right=at(uv+vec2(pix.x,0.),scale,mat)-p;
  vec3 down=p-at(uv-vec2(0.,pix.y),scale,mat);
  vec3 top=at(uv+vec2(0.,pix.y),scale,mat)-p;
  // Am Umriss immer die Tiefe auf derselben Seite der Kante wählen.
  vec3 axis=abs(left.z)<abs(right.z)?left:right;
  vec3 ortho=abs(down.z)<abs(top.z)?down:top;
  vec3 n=normalize(cross(axis,ortho));
  if(dot(n,p)>.0)n=-n;
  float radius=clamp(.104-.061*p.z,.066,1.08);
  float limit=1./(radius*radius);
  vec2 stepv=min(vec2(.255*VIEWPORT_SIZE.y),VIEWPORT_SIZE*(radius/(-p.z*scale)));
  // Drei versetzte Ringe. Ein kleiner, bildfester Winkelversatz
  // bricht sichtbare Streifen an den Füßen und im Radkasten auf.
  float noise=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))))-.5;
  float theta=.115+noise*.596;
  vec2 dir=vec2(cos(theta),sin(theta));
  mat2 r=mat2(vec2(.5,.8660254),vec2(-.8660254,.5));
  mat2 t=mat2(vec2(.9396926,.3420201),vec2(-.3420201,.9396926));
  for (int j=0;j<6;j++){
   dose+=mask(uv,dir*stepv*.073,scale,mat,p,n,limit,pix)*.79;
   dose+=mask(uv,t*dir*stepv*.218,scale,mat,p,n,limit,pix)*1.01;
   dose+=mask(uv,t*(t*dir)*stepv*.513,scale,mat,p,n,limit,pix)*1.2;
   dir=r*dir;
  }
  dose*=.162*(1.-smoothstep(27.,47.,-p.z));
 }
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 // In der Kompatibilitätsansicht wird schon in sRGB gemischt.
 dose=1.-sqrt(max(.0,1.-min(.643,dose)));
#endif
 ALBEDO=vec3(.006,.009,.014);
 ALPHA=min(.63,dose);
}
