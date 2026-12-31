// Farbauftrag und Belag teilen denselben Wasserspiegel, Tropfen und Glanz.
// Der Blick auf eine Pfütze bleibt am Übergang zur Markierung durchgehend.
uniform sampler2D dach:repeat_disable,filter_linear;
vec2 tropfen(vec2 p,float t){
 vec2 cell=floor(p);
 float seed=fract(sin(dot(cell,vec2(12.69,52.715)))*624.212);
 float u=fract(t*1.019+seed);
 vec2 d=fract(p)-.5+vec2(.144*sin(seed*16.),.17*cos(seed*50.));
 float v=length(d)-u*.361;
 return d*max(0.,1.-abs(v)*26.)*(1.-u)*step(.26,seed);
}
vec3 wasserfilm(vec3 path,vec4 detail,float r,float light,float occlusion,
               inout vec3 rgb,inout vec3 surface,out float wet){
 float fresnel=pow(1.-clamp(-normalize(path).y,.0,1.),2.);
 float pool=smoothstep(.499,.685,detail.b-.065*r-.34*detail.g);
 float roof=textureLod(dach,(world.xz+vec2(256.,231.))/512.,.0).r;
 float open_sky=1.-smoothstep(.004,.099,roof);
 wet=nass*regen*(.312+.688*pool)*(.073+.927*open_sky);
 vec2 ripple=tropfen(world.xz*1.84,TIME*1.16)*open_sky;
 vec2 bump=(surface.rg-.5)*mix(.17,.032,pool)+ripple*.067;
 vec3 image=mix(vec3(.424,.513,.597),vec3(.278,.252,.324),spaet);
 if (spiegel>.5){
  vec3 tap=spiegelprobe(spiegelpunkt,bump);
  image=mix(image,texture(nassbild,tap.xy).rgb,tap.z);
 }
 float amount=wet*(.123+.552*fresnel+.123*pool);
 vec3 reflected=(image*amount+vec3(.12,.134,.18)*wet*.174)*occlusion+light*vec3(.027,.018,.009)*open_sky;
 rgb*=1.-wet*.589;
 surface.rg+=ripple*.39;
 return reflected;
}
