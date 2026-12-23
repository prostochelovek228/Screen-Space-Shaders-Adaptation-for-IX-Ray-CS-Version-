#ifndef SSS_PUDDLE_INCLUDED
#define SSS_PUDDLE_INCLUDED
Texture2D s_puddles_perlin;

#include "sss_puddle_settings.hlsli"

float2 PuddleSlope(float2 uv, float distanceVS, float rain)
{
    float speed = timers.x * (0.01f + 0.008f * saturate(rain * 1.5f));
    float2 a = s_nmap.Sample(smp_base, uv + float2(0.0f, speed)).xy;
    float2 b = s_nmap.Sample(smp_base, uv - float2(0.33f, speed)).xy;
    float2 wind = (a + b - 1.0f) * (0.05f + 0.10f * saturate(1.5f * rain));
    float2 rings = SSSRainRings(uv * 1.3f, distanceVS, rain);
    return wind * 0.666f + rings;
}

float PuddleCoverage(float2 localXZ, float2 worldXZ, float bottomGap, float wet)
{
    float2 uv = worldXZ * 0.49f;
    float noise = s_puddles_perlin.Sample(smp_base, uv).r;
    float field = saturate((noise - (1.0f - 1.1f * PuddleSize)) * wet);
    float border = max(0.01f, 0.3f * (1.0f - PuddleHardness));
    float fill = smoothstep(0.0f, border, field);
    float radius = lerp(0.44f, 0.94f, sqrt(wet)) + (noise - 0.5f) * 0.47f;
    float2 warped = localXZ + (noise - 0.5f) * float2(0.11f, -0.14f);
    float edge = length(warped) - radius;
    float aa = clamp(fwidth(edge), 0.015f, 0.10f);
    float outline = 1.0f - smoothstep(-aa, aa, edge);
    float bounds = 1.0f - smoothstep(0.89f, 1.0f, max(abs(localXZ.x), abs(localXZ.y)));
    float contact = smoothstep(0.0f, 0.008f, bottomGap) * (1.0f - smoothstep(0.055f, 0.105f, bottomGap));
    return fill * outline * bounds * contact * smoothstep(0.0f, 0.14f, wet);
}
#endif
