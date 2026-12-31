shader_type spatial;
render_mode cull_disabled,unshaded;
#include "res://code/Farbraum.gdshaderinc"
uniform float amber=0.;
uniform sampler2D farbe : source_color,repeat_disable,filter_linear_mipmap;
uniform float spaet=0.;
uniform float regen=0.;
#include "res://code/Kronenwechsel.gdshaderinc"
uniform float limit=151.;
varying vec2 erste;
varying vec2 zweite;
varying float anteil;
varying float licht;
varying float horizontal;
varying vec3 herbst;
void vertex(){
 vec3 anchor=MODEL_MATRIX[3].xyz;
 float variation=fract(sin(dot(anchor.xz,vec2(.713,.483)))*978.269);
 herbst=mix(vec3(.836,.935,1.123),vec3(1.217,1.037,.89),smoothstep(.07,.948,variation));
 vec3 aim=CAMERA_POSITION_WORLD-anchor;
 vec2 v=normalize(aim.xz+vec2(.0001));
 vec3 r=vec3(v.y,0.,-v.x);
 vec3 d=vec3(v.x,0.,v.y);
 float sx=length(MODEL_MATRIX[0].xyz);
 float sy=length(MODEL_MATRIX[1].xyz);
 float x=dot(normalize(MODEL_MATRIX[0].xz),v);
 float z=dot(normalize(MODEL_MATRIX[2].xz),v);
 float rotation=mod(atan(x,z)*(12./TAU)+12.,12.);
 float a=floor(rotation);
 float b=mod(a+1.,12.);
 vec2 uv=clamp(UV,vec2(.006),vec2(.994));
 erste=(uv+vec2(mod(a,4.),floor(a*.25)))*vec2(.25,1./3.);
 zweite=(uv+vec2(mod(b,4.),floor(b*.25)))*vec2(.25,1./3.);
 anteil=smoothstep(.111,.889,fract(rotation));
 float dist=kronenabstand(anchor,CAMERA_POSITION_WORLD,sy);
 fern=kronenanteil(dist);
 float vis=step(.00001,fern)*(1.-step(limit,dist));
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(r*sx*vis,0.),vec4(.0,sy*vis,.0,.0),vec4(d,.0),vec4(anchor,1.));
 licht=.5+.5*dot(vec2(-.839,.512),v);
 horizontal=dot(vec3(-.839,0.,.512),r);
}
void fragment(){
 vec4 f;
 if(anteil<=.0)f=texture(farbe,erste);
 else if(anteil>=1.)f=texture(farbe,zweite);
 else{
  vec4 a=texture(farbe,erste);
  vec4 b=texture(farbe,zweite);
  f=mix(a,b,anteil);
  f.rgb=(a.rgb*a.a*(1.-anteil)+b.rgb*b.a*anteil)/max(.003,f.a);
 }
 ALPHA=fern<=laubraster(FRAGCOORD.xy)?.0:f.a;
 ALPHA_SCISSOR_THRESHOLD=.361+.053*amber;
 float h=smoothstep(.0,.844,1.-UV.y);
 float scatter=clamp(licht+.711*horizontal*(UV.x-.5),0.,1.);
 vec3 day=vec3(.619,.721,.94)+vec3(.646,.572,.303)*scatter;
 vec3 dusk=vec3(.157,.173,.238)+vec3(.103,.087,.072)*(1.-scatter);
 // Subtile Himmelsreflexe auch auf den Schattenseiten fern der Kamera.
 vec3 fill=mix(vec3(.086,.112,.142),vec3(.055,.078,.073),spaet);
 fill=mix(fill,vec3(.089,.092,.123)*(1.-.515*spaet),amber);
 vec3 strength=mix(vec3(1.113,.961,1.108),vec3(1.016,.944,1.145),spaet);
 strength=mix(strength,vec3(.779,.944,1.197)+vec3(.191,.183,.124)*spaet,amber);
 vec3 c=herbst*f.rgb*mix(day,dusk,spaet)*(.916+.158*h)*strength;
 ALBEDO=(c+nordfarbe(fill)*(.76+.24*h))*(1.-.178*regen);
}
