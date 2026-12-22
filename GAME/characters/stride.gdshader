shader_type canvas_item;

// The approved turn and switch poses have stationary feet. While moving,
// sample the boots from this actor's run or jump cell in the same sheet.
instance uniform vec2 boots_cell = vec2(-1.0);
instance uniform bool reverse_boots = false;
instance uniform vec2 contact_cell = vec2(-1.0);
instance uniform bool reverse_contact = false;
instance uniform float wall_side = 0.0;
instance uniform float wall_distance = 24.0;
instance uniform bool hollow = false;
instance uniform float projection = 0.0;
// Actual replay progress drives the sweep, scan and last-second pulse.
instance uniform vec3 hologram = vec3(-1.0, 0.0, 0.0);

void fragment() {
	vec2 cell = mod(UV / TEXTURE_PIXEL_SIZE, 80.0);
	if (contact_cell.x >= 0.0 && (cell.y < 39.0 || cell.y >= 56.0)) {
		vec2 contact = vec2(reverse_contact ? 80.0 - cell.x : cell.x, cell.y);
		COLOR = texture(TEXTURE, (contact_cell * 80.0 + contact) * TEXTURE_PIXEL_SIZE);
	}
	if (boots_cell.x >= 0.0 && cell.y >= 60.0) {
		vec2 boots = vec2(reverse_boots ? 80.0 - cell.x : cell.x, cell.y);
		COLOR = texture(TEXTURE, (boots_cell * 80.0 + boots) * TEXTURE_PIXEL_SIZE);
	}
	// Clip an extended glove at a solid side contact.
	if ((cell.x - 40.0) * wall_side > wall_distance) {
		COLOR.a = 0.0;
	}
	if (projection > 0.0 && COLOR.a > 0.0) {
		vec2 d = TEXTURE_PIXEL_SIZE * 2.0;
		float inner = min(min(texture(TEXTURE, UV + vec2(d.x, 0)).a, texture(TEXTURE, UV - vec2(d.x, 0)).a),
						  min(texture(TEXTURE, UV + vec2(0, d.y)).a, texture(TEXTURE, UV - vec2(0, d.y)).a));
		// Keep the visor slit in the hollow origin, without filling the suit.
		float visor = cell.y < 38.0 && COLOR.g > 0.88 && COLOR.r < 0.35 ? 0.68 : 0.0;
		float fill = hollow ? visor : 0.13 + COLOR.b * 0.48;
		COLOR = vec4(0.35, 0.93, 1.0, projection * mix(1.0, fill, inner));
	}
	if (hologram.x >= 0.0) {
		float scan = step(6.0, mod(cell.y + hologram.y * 12.0, 8.0));
		float core = smoothstep(10.0, 18.0, cell.y) * (1.0 - smoothstep(59.0, 68.0, cell.y));
		COLOR.rgb *= 1.0 - core * (0.11 * scan + 0.24 * hologram.z);
		if (hologram.x < 1.0) {
			float front = cell.y - mix(72.0, 2.0, hologram.x);
			COLOR.a *= mix(0.32, 1.0, smoothstep(-4.0, 0.0, front));
			COLOR.rgb += vec3(0.42) * (1.0 - smoothstep(0.0, 4.0, abs(front)));
		}
	}
}
