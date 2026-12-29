shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The mesh stores fabric type in UV.x, with local coordinates to keep the weave
// attached to the animated body. Fade each fine band below its pixel footprint.
varying vec3 local_point;
void vertex() {
	local_point = VERTEX;
}
float thread(float p) {
	float footprint = max(fwidth(p),0.002);
	float d = abs(fract(p+0.5)-0.5);
	return (1.0-smoothstep(0.025,0.07+footprint*0.55,d))*(1.0-smoothstep(0.15,0.62,footprint));
}
void fragment() {
	vec3 base = COLOR.rgb;
	ROUGHNESS = 0.75;
	if (UV.x>2.5) {
		ROUGHNESS = 0.32;
		METALLIC = 0.26;
	} else if (UV.x>0.5) {
		vec2 cloth = vec2(local_point.x+local_point.z*.47,local_point.y);
		float twill = thread((cloth.y+cloth.x)*137.0);
		float stripe = thread(cloth.x*24.0);
		float brocade = thread((cloth.x+cloth.y)*8.0)+thread((cloth.x-cloth.y)*8.0);
		float detail = UV.x>1.5 ? brocade*.13 : stripe*.21;
		base *= 0.975 + detail + twill*.07;
		base += vec3(.12,.10,.07)*detail;
		ROUGHNESS = UV.x>1.5 ? .47 : .63;
		RIM = .12;
		RIM_TINT = .65;
	}
	ALBEDO = base;
}
