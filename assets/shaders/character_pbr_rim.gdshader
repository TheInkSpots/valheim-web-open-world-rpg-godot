shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;
// Opaque stylized-realistic low-poly PBR shader for characters & creatures (NO ALPHA writes).
// Supports Albedo + Normal + packed ORM (R=AO, G=Roughness, B=Metallic) and subtle Nordic Fresnel rim.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_albedo_tex = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool has_normal_tex = false;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_enable;
uniform bool has_orm_tex = false;

uniform vec3 albedo_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.80;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform vec3 rim_color : source_color = vec3(0.62, 0.74, 0.88);
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.34;
uniform vec3 emission_color : source_color = vec3(0.0, 0.0, 0.0);
uniform float emission_energy : hint_range(0.0, 4.0) = 0.0;

void fragment() {
	vec3 base = albedo_tint;
	if (has_albedo_tex) {
		base *= texture(albedo_tex, UV).rgb;
	}
	float r_out = roughness_val;
	float m_out = metallic_val;
	if (has_orm_tex) {
		vec3 orm = texture(orm_tex, UV).rgb;
		base *= mix(0.65, 1.0, orm.r);
		r_out = orm.g;
		m_out = orm.b;
	}
	if (has_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 0.90;
	}

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	ALBEDO = clamp(base, vec3(0.0), vec3(1.0));
	ROUGHNESS = r_out;
	METALLIC = m_out;
	EMISSION = emission_color * emission_energy + rim_color * fresnel * rim_strength;
}
