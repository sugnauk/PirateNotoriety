shader_type spatial;
render_mode diffuse_burley;
varying vec2 pos;
void vertex(){
 pos=(MODEL_MATRIX*VERTEX).xz;
 VERTEX.y+=0.12*sin(pos.x*.18+TIME*1.4)+0.1*cos(pos.y*.23-TIME);
}
void fragment(){
 vec2 p=floor(pos*1.8)/1.8;
 float w=sin(p.x*.45+p.y*.22+TIME*.9)+sin(p.y*.72-p.x*.17-TIME*.7);
 ALBEDO=mix(vec3(.025,.15,.23),vec3(.11,.39,.43),floor((w+2.0)*2.0)/8.0);
 ALBEDO=mix(ALBEDO,vec3(.53,.77,.7),step(1.65,w)*.35);
 ROUGHNESS=.65;
}
