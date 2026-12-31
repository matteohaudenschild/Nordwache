shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
#include "res://code/Kronenwechsel.gdshaderinc"
uniform sampler2D farbe : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float wind=.012;
uniform float regen=0.;
uniform float spaet=0.;
uniform bool gold=false;
varying vec3 filterton;
varying vec3 beleuchtung;
varying float distanz_zum_blatt;
varying float ruecklicht;

void vertex(){
 vec3 anchor=MODEL_MATRIX[3].xyz;
 fern=kronenanteil(kronenabstand(anchor,CAMERA_POSITION_WORLD,length(MODEL_MATRIX[1].xyz)));
 vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float h=max(.0,world.y-anchor.y);
 distanz_zum_blatt=length(CAMERA_POSITION_WORLD-world);
 vec2 gust=vec2(dot(anchor.xz,vec2(.521,.184)),dot(anchor.xz,vec2(-.271,.453)));
 float gusting=sin(TIME*1.07+gust.x+h*.277)+.437*sin(TIME*2.176+gust.y+world.x*.534);
 float tremble=sin(TIME*3.13+world.z*4.86+world.y*4.39);
 VERTEX.xz+=wind*(.044*h*h*gusting+.426*tremble)*vec2(.938,.39);
 float variation=fract(sin(dot(anchor.xz,vec2(.713,.483)))*978.269);
 filterton=mix(vec3(.836,.935,1.123),vec3(1.217,1.037,.89),smoothstep(.07,.948,variation));
 vec3 sun=normalize(mix(vec3(-.905,.803,.548),vec3(.76,.193,.59),spaet));
 vec3 to_eye=normalize(CAMERA_POSITION_WORLD-world);
 // Der Lichtdurchlass ist in der lokalen X- und Z-Richtung gespeichert.
 vec2 axis=vec2(dot(sun,normalize(MODEL_MATRIX[0].xyz)),dot(sun,normalize(MODEL_MATRIX[2].xyz)));
 vec2 key=vec2(axis.x<.0?COLOR.g:COLOR.r,axis.y<.0?COLOR.a:COLOR.b);
 float pass_light=dot(key,abs(axis))/max(.05,abs(axis.x)+abs(axis.y));
 float sky=sqrt(clamp(UV2.x,0.,1.));
 float direct=sqrt(max(.0,pass_light));
 float outer=clamp(dot(normalize(MODEL_NORMAL_MATRIX*NORMAL),sun)*.65+.54,.0,1.);
 beleuchtung=vec3(sky,direct*(.72+.28*outer),UV2.y);
 ruecklicht=pow(max(.0,-dot(to_eye,sun)),3.);
}

void fragment(){
 vec4 leaf=texture(farbe,UV,-.33);
 ALPHA=fern>laubraster(FRAGCOORD.xy)?.0:leaf.a;
 ALPHA_SCISSOR_THRESHOLD=mix(.518,.368,smoothstep(7.,24.,distanz_zum_blatt));
 if(!FRONT_FACING)NORMAL=-NORMAL;
 float sky=beleuchtung.x;
 float durch=beleuchtung.y;
 float oben=beleuchtung.z;
 float nah=1.-smoothstep(4.,14.,distanz_zum_blatt);
 vec3 feinstruktur=texture(relief,UV,-.19).rgb;
 float seite=clamp(.57+1.23*(feinstruktur.x-.5)-.87*(feinstruktur.y-.5),.03,1.);
 float licht=durch*(.637+.691*seite)*(.932-.49*regen);
 vec3 ton=gold?vec3(.402,.63,.55):vec3(1.047,1.132,1.139);
 vec3 c=leaf.rgb*filterton*ton*mix(.725,1.,oben)*(1.-regen*.125);
 vec3 streu=mix(vec3(.48,.578,.732),vec3(1.39,1.37,1.27),sky);
 ALBEDO=c*(streu+vec3(.444,.369,.115)*licht);
 float blau=.022+.053*sky;
 vec3 sonnig=vec3(1.162,1.019,.531)*(.359+.281*ruecklicht)*licht;
 EMISSION=c*(sonnig+vec3(.74,.867,1.18)*blau)*(1.-spaet*.864);
 ROUGHNESS=.795;
 NORMAL_MAP=feinstruktur;
 NORMAL_MAP_DEPTH=.246*nah;
}
