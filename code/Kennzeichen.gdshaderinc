// Die beiden festen Schilder und alle 36 Zeichen teilen eine einzige
// Atlastextur. Die Ableitungen am Zeichenwechsel beziehen sich auf das
// Schild und nicht auf die Position der Nachbarziffer im Atlas.
uniform vec4 kennung=vec4(0.,0.,0.,0.);
vec3 kennzeichen(vec2 uv,bool back){
 vec2 scale=vec2(1.,.21875);
 vec2 p=uv*scale+vec2(.0,back?.21875:.0);
 vec2 dx=dFdx(uv);
 vec2 dy=dFdy(uv);
 if(dienst)return textureGrad(schilder,uv,dx,dy).rgb;
 vec3 c=textureGrad(schilder,p,dx*scale,dy*scale).rgb;
 if(uv.x>.363 && uv.x<.934 && uv.y>.083 && uv.y<.917){
  bool upper=uv.x<.594;
  bool short_id=kennung.z<100.;
  float advance=upper?.11:(short_id?.121:.107);
  float x=(uv.x-(upper?.363:(short_id?.651:.606)))/advance;
  float column=floor(x);
  float slot=column<1.?kennung.x:kennung.y;
  if(!upper){
   float power=short_id?(column<1.?10.:1.):(column<1.?100.:(column<2.?10.:1.));
   slot=mod(floor(kennung.z/power),10.);
  }
  if(x>=.0 && column<((upper||short_id)?2.:3.)){
   vec2 local=vec2(fract(x),(uv.y-.083)/.834);
   vec2 cell=vec2(mod(slot,12.),floor(slot/12.));
   vec2 block=vec2(160.,320.)/2048.;
   vec2 xy=vec2(64.,960.)/2048.+block*(cell+clamp(local,.021,.979));
   vec2 grad=block/vec2(advance,.834);
   c=textureGrad(schilder,xy,dx*grad,dy*grad).rgb;
  }
 }
 if(back && uv.x>.259 && uv.x<.348 && uv.y<.478){
  vec2 rel=uv*vec2(2048.,448.)-vec2(628.,128.);
  float area=1.-smoothstep(66.,69.,length(rel));
  vec3 tone=kennung.w<1.?vec3(.543,.887,1.317):(kennung.w<2.?vec3(.695,1.127,.864):
                (kennung.w<3.?vec3(1.,.822,1.03):vec3(.724,.836,1.653)));
  c*=mix(vec3(1.),tone,area);
 }
 return c;
}
