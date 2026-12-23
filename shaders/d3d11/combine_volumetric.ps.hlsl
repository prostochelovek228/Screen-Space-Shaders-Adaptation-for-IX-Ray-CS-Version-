#include "common.hlsli"

Texture2D s_vollight;

float4 main(PSInputFullscreen I) : SV_Target
{
    uint w, h;
    s_vollight.GetDimensions(w, h);
    float2 texel = 1.0f / max(float2(w,h), 1.0f);
    float2 uv = I.texcoord.xy;
    float rawDepth = s_position.SampleLevel(smp_nofilter, uv, 0).x;
    float4 center = s_vollight.SampleLevel(smp_rtlinear, uv, 0);
    float4 blur = 0.0f;
    static const float2 offsets[4] = {
        float2(1,1), float2(-1,-1), float2(-1,1), float2(1,-1)
    };
    float scale = rcp(0.05f * (1.0f - rawDepth) + 1e-6f);
    [unroll]
    for (int i = 0; i < 4; ++i)
    {
        float2 tap = clamp(uv + offsets[i] * texel, texel * 0.5f, 1.0f - texel * 0.5f);
        float z = s_position.SampleLevel(smp_nofilter, tap, 0).x;
        float reject = saturate(abs(z - rawDepth) * scale);
        float4 light = s_vollight.SampleLevel(smp_rtlinear, tap, 0);
        blur += lerp(light, center, reject);
    }
    float fade = 1.0f;
    if (rawDepth < 0.99999f)
        fade = saturate(GbufferGetPointRealUnjitter(uv, rawDepth).z * 1.5f);
    return lerp(center, blur * 0.25f, 0.8f) * fade;
}
