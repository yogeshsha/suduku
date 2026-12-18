#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uDark;
uniform float uIntensity;
uniform vec4 uColorA;
uniform vec4 uColorB;
uniform vec4 uColorC;

out vec4 fragColor;

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(
    mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
    mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
    u.y
  );
}

// Two-octave fbm keeps the full-screen shader cheap on mobile GPUs.
float fbm(vec2 p) {
  return 0.65 * noise(p) + 0.35 * noise(p * 2.03 + vec2(1.7, 9.2));
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec2 aspect = vec2(uSize.x / max(uSize.y, 1.0), 1.0);
  vec2 p = uv * aspect * 1.35;
  float t = uTime * 0.11;
  float speed = mix(1.0, 0.35, clamp(uDark, 0.0, 1.0));

  float n = fbm(p + vec2(t * 0.45 * speed, -t * 0.25 * speed));
  float n2 = fbm(
    p * 1.15 + vec2(3.1, 1.7) + vec2(-t * 0.32 * speed, t * 0.2 * speed)
  );
  float ribbonA = smoothstep(0.38, 0.85, n);
  float ribbonB = smoothstep(0.45, 0.9, n2);

  vec3 lightBase = vec3(1.0, 0.965, 0.928);
  vec3 darkBase = vec3(0.082, 0.055, 0.165);
  vec3 base = mix(lightBase, darkBase, clamp(uDark, 0.0, 1.0));

  float strength = clamp(uIntensity, 0.0, 1.5);
  vec3 col = base;
  col = mix(col, uColorA.rgb, ribbonA * mix(0.42, 0.34, uDark) * strength);
  col = mix(col, uColorB.rgb, ribbonB * mix(0.34, 0.30, uDark) * strength);

  float glow = smoothstep(0.95, 0.0, length(uv - vec2(0.12, 0.08)));
  col += uColorC.rgb * glow * mix(0.10, 0.16, uDark) * strength;

  float glow2 = smoothstep(0.85, 0.0, length(uv - vec2(0.92, 0.92)));
  col += uColorB.rgb * glow2 * mix(0.06, 0.10, uDark) * strength;

  float vignette = smoothstep(0.25, 1.05, length(uv - 0.5));
  col *= 1.0 - vignette * 0.14;

  float dither = (hash(uv * uSize) - 0.5) / 255.0;
  fragColor = vec4(col + dither, 1.0);
}
