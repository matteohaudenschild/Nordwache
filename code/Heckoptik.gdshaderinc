// Das Gehäuse trägt die unverzerrte Kontur. Leiter und Reflektoren
// bleiben dahinter und bewegen sich beim Vorbeigehen etwas versetzt.
vec3 rueckquellen(vec3 a){
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 return a*(a*(a*.305306+.682171)+.012523);
#else
 return a;
#endif
}
void rueckglas(vec3 original,vec2 blick,vec3 refl,float fr,float lamp,bool blink,
               inout vec3 c,inout vec3 e,inout float rough,inout float metal,inout float spec){
 vec2 p=(vec2(abs(original.x),original.y)-heck.xy)/heck.zw;
 bool glas=p.x>-.021 && p.y>-.018 && p.y<1.035;
 if(!glas){
  // Dritte Bremsleuchte und die schmalen Reflektoren in der Schürze.
  float led=.81+.19*smoothstep(.096,.287,abs(fract(original.x*81.)-.5));
  float lit=typ==7.?bremsen*led*1.95:.076*lamp;
  c=nordfarbe(vec3(.422,.027,.039)*led);
  e=vec3(.973,.038,.007)*(.084+lit)+environment_tone(refl,.928)*(.048+.133*fr);
  rough=.201;
  spec=.372;
 }else{
  float slot=dienst?5.:float(bauform);
  vec2 texel=vec2(.5,.125);
  vec2 offset=vec2(.0,.25+.125*slot);
  vec2 d=vec2(blick.x*sign(original.x),blick.y)*.009/heck.zw;
  vec2 uv=bauform==4?vec2(1.-p.y,p.x):vec2(p.x,1.-p.y);
  vec2 shift=bauform==4?vec2(-d.y,d.x):vec2(d.x,-d.y);
  vec2 first=texel*clamp(uv,vec2(.006,.019),vec2(.994,.981))+offset;
  vec4 origin=texture(optik,first+vec2(.5,.0));
  vec2 q=uv+shift*(.344+.857*origin.a);
  vec2 use=texel*clamp(q,vec2(.006,.019),vec2(.994,.981))+offset;
  vec4 face=texture(optik,use);
  vec4 lights=texture(optik,use+vec2(.5,.0));
  vec3 active_light=rueckquellen(lights.rgb);
  float seal=smoothstep(.0,.046,min(min(uv.y,1.-uv.y),min(uv.x,1.-uv.x)*2.7));
  float tail=face.a*(.025+.947*lamp);
  float stop=active_light.r*2.693*bremsen;
  float signal=blink?active_light.g*3.055:.0;
  float clear=rueckwaerts?active_light.b*2.17:.0;
  vec3 dome=environment_tone(refl,.334);
  c=face.rgb*(.093+.154*seal)*vec3(.855,.926,.953);
  float shoulder=exp(-abs(uv.y-.112-.055*uv.x)*58.);
  float bevel=smoothstep(.014,.079,abs(lights.a-origin.a));
  e=dome*(.071+fr*.291+.113*shoulder+.089*bevel);
  e+=vec3(.905,.041,.016)*tail+vec3(1.,.165,.046)*stop;
  e+=vec3(1.,.312,.022)*signal;
  e+=vec3(.886,.943,1.)*clear;
  e+=vec3(.036,.054,.084)*origin.a;
  rough=.186+.042*origin.a-.025*regen;
  metal=.168+.157*origin.a;
  spec=.414;
 }
}
