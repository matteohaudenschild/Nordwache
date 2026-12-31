// Bindekoordinaten in Millimetern. Deckung der weichen Haarspitzen und der
// einzelnen Strähnen verrechnen wir im undurchsichtigen Hautmaterial.
uniform sampler2D bogen:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform vec4 ton:source_color=vec4(.19,.132,.102,1.);
uniform vec4 profil=vec4(11.9,3.8,.93,.8);
uniform bool schmal=false;
float braue(vec2 p,float frontal){
 float x=abs(p.x);
 float u=clamp((x-(schmal?11.2:9.6))/(schmal?46.8:50.1),.0,1.);
 float outer=u*u;
 float h=profil.x+profil.y*(1.-pow(abs(1.-u*1.918),2.))+profil.w*u;
 h-=smoothstep(.675,1.,u)*(schmal?1.77:3.26);
 h+=smoothstep(.0,13.,p.x)*.35;
 float y=p.y-h;
 float px=max(.096,fwidth(y));
 float spread=(schmal?2.54:3.39)*(.97-.66*outer);
 float inside=smoothstep(.0,.118,u)*(1.-smoothstep(.793,1.,u));
 float density=inside*(1.-smoothstep(.03*spread,1.35*spread+px*.26,abs(y)));
 float center=schmal?.472+.024*pow(2.*abs(u-.48),4.):.349+.255*(u-.444)*(u-.444)+.302*max(.0,u-.431)*max(.0,u-.431);
 float v=center-y*(schmal?.0131:.0172);
 vec2 uv=vec2(mix(.032,schmal?.835:.942,u),v);
 if(p.x<.0)uv=vec2(1.-uv.x,v+(schmal?.229:.27));
 float fibre=texture(bogen,uv).a;
 float span=1.-smoothstep(spread*1.1,spread*1.9+px*.231,abs(y));
 float hair=1.-exp2(-4.2*fibre);
 float weight=(hair*.555+.88*density)*span;
 float far=1.-smoothstep(1.34,4.05,px);
 weight=mix(density*1.97/(1.+px*.233),weight,far);
 return clamp(weight*.93,.0,.989)*profil.z*frontal;
}
