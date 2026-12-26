#version 460 core
#include <flutter/runtime_effect.glsl>
// Glass som bryter lyset fra det som ligger bak: uskarpt i midten, bøyd og
// med fargespredning mot kanten, mørk ytterkant og lys kant oppe og nede.
precision highp float;

uniform vec2 uSize;   // settes av Flutter
uniform vec4 uRect;   // x, y, bredde, høyde i fysiske piksler
uniform float uRadius;
uniform float uPx;    // fysiske piksler per punkt
uniform vec4 uTint;   // farge og styrke
uniform float uRim;   // styrken på lyskanten
uniform sampler2D uTex;
out vec4 color;

vec3 at(vec2 p) {
  return texture(uTex, clamp(p / uSize, 0.001, 0.999)).rgb;
}

vec3 blurred(vec2 p, float r) {
  vec3 sum = at(p);
  for (int i = 1; i < 16; i++) {
    float a = float(i) * 2.39996;
    sum += at(p + vec2(cos(a), sin(a)) * r * sqrt(float(i) / 15.0));
  }
  return sum / 16.0;
}

float dist(vec2 p, vec2 b) {
  vec2 q = abs(p) - b + uRadius;
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - uRadius;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 b = uRect.zw * 0.5, p = frag - uRect.xy - b;
  float depth = -dist(p, b);
  vec2 n = vec2(dist(p + vec2(1, 0), b) - dist(p - vec2(1, 0), b),
                dist(p + vec2(0, 1), b) - dist(p - vec2(0, 1), b));
  n /= max(length(n), 0.001);

  float t = clamp(1.0 - depth / (18.0 * uPx), 0.0, 1.0);
  float bend = t * t * t * 34.0 * uPx;
  float r = mix(9.0, 2.5, t) * uPx;
  vec3 c = blurred(frag - n * bend, r);
  if (t > 0.05) {
    c.r = blurred(frag - n * bend * 1.12, r).r;
    c.b = blurred(frag - n * bend * 0.88, r).b;
  }
  float grey = dot(c, vec3(0.2126, 0.7152, 0.0722));
  c = clamp(mix(vec3(grey), c, 1.5), 0.0, 1.0);
  c = mix(c, uTint.rgb, uTint.a);

  float facing = abs(dot(n, normalize(vec2(-0.45, -0.9))));
  c *= 1.0 - 0.22 * smoothstep(4.0 * uPx, 0.0, depth);
  c += uRim * (0.12 + 0.88 * facing * facing) * smoothstep(1.4 * uPx, 0.3 * uPx, depth);
  color = vec4(clamp(c, 0.0, 1.0), 1.0);
}
