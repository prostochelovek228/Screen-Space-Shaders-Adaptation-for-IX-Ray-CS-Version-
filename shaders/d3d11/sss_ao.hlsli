#include "sss_sampling.hlsli"

float SSSOcclusion(uint2 pixel, float rawDepth, float3 positionVS, float3 surfaceNormal, uint materialID)
{
    if (rawDepth >= 0.99999f || positionVS.z <= 0.0f || positionVS.z >= AO_Range) return 1.0f;
    bool hud = rawDepth < 0.02f;
    float2 uv = (float2(pixel) + 0.5f) * pos_decompression_params2.zw;
    float ign = frac(52.9829189f * frac(dot(float2(pixel) + 0.5f, float2(0.06711056f, 0.00583715f))));
    float3 seed = float3(0.1031f, 0.4131f, 0.0973f);
    float3 noise = 0.0f;
    float radius = max(AO_Radius, 0.01f);
    float invR2 = rcp(radius * radius);
    float scale = hud ? 0.01f : 0.075f;
    float occ = 0.0f;
    [unroll]
    for (int i = 0; i < SSS_AO_SAMPLES; ++i)
    {
        [unroll]
        for (int j = 1; j <= 2; ++j)
        {
            noise = frac(ign + float3(uv.x + seed.x + i, uv.y - seed.y + j, noise.z + seed.z + i + j));
            noise = noise * 2.0f - 1.0f;
            seed += 0.1031f;
            float3 ray = reflect(ssfx_hemisphere[i], noise * radius) + surfaceNormal;
            float3 target = positionVS + ray * (scale * j);
            uint2 q;
            if (!SSSProject(target, hud, q)) continue;
            float z = s_position.Load(int3(q, 0)).x;
            if (z <= 0.0f || z >= 0.99999f || (z < 0.02f) != hud) continue;
            float2 tc = (float2(q) + 0.5f) * pos_decompression_params2.zw;
            float3 v = GbufferGetPointRealUnjitter(tc, z) - positionVS;
            float vv = dot(v, v);
            float ao = saturate(dot(surfaceNormal, v) * rsqrt(vv + 0.0001f) - 0.1f);
            occ += ao * saturate(1.0f - vv * invR2);
        }
    }
    float gain = hud ? AO_Hud : (materialID == FOLIAGE_ID ? AO_Grass : 1.0f);
    occ = saturate(1.0f - occ * gain / (SSS_AO_SAMPLES * 2.0f));
    occ = pow(occ, max(AO_Gain * 1.6f, 0.01f));
    return saturate(occ + smoothstep(AO_Range * 0.7f, AO_Range, positionVS.z));
}
