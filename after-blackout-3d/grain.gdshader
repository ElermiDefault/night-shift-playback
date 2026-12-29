shader_type canvas_item;
render_mode unshaded;
uniform sampler2D frame : hint_screen_texture, filter_linear_mipmap;
uniform float fear = 0.0;
uniform float grain_strength = 0.030;
uniform bool lamp_on = true;
float hash(vec2 p) {
    return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}
void fragment() {
    vec2 uv = SCREEN_UV;
    // VHS-like soft optical detail on a fixed, low-resolution raster.
    vec2 grid = vec2(576.0,324.0);
    vec2 pix = (floor(uv*grid)+0.5)/grid;
    vec2 d = 0.75/grid;
    vec3 c = textureLod(frame,pix,0.0).rgb*0.52;
    c += (textureLod(frame,pix+vec2(d.x,0.0),0.0).rgb + textureLod(frame,pix-vec2(d.x,0.0),0.0).rgb +
          textureLod(frame,pix+vec2(0.0,d.y),0.0).rgb + textureLod(frame,pix-vec2(0.0,d.y),0.0).rgb)*0.12;
    float noise = hash(floor(uv*grid)+vec2(floor(TIME*18.0),floor(TIME*11.0)))-0.5;
    float vig = smoothstep(0.16,0.78,length((uv-0.5)*vec2(1.0,0.85)));
    float scan = sin(pix.y*grid.y*3.14159)*0.009;
    c = c*(1.0-vig*0.48);
    float luminance = dot(c,vec3(0.2126,0.7152,0.0722));
    c += (noise*grain_strength + scan)*smoothstep(0.003,0.12,luminance);
    if (!lamp_on) { c *= 0.72; }
    c *= 1.0-fear*vig*0.26;
    COLOR = vec4(max(c,vec3(0.0)),1.0);
}
