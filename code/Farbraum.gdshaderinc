// Die in Blender und in den Generatoren gemischten Farben sind sRGB.
// Farbtexturen mit source_color liest der Renderer bereits passend.
// Nur die von Hand gewählten Töne und Vertexfarben hier umrechnen.
vec3 nordfarbe(vec3 col){
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 return col;
#else
 vec3 u=clamp(col,vec3(0.),vec3(1.));
 vec3 base=max(u/12.92,u*(u*(u*.305306+.682171)+.012523));
 return base+max(col-1.,vec3(0.))*1.56;
#endif
}
