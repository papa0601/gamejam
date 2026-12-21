shader_type canvas_item;
render_mode unshaded;

// FBM adapted from the Colorfulness Godot transfer kit.
uniform vec2 world_origin;
uniform vec2 world_x = vec2(1.0, 0.0);
uniform vec2 world_y = vec2(0.0, 1.0);
uniform float brightness = 1.0;
uniform float flow_offset;
// 보이는 버퍼 크기(논리 px). FRAGCOORD는 렌더러·뷰포트마다 원점·배율이 달라 UV × view_size로 정규화한다.
uniform vec2 view_size = vec2(480.0, 270.0);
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


void fragment() {
	vec2 screen = floor(UV * view_size) + 0.5;
	vec2 world = world_origin + world_x * screen.x + world_y * screen.y;
	vec2 cell = floor(world / 4.0) * 4.0;
	float radius = length(world);
	float angle = atan(world.y, world.x);
	float cloud = pow(fbm(cell / 260.0), 3.0);
	float orbit = 1.0 - step(1.0, abs(mod(radius + 80.0, 160.0) - 80.0));
	float arm = cos(angle * 6.0 - log(max(radius, 1.0)) * 14.0 + flow_offset);
	float disk = max(0.0, 1.0 - abs(radius - 950.0) / 430.0);
	vec3 base = vec3(0.035, 0.043, 0.085);
	vec3 color = base + vec3(0.14, 0.23, 0.47) * cloud;
	color += vec3(0.18, 0.085, 0.028) * disk * max(0.0, arm) * 0.5;
	color += vec3(0.035, 0.045, 0.065) * orbit;
	COLOR = vec4(floor(color * brightness * 64.0) / 64.0, 1.0);
}
