#ifndef SSS_CONTACT_INCLUDED
#define SSS_CONTACT_INCLUDED
#include "sss_options.hlsli"

static const int SSFX_DIRECT_MODE = 0;
static const int SSFX_OMNI_MODE = 4;
static const float4 SSS_SETUP_GET[8] =
{
    float4(0.05f, 0.10f, 0.50f, 20.0f),
    float4(0.20f, 1.00f, 0.10f, 20.0f),
    float4(0.20f, 1.00f, 0.50f, 20.0f),
    float4(1.00f, 0.10f, 0.00f,  1.0f),
    float4(0.05f, 0.10f, 0.50f, 1.0f),
    float4(1.00f, 0.75f, 0.10f, 1.0f),
    float4(0.20f, 0.75f, 0.50f, 1.0f),
    float4(1.00f, 0.09f, 0.00f, 1.0f),
};

float SSSContact(float3 p, float2 uv, float3 toLight, float limit, int setup, int steps, float dz)
{
    if (steps <= 0 || p.z <= 0.0f || limit <= 0.0f) return 1.0f;
    bool hud = (setup & 3) == 3;
    float4 profile = SSS_SETUP_GET[setup];
    float farFactor = saturate((length(p) - 80.0f) * 0.01f);
    float detail = 0.003f + dz * profile.z;
    float thickness = lerp(profile.x, profile.w * 0.5f, farFactor);
    float reach = min(limit, lerp(profile.y, profile.w, farFactor));
    if (toLight.z < 0.0f)
        reach = min(reach, max(p.z - 0.05f, 0.0f) / -toLight.z);
    float3 endVS = p + toLight * reach;
    float4 startClip = hud ? mul(m_P_hud, float4(p, 1.0f)) : mul(m_P, float4(p, 1.0f));
    float4 endClip = hud ? mul(m_P_hud, float4(endVS, 1.0f)) : mul(m_P, float4(endVS, 1.0f));
    if (min(startClip.w, endClip.w) <= 1e-5f) return 1.0f;
    float2 span = (endClip.xy / endClip.w - startClip.xy / startClip.w) * float2(0.5f, -0.5f);
    float pixels = length(span * pos_decompression_params2.xy);
    if (pixels <= 0.5f) return 1.0f;
    int count = min(steps, max(2, int(ceil(pixels))));
    float invCount = rcp(float(count));
    float phase = frac(52.9829189f * frac(dot(uv * pos_decompression_params2.xy, float2(0.06711056f, 0.00583715f))));
    [loop]
    for (int i = 0; i < count; ++i)
    {
        float t = (i + phase) * invCount;
        float2 tc = uv + span * t;
        if (any(tc < 0.0f) || any(tc >= 1.0f)) break;
        int2 q = int2(tc * pos_decompression_params2.xy);
        float raw = s_position.Load(int3(q, 0)).x;
        if (raw <= 0.0f || raw >= 0.99999f) break;
        if (hud && raw >= 0.02f) break;
        if (!hud && raw < 0.02f) continue;
        float rayDepth = (p.z * endVS.z) / max(lerp(endVS.z, p.z, t), 1e-5f);
        float sceneDepth = GbufferGetPointRealUnjitter(tc, raw).z;
        float diff = rayDepth - sceneDepth;
        if (diff > detail && diff < thickness)
        {
            float strength = (1.0f - smoothstep(0.5f, 1.0f, t)) * smoothstep(0.5f, 2.0f, pixels);
            return 1.0f - strength;
        }
    }
    return 1.0f;
}
#endif
