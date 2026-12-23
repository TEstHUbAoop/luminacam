#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uIntensity;
uniform float uTone;      // -1.0 .. 1.0 (Photographic Styles Y-axis)
uniform float uColor;     // -1.0 .. 1.0 (Photographic Styles X-axis)
uniform float uVignette;  // 0.0 .. 1.0
uniform float uGrain;     // 0.0 .. 1.0
uniform float uGlow;      // 0.0 .. 1.0
uniform float uSoftSkin;  // 0.0 .. 1.0
uniform float uSplitX;    // 0.0 = full graded, >0 = before on left of uSplitX

uniform sampler2D uImage;
uniform sampler2D uLut;   // 1089 x 33 strip (33 slices of 33x33)

out vec4 fragColor;

const float LUT_SIZE = 33.0;
const float LUT_WIDTH = 1089.0; // 33.0 * 33.0

vec3 sampleLut3D(vec3 rgb) {
  vec3 c = clamp(rgb, 0.0, 1.0);
  float bScaled = c.b * (LUT_SIZE - 1.0);
  float b0 = floor(bScaled);
  float b1 = min(b0 + 1.0, LUT_SIZE - 1.0);
  float bFrac = bScaled - b0;

  float rCoord = c.r * (LUT_SIZE - 1.0);
  float gCoord = c.g * (LUT_SIZE - 1.0);

  vec2 uv0 = vec2((b0 * LUT_SIZE + rCoord + 0.5) / LUT_WIDTH, (gCoord + 0.5) / LUT_SIZE);
  vec2 uv1 = vec2((b1 * LUT_SIZE + rCoord + 0.5) / LUT_WIDTH, (gCoord + 0.5) / LUT_SIZE);

  vec3 col0 = texture(uLut, uv0).rgb;
  vec3 col1 = texture(uLut, uv1).rgb;
  return mix(col0, col1, bFrac);
}

float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec4 src = texture(uImage, uv);
  vec3 base = src.rgb;

  // Before/After split comparison
  if (uSplitX > 0.001 && uv.x < uSplitX) {
    fragColor = vec4(base, src.a);
    return;
  }

  // Soft skin / subtle bilateral-like frequency separation in GPU preview
  vec3 col = base;
  if (uSoftSkin > 0.01) {
    vec2 px = 2.0 / uSize;
    vec3 s1 = texture(uImage, uv + vec2(px.x, 0.0)).rgb;
    vec3 s2 = texture(uImage, uv - vec2(px.x, 0.0)).rgb;
    vec3 s3 = texture(uImage, uv + vec2(0.0, px.y)).rgb;
    vec3 s4 = texture(uImage, uv - vec2(0.0, px.y)).rgb;
    vec3 blur = (base + s1 + s2 + s3 + s4) * 0.2;
    float edge = clamp(length(base - blur) * 8.0, 0.0, 1.0);
    // Preserve high-frequency pores/edges while smoothing low-contrast skin
    col = mix(blur, base, max(edge, 1.0 - uSoftSkin * 0.65));
  }

  // Apply 33x33x33 3D LUT
  vec3 lutCol = sampleLut3D(col);
  col = mix(col, lutCol, clamp(uIntensity, 0.0, 1.0));

  // Photographic Styles 2D Pad: Tone (-1..1) & Color/Warmth (-1..1)
  if (abs(uTone) > 0.001) {
    float gamma = pow(2.0, -uTone * 0.35);
    col = pow(clamp(col, 0.0, 1.0), vec3(gamma));
    vec3 sCurve = col * col * (3.0 - 2.0 * col);
    col = mix(col, sCurve, -uTone * 0.25);
  }
  if (abs(uColor) > 0.001) {
    float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
    col = mix(vec3(luma), col, 1.0 + uColor * 0.35);
    col.r *= 1.0 + uColor * 0.08;
    col.b *= 1.0 - uColor * 0.08;
  }

  // Dreamy highlight glow
  if (uGlow > 0.01) {
    float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
    float hi = smoothstep(0.6, 1.0, luma);
    col += vec3(hi * uGlow * 0.14);
  }

  // Vignette
  if (uVignette > 0.01) {
    float dist = distance(uv, vec2(0.5));
    float vig = smoothstep(0.38, 0.92, dist);
    col *= 1.0 - vig * uVignette * 0.55;
  }

  // Subtle film grain
  if (uGrain > 0.01) {
    float n = (hash12(FlutterFragCoord().xy) - 0.5) * uGrain * 0.09;
    col += vec3(n);
  }

  fragColor = vec4(clamp(col, 0.0, 1.0), src.a);
}
