#ifndef SSS_ATMOSPHERE
#define SSS_ATMOSPHERE

float SSSPermute(float x)
{
    float v = (x * 34.0f + 1.0f) * x;
    return v - floor(v / 289.0f) * 289.0f;
}

float3 SSSDebandSky(float3 color, float2 uv, float2 texel)
{
    float seed = frac(dot(uv / texel, float2(0.06711056f, 0.00583715f)));
    float phase = SSSPermute(SSSPermute(SSSPermute(uv.x) + uv.y) + seed);
    float2 axis;
    sincos(phase, axis.y, axis.x);
    static const float2 taps[4] = { float2(1,1), float2(-1,-1), float2(-1,1), float2(1,-1) };
    [unroll]
    for (int n = 1; n <= 2; ++n)
    {
        phase = SSSPermute(phase);
        float step = 0.5f * n;
        float2 radius = phase * 0.0033f * 48.0f * step * step * texel;
        float3 avg = 0.0f;
        float3 maxDiff = 0.0f;
        [unroll]
        for (int j = 0; j < 4; ++j)
        {
            float2 tc = saturate(uv + radius * axis * taps[j]);
            float3 sampleColor = s_base0.SampleLevel(smp_rtlinear, tc, 0).rgb;
            avg += sampleColor * 0.25f;
            maxDiff = max(maxDiff, abs(color - sampleColor));
        }
        float3 threshold = saturate((1.0f - abs(color - avg) / 0.039215f) * 3.0f)
                         * saturate((1.0f - maxDiff / 0.039215f) * 3.0f);
        color = lerp(color, avg, threshold);
    }
    return color;
}

float3 SSSFogScatter(float3 color, float2 uv, float rawDepth, float2 texel)
{
    if (rawDepth < 0.02f || rawDepth >= 0.99999f) return color;
    float3 p = GbufferGetPointRealUnjitter(uv, rawDepth);
    float y = mul(m_invV, float4(p, 1.0f)).y;
    float fog = saturate(length(p) * fog_params.w + fog_params.x);
    float density = 1.0f - smoothstep(-Fog_Height, Fog_Height, y);
    fog = saturate(fog * (1.0f + density * Fog_Density));
    [branch]
    if (fog < 0.105f) return color;
    float2 offset = texel * 3.5f;
    float3 blur = s_base0.SampleLevel(smp_rtlinear, saturate(uv + offset), 0).rgb;
    blur += s_base0.SampleLevel(smp_rtlinear, saturate(uv - offset), 0).rgb;
    offset.x = -offset.x;
    blur += s_base0.SampleLevel(smp_rtlinear, saturate(uv + offset), 0).rgb;
    blur += s_base0.SampleLevel(smp_rtlinear, saturate(uv - offset), 0).rgb;
    blur *= 0.25f;
    float delta = dot(blur, color);
    float scatter = smoothstep(0.1f, 1.0f - Fog_Scatter * 0.8f, fog * fog * delta * delta);
    return lerp(color, max(color, blur), scatter);
}
#endif
