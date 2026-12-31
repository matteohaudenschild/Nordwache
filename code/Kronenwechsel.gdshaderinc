// Deckungsgleicher Wechsel im selben Bild, auch in Spiegeln. Godot
// prüft die Sichtweite am Zentrum der eigenen Baum-AABB (5,64 m).
uniform float abstand=14.;
uniform float uebergang=3.8;
varying float fern;
float kronenabstand(vec3 ort,vec3 auge,float scale_y){
 return length(auge-ort-vec3(.0,5.64*scale_y,.0));
}
float kronenanteil(float distanz){
 return clamp((distanz-abstand)/max(.001,uebergang)+1.,.0,1.);
}
// Zeitunabhängiges Raster. Je Pixel ist genau eine Detailstufe sichtbar.
float laubraster(vec2 p){
 return fract(52.982*.99999*fract(dot(floor(p),vec2(.06711056,.00583715))));
}
