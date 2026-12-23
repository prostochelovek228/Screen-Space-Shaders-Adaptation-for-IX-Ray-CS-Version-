#ifndef SSS_LENS_INCLUDED
#define SSS_LENS_INCLUDED
Texture2D s_lenscolors;
Texture2D s_lensdirt;
Texture2D s_starburst;
Texture2D s_lensbloom;

float3 SSSLens(float3 color, float2 uv)
{
    uint w, h;
    s_lensbloom.GetDimensions(w, h);
    if (w < 2 || h < 2) return color;
    float2 delta = uv - 0.5f;
    float2 lensUV = delta * 2.0f;
    lensUV.y *= pos_decompression_params2.y / max(pos_decompression_params2.x, 1.0f);
    float r = max(length(lensUV), 1e-5f);
    float k = 2.0f * atan2(r, rcp(tan(2.5f))) / (r * 5.0f);
    float2 origin = lensUV * (0.5f / k);
    float3 flare = 0.0f;
    static const float scales[4] = { -0.5f, -1.0f, 1.0f, 0.5f };
    [unroll]
    for (int i = 0; i < 4; ++i)
    {
        float2 offset = origin * scales[i];
        float2 tc = 0.5f + offset;
        float3 glow = s_lensbloom.SampleLevel(smp_rtlinear, saturate(tc), 0).rgb;
        float energy = max(glow.x, max(glow.y, glow.z));
        float fade = smoothstep(-0.02f, 0.15f, length(offset));
        fade *= 1.0f - smoothstep(0.46f, 0.5f, max(abs(offset.x), abs(offset.y)));
        flare = max(flare, saturate(glow) * smoothstep(0.75f, 3.5f, energy)) * fade;
    }
    float angle = acos(clamp(delta.x / max(length(delta), 1e-5f), -1.0f, 1.0f)) * 2.0f;
    float rotation = m_V._13 + 2.0f * m_V._22;
    float star = s_starburst.SampleLevel(smp_base, frac(angle + rotation).xx, 0).r;
    star *= s_starburst.SampleLevel(smp_base, frac(angle - rotation).xx, 0).r;
    flare *= s_lenscolors.SampleLevel(smp_linear, uv, 0).rgb;
    flare = saturate(flare * star * SSS_LENS_STRENGTH);
    flare *= 0.5f / (0.5f + flare);
    float3 bloom = max(0.0f, s_lensbloom.SampleLevel(smp_rtlinear, uv, 0).rgb);
    float3 dirt = s_lensdirt.SampleLevel(smp_rtlinear, uv, 0).rgb;
    float3 veil = dirt * saturate(bloom - 0.35f) * (2.5f * SSS_DIRT_STRENGTH);
    return color + (1.0f - saturate(color)) * saturate(flare * 0.24f + veil * 0.065f);
}
#endif
