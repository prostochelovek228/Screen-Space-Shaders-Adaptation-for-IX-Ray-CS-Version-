#include "sss_sampling.hlsli"

float3 SSSIndirectHash(float3 p)
{
    p = frac(p * float3(0.1031f, 0.1030f, 0.0973f));
    p += dot(p, p.yxz + 33.33f);
    return frac((p.xxy + p.yxx) * p.zyx);
}

float3 SSSApplyIndirect(IXRayGbuffer surface, float3 ambient, float2 pixel)
{
#if SSS_IL_SAMPLES > 0
    float3 p = surface.PointReal;
    if (surface.Depth <= 0.0f || surface.Depth >= 0.99999f || p.z <= 0.0f || p.z >= IL_Range || IL_Gain <= 0.0f)
        return ambient;
    bool hud = surface.Depth < 0.02f;
    bool flora = surface.MaterialID == FOLIAGE_ID;
    float3 n = flora ? mul((float3x3)m_V, float3(0.0f, 0.25f, 0.0f)) : surface.Normal;
    float3 unitN = n * rsqrt(max(dot(n, n), 1e-6f));
    float2 uv = pixel * pos_decompression_params2.zw;
    float2 rotation;
    sincos(dot(uv - 0.5f, float2(1.45f, -0.85f)), rotation.y, rotation.x);
    float3 jitter = SSSIndirectHash(float3(50.0f, 50.0f, 0.5f));
    float3 seed = float3(0.1031f, 0.4131f, 0.0973f);
    float3 gain = 1.0f;
    float3 il = 0.0f;
    [loop]
    for (int i = 0; i < SSS_IL_SAMPLES; ++i)
    {
        jitter = SSSIndirectHash(float3(0.5f + seed.x, jitter.x + seed.y, jitter.z + seed.z)) * 2.0f - 1.0f;
        seed += 0.1031f;
        float3 ray = SSSRay(reflect(ssfx_hemisphere[i], jitter * 1.5f), rotation) + n;
        uint2 q;
        if (!SSSProject(p + ray * 3.0f, hud, q)) continue;
        float z = s_position.Load(int3(q, 0)).x;
        if (z <= 0.0f || z >= 0.99999f || (!hud && z < 0.02f)) continue;
        float2 tc = (float2(q) + 0.5f) * pos_decompression_params2.zw;
        float3 hit = GbufferGetPointRealUnjitter(tc, z);
        float3 delta = hit - p;
        float distance2 = dot(delta, delta);
        if (distance2 < 0.000225f || distance2 >= 36.3f) continue;
        float4 sampleData = s_normal.Load(int3(q, 0));
        float3 hitN = NormalDecode(sampleData.xy * 2.0f - 1.0f);
        float intensity = 1.0f - saturate(sqrt(distance2) * 0.166f);
        intensity *= saturate(0.5f - 0.5f * dot(unitN, hitN));
        if (flora || uint(sampleData.w * MAX_ID) == FOLIAGE_ID) intensity *= saturate(IL_Grass);
        if (intensity <= 0.0001f) continue;
        if (!hud)
        {
            float3 middle = p + delta * 0.5f;
            uint2 midpoint;
            if (!SSSProject(middle, false, midpoint)) continue;
            float midZ = s_position.Load(int3(midpoint, 0)).x;
            if (midZ >= 0.02f && midZ < 0.99999f)
            {
                float2 midUV = (float2(midpoint) + 0.5f) * pos_decompression_params2.zw;
                float blocker = GbufferGetPointRealUnjitter(midUV, midZ).z;
                float bias = 0.035f + 0.004f * middle.z;
                intensity *= 1.0f - smoothstep(bias, bias * 3.0f, middle.z - blocker);
            }
        }
        float3 light = saturate(s_accumulator.Load(int3(q, 0)).rgb * 10.0f);
        il += light * gain * intensity * 300.0f;
        gain *= rcp(1.0f + il);
    }
    il *= (1.0f - smoothstep(IL_Range * 0.7f, IL_Range, p.z)) / float(SSS_IL_SAMPLES);
    il = saturate(il - 0.01f);
    il *= rcp(1.0f + il);
    float3 response = lerp(float3(1, 1, 1), il * (7.5f * IL_Gain), il);
#ifndef USE_LEGACY_LIGHT
    float3 diffuseShare = surface.Color / max(surface.Color + surface.Specular, 0.0001f);
    response = lerp(float3(1, 1, 1), response, saturate(diffuseShare));
#endif
    return ambient * response;
#else
    return ambient;
#endif
}

float3 SSSFog(IXRayGbuffer O, inout float fog)
{
    float3 tint = fog_color.xyz;
#if SSS_HEIGHT_FOG
    float height = mul(m_invV, float4(O.PointReal, 1.0f)).y;
    float density = 1.0f - smoothstep(-Fog_Height, Fog_Height, height);
    fog = saturate(fog + density * fog * Fog_Density);
    float sun = saturate(dot(-O.View.xyz, mul((float3x3)m_V, L_sun_dir_w.xyz)));
    tint = lerp(tint, L_sun_color.rgb, sun * density * Fog_Sun);
#endif
    return tint;
}
