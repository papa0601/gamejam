shader_type canvas_item;

uniform float scroll_offset;
uniform float pixel_size = 8.0;
varying vec2 scene_pixel;

void vertex() {
    scene_pixel = VERTEX;
}

float hash(vec2 p)
{
    return fract(
        sin(dot(p, vec2(127.1,311.7)))
        * 43758.5453123
    );
}

float noise(vec2 p)
{
    vec2 i = floor(p);
    vec2 f = fract(p);

    float a = hash(i);
    float b = hash(i + vec2(1.0,0.0));
    float c = hash(i + vec2(0.0,1.0));
    float d = hash(i + vec2(1.0,1.0));

    vec2 u = f * f * (3.0 - 2.0 * f);

    return mix(a,b,u.x)
        + (c-a)*u.y*(1.0-u.x)
        + (d-b)*u.x*u.y;
}

float fbm(vec2 p)
{
    float value = 0.0;
    float amplitude = 0.5;

    for(int i = 0; i < 5; i++)
    {
        value += noise(p) * amplitude;

        p *= 2.0;
        amplitude *= 0.5;
    }

    return value;
}

void fragment()
{
    // 씬 좌표에서 양자화해 창 크기와 관계없이 행성·별과 격자 원점을 공유합니다.
    vec2 pixel = floor(scene_pixel / pixel_size) * pixel_size;
    pixel.x += floor(scroll_offset * 0.04 / pixel_size) * pixel_size;
    vec2 uv = pixel / vec2(1920.0, 1080.0);

    vec3 bg = vec3(0.01, 0.015, 0.03);

    vec3 nebula = vec3(0.08, 0.15, 0.35);
	
    float n = fbm(uv * 4.0);

    n = pow(n, 3.0);
	
	vec3 color = bg + nebula * n;
	color = floor(color * 16.0) / 16.0;
	COLOR = vec4(color, 1.0);
}