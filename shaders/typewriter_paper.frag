#version 460 core
#include <flutter/runtime_effect.glsl>

// Uniform float indices (exact 1:1 mapping with Dart FragmentShader.setFloat):
// 0: uWidth
// 1: uHeight
// 2: uEmitterX
// 3: uEmitterY
// 4: uLightIntensity  (0.0 = Off, ~0.50 = Low, ~0.76 = Med, 1.0 = High)
// 5: uSpreadRad       (beam half-angle in radians)
// 6: uReachPx         (beam throw distance in px)
// 7: uDaylight        (0.0 = Night Studio, 1.0 = Warm Ambient Daylight)
// 8: uScrollY         (vertical paper feed offset in px)
// 9: uPaperTopY       (top edge of curved paper in px)
// 10: uRailY          (horizontal guide rail center Y in px)

uniform float uWidth;
uniform float uHeight;
uniform float uEmitterX;
uniform float uEmitterY;
uniform float uLightIntensity;
uniform float uSpreadRad;
uniform float uReachPx;
uniform float uDaylight;
uniform float uScrollY;
uniform float uPaperTopY;
uniform float uRailY;

out vec4 fragColor;

float hash21(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float valueNoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  float a = hash21(i);
  float b = hash21(i + vec2(1.0, 0.0));
  float c = hash21(i + vec2(0.0, 1.0));
  float d = hash21(i + vec2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void main() {
  vec2 pos = FlutterFragCoord().xy;

  // Scrolling paper-space coordinates so paper fiber moves upward in lockstep
  // with typed text lines as uScrollY increases.
  vec2 paperCoord = vec2(pos.x, pos.y + uScrollY);

  // Subtle multi-scale vintage cotton paper grain.
  float coarseGrain = valueNoise(paperCoord * 0.14);
  float fineGrain = valueNoise(paperCoord * 0.62 + vec2(17.3, 9.1));
  float fiberGrain = valueNoise(vec2(paperCoord.x * 0.22, paperCoord.y * 0.85));
  float grain = (coarseGrain * 0.45 + fineGrain * 0.35 + fiberGrain * 0.20) - 0.5;

  // 1. Cylindrical top platen curvature shading:
  // Upper ~36% of the paper above the rail visibly curves away into darkness.
  float activeSpan = max(uRailY - uPaperTopY, 1.0);
  float topProgress = clamp((pos.y - uPaperTopY) / (activeSpan * 0.42), 0.0, 1.0);
  float platenCurve = smoothstep(0.0, 1.0, topProgress);
  float platenShade = mix(0.46, 1.0, pow(platenCurve, 0.72));

  // Subtle horizontal cylindrical edge falloff on left & right curved shoulders.
  float normX = (pos.x / max(uWidth, 1.0)) * 2.0 - 1.0;
  float edgeVignette = 1.0 - 0.07 * pow(abs(normX), 2.4);

  // 2. Rail cast shadow below the horizontal guide rail (control deck backdrop).
  float belowRail = max(pos.y - uRailY, 0.0);
  float railShadow = 1.0;
  if (belowRail > 0.0) {
    float nearRailShadow = 1.0 - 0.34 * exp(-belowRail / 24.0);
    float lowerDepth = mix(0.84, 0.66, clamp(belowRail / max(uHeight - uRailY, 1.0), 0.0, 1.0));
    railShadow = nearRailShadow * lowerDepth;
  }

  // Base unlit charcoal-taupe paper (#2C2B28) vs daylight warm parchment (#DFD6C5).
  vec3 nightPaperBase = vec3(0.173, 0.169, 0.157);
  vec3 dayPaperBase = vec3(0.855, 0.816, 0.745);
  vec3 basePaper = mix(nightPaperBase, dayPaperBase, uDaylight);

  // Apply gentle grain + platen curvature + rail shadow.
  float grainAmp = mix(0.022, 0.030, uDaylight);
  vec3 shadedPaper = basePaper * (platenShade * edgeVignette * railShadow);
  shadedPaper += vec3(grain * grainAmp);

  // 3. Conical upward tungsten reading lamp spotlight from the carriage emitter slit.
  // Emitter sits on top-center of the pill right beneath the T-bar striker.
  vec2 delta = pos - vec2(uEmitterX, uEmitterY);
  // Upward distance above emitter slit (positive upward in Flutter screen coords).
  float upY = -delta.y;

  float beamStrength = 0.0;
  float coreHotspot = 0.0;

  if (uLightIntensity > 0.001 && pos.y <= uRailY + 6.0) {
    // Soft upward mask so light stays cleanly above the guide rail / emitter plane.
    float aboveMask = smoothstep(-5.0, 10.0, upY);

    // Distance from emitter with slight horizontal compression near the slit
    // to mimic a physical horizontal slit aperture (~18px wide).
    float slitX = max(abs(delta.x) - 7.5, 0.0);
    float effDist = length(vec2(slitX, max(upY, 0.0)));

    // Beam angle relative to straight up (0 = vertical axis).
    // Small virtual focal offset behind the slit produces a natural wide base.
    float angle = atan(slitX, max(upY + 12.0, 0.001));
    float halfAngle = max(uSpreadRad, 0.12);

    // Dual-lobe soft angular feathering (crisp inner cone + velvety penumbra).
    float innerCone = 1.0 - smoothstep(halfAngle * 0.28, halfAngle * 1.02, angle);
    float outerPenumbra = 1.0 - smoothstep(halfAngle * 0.55, halfAngle * 1.38, angle);
    float angularFalloff = mix(outerPenumbra, innerCone, 0.62);

    // Throw / reach distance falloff.
    float reach = max(uReachPx, 24.0);
    float normDist = clamp(effDist / reach, 0.0, 1.0);
    float radialFalloff = pow(1.0 - normDist, 1.75);

    // Concentrated bright tungsten hotspot immediately above the emitter slit.
    coreHotspot = exp(-effDist / (reach * 0.24)) *
        (1.0 - smoothstep(halfAngle * 0.25, halfAngle * 1.15, angle)) *
        aboveMask;

    beamStrength = angularFalloff * radialFalloff * aboveMask * uLightIntensity;
    coreHotspot *= uLightIntensity;
  }

  // Warm tungsten color ramp:
  // Outer beam falloff (#8A7254) -> Lit mid paper (#D9B382) -> Hotspot (#F2D4A7 -> #FFE0A8).
  vec3 outerSepia = vec3(0.541, 0.447, 0.329);
  vec3 midWarm = vec3(0.851, 0.702, 0.510);
  vec3 hotTungsten = vec3(0.955, 0.838, 0.660);
  vec3 slitCore = vec3(1.000, 0.855, 0.585);

  // Combine physical light response on paper surface.
  float litCurve = clamp(beamStrength * 1.35 + coreHotspot * 0.55, 0.0, 1.0);
  vec3 lampColor = mix(outerSepia, midWarm, smoothstep(0.05, 0.52, litCurve));
  lampColor = mix(lampColor, hotTungsten, smoothstep(0.45, 0.88, litCurve));
  lampColor = mix(lampColor, slitCore, smoothstep(0.72, 1.0, coreHotspot));

  // Paper grain stays subtly tactile inside the lit cone too.
  vec3 litPaper = (lampColor + vec3(grain * 0.028)) * (platenShade * edgeVignette);

  // In night mode, spotlight fully illuminates the dark paper;
  // in daylight mode, lamp adds a subtle warm golden tungsten accent.
  float nightBlend = clamp(litCurve * 0.96, 0.0, 1.0);
  vec3 nightResult = mix(shadedPaper, litPaper, nightBlend);
  // Extra gentle additive tungsten bloom right at the slit base.
  nightResult += slitCore * (coreHotspot * coreHotspot * 0.14 * platenShade);

  vec3 dayResult = shadedPaper + (hotTungsten - dayPaperBase * 0.85) * (litCurve * 0.28);

  vec3 finalColor = mix(nightResult, dayResult, uDaylight);

  // Subtle fade into dark charcoal right at the very top curve edge (#171715).
  float topEdgeFade = smoothstep(0.0, 14.0, pos.y - uPaperTopY);
  vec3 studioDark = vec3(0.082, 0.082, 0.075);
  finalColor = mix(studioDark, finalColor, mix(0.55, 1.0, topEdgeFade));

  fragColor = vec4(clamp(finalColor, 0.0, 1.0), 1.0);
}

