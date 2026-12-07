shader_type canvas_item;

void fragment() {
	vec4 pixel = COLOR;
	float low = min(pixel.r, min(pixel.g, pixel.b));
	float high = max(pixel.r, max(pixel.g, pixel.b));
	float hue = (pixel.g - pixel.b) / max(high - low, 0.001);
	float gold = smoothstep(0.58, 0.78, hue) * smoothstep(0.48, 0.72, high);
	float gray = dot(pixel.rgb, vec3(0.299, 0.587, 0.114)) * 0.70;
	pixel.rgb = mix(vec3(gray * 0.94, gray * 0.99, gray * 1.08), pixel.rgb, gold);
	COLOR = pixel;
}
