#include "common.hlsli"
#include "shadow.hlsli"
#include "sss_options.hlsli"
#include "sss_puddle_settings.hlsli"

Texture3D s_water;
Texture2D s_waterFall;

float4 RainDensity;
float4 RainFallof;
float4 WorldX;
float4 WorldZ;
float4 m_level_scale;

float3 GetNVNMap(Texture3D s_texture, float2 tc, float time)
{
    float4 water = s_texture.SampleLevel(smp_linear, float3(tc, time), 0) - 0.5;
    water.xyz = water.wyz;

    water.xyz *= 6;
    water.y = 0;

    return water.xyz;
}

float3 GetWaterNMap(Texture2D s_texture, float2 tc)
{
    float4 water = s_texture.SampleLevel(smp_linear, tc, 0);
    water.xyz = (water.xzy - 0.5) * 2;

    water.xyz *= 0.3;
    water.y = 0;

    return water.xyz;
}

RWTexture2D<unorm float4> u_color : register(u0);
RWTexture2D<unorm float4> u_normal : register(u1);
RWTexture2D<unorm float4> u_surface : register(u2);

#define mirror(x) saturate(1.0 - abs(abs(x) - 1.0))

float3 GbufferGetPointReal(float2 TexCoord)
{
    float Depth = s_position.SampleLevel(smp_rtlinear, TexCoord, 0).x;
    return GbufferGetPointRealJitter(TexCoord, Depth);
}

float3 GetFlatNormal(float2 tc)
{
    float3 center_point = GbufferGetPointReal(tc);

    float3 crosspoint0 = GbufferGetPointReal(tc + float2(pos_decompression_params2.z, 0.0f));
    float3 crosspoint1 = GbufferGetPointReal(tc + float2(0.0f, pos_decompression_params2.w));

    float3 crosspoint2 = GbufferGetPointReal(tc - float2(pos_decompression_params2.z, 0.0f));
    float3 crosspoint3 = GbufferGetPointReal(tc - float2(0.0f, pos_decompression_params2.w));

    float3 ddx_1 = crosspoint0 - center_point;
    float3 ddy_1 = crosspoint1 - center_point;

    float3 ddx_2 = center_point - crosspoint2;
    float3 ddy_2 = center_point - crosspoint3;

    if
    (
        tc.x <= pos_decompression_params2.z ||
        tc.x >= (1.0 - pos_decompression_params2.z) ||
        tc.y <= pos_decompression_params2.w ||
        tc.y >= (1.0 - pos_decompression_params2.w)
    )
    {
        ddx_2 = ddx_1 = tc.x > 0.5 ? ddx_2 : ddx_1;
        ddy_2 = ddy_1 = tc.y > 0.5 ? ddy_2 : ddy_1;
    }
    else
    {
        ddx_1 = abs(ddx_1.z) > abs(ddx_2.z) ? ddx_2 : ddx_1;
        ddy_1 = abs(ddy_1.z) > abs(ddy_2.z) ? ddy_2 : ddy_1;
    }

    float3 flatNormal = cross(ddx_1, ddy_1);
    return flatNormal * rsqrt(max(dot(flatNormal, flatNormal), 1e-20f));
}

float ValueNoise(float2 P)
{
    float2 Cell = floor(P);
    float2 F = frac(P);
    F = F * F * (3.0f - 2.0f * F);
    return lerp(lerp(Hash(Cell), Hash(Cell + float2(1.0f, 0.0f)), F.x), lerp(Hash(Cell + float2(0.0f, 1.0f)), Hash(Cell + 1.0f), F.x), F.y);
}

float RainExposure(float3 Coord, float3 WorldNormal, float Rotation)
{
    const float Radius = 2.0f;
    const int Taps = 16;
    float2 UvX = mul(m_shadow, float4(WorldX.xyz, 0.0f)).xy * Radius;
    float2 UvZ = mul(m_shadow, float4(WorldZ.xyz, 0.0f)).xy * Radius;
    float DepthUp = mul(m_shadow, float4(-Ldynamic_dir.xyz, 0.0f)).z * Radius;

    float2 Slope = WorldNormal.xz / max(WorldNormal.y, 0.5f);

    float2 turn;
    sincos(Rotation, turn.y, turn.x);
    float Sum = 0.0f;
    [unroll]
    for (int Tap = 0; Tap < Taps; ++Tap)
    {
        float2 Offset;

        sincos(Tap * 2.39996f, Offset.y, Offset.x);
        Offset = Offset.x * turn + Offset.y * float2(-turn.y, turn.x);
        Offset *= sqrt((Tap + 0.5f) / Taps);
        Sum += s_smap.SampleCmpLevelZero(smp_smap, Coord.xy + UvX * Offset.x + UvZ * Offset.y, Coord.z - DepthUp * dot(Slope, Offset) - 1e-5f);
    }
    return Sum / Taps;
}

[numthreads(8, 8, 1)]
void main(uint2 DTid : SV_DispatchThreadID, uint2 Gid : SV_GroupID, uint GI : SV_GroupIndex)
{
    IXRayMaterial M = (IXRayMaterial)NULL;

    if (any(DTid >= uint2(pos_decompression_params2.xy))) return;
    float r = saturate(RainDensity.x);
    float retained = saturate(RainDensity.z);
    float wet = lerp(retained, 1.0f, 0.42f * r);
    if (wet <= 0.0f) return;
    M.Depth = s_position[DTid].x;

    if (M.Depth < 0.02f || M.Depth > 0.9999f)
    {
        return;
    }

    float2 TexCoord = (DTid.xy + 0.5f) * pos_decompression_params2.zw;
    M.Point = GbufferGetPointRealJitter(TexCoord, M.Depth);

    float fadeStart = min(RainFallof.y - 15.0f, RainFallof.x);
    float fAtten = 1.0f - smoothstep(fadeStart, RainFallof.y, M.Point.z);
    if (fAtten <= 0.0f) return;

    IXRayGbufferPack O = (IXRayGbufferPack)NULL;

    O.Color = u_color[DTid];
    O.Normal = u_normal[DTid];
    O.Material = u_surface[DTid];

    GbufferUnpackMaterial(O, M);
    float3 upVS = mul((float3x3)m_V, float3(0.0f, 1.0f, 0.0f));
    float up = dot(M.Normal, upVS);
    bool canPool = (M.MaterialID == BASE_ID || M.MaterialID == TERRAIN_ID) && up > 0.45f && wet > 0.01f;
    if (!canPool && r <= 0.0f) return;

    float4 P = float4(M.Point * 0.996f + M.Normal * 0.2f, 1.0f);
    float3 N = M.Normal;

    float4 PS = mul(m_shadow, P);
    if (abs(PS.w) < 1e-6f) return;
    PS.xyz /= PS.w;

    P.xyz = M.Point;

    float3 WorldP = mul(m_sunmask, P).xyz;
    float3 WorldN = mul((float3x3)m_sunmask, N.xyz);

    float3 WorldPoint = mul(m_invV, P).xyz;
    float2 anchor = WorldPoint.xz + WorldPoint.y * float2(0.73f, 0.37f);
    float edgeNoise = ValueNoise(anchor * 1.7f);
    float rotation = edgeNoise * 6.2831853f;
    float s = RainExposure(PS.xyz, mul((float3x3)m_invV, N), rotation);

#ifndef USE_LEGACY_LIGHT
    s *= smoothstep(0.0f, 0.5f, M.Hemi);
#else
    s *= smoothstep(0.0f, 0.05f, M.Hemi);
#endif

    s = lerp(smoothstep(0.1f, 0.6f, M.Hemi), s, GetBorderAtten(PS.xy));

    float2 EdgeCoord = WorldPoint.xz + WorldPoint.y * 0.7f;
    float Edge = (ValueNoise(EdgeCoord * 0.9f) * 0.75f + edgeNoise * 0.25f) * 0.2f;
    s = smoothstep(Edge, Edge + 0.8f, s);


    s *= fAtten * fAtten;

    float fIsUp = -dot(Ldynamic_dir.xyz, N.xyz);
    s *= saturate(fIsUp * 10.0f + 5.5);

    if (s < EPS)
    {
        return;
    }

    float coverage = s;
    s *= r;
    float gloss = 0.0f;
#if SSS_WET_GLOSS
    if (M.MaterialID != FOLIAGE_ID)
    {
        float strength = r > 0.0f ? saturate(max(0.7f, 1.25f * r)) : 0.0f;
        gloss = (0.15f + strength * 0.05f) * saturate(retained * 2.0f);
        gloss *= coverage * saturate(up * 1.5f);
        gloss *= 1.0f - smoothstep(200.0f, 250.0f, length(P.xyz));
    }
#endif

    float3 waterSplash = 0.0f;
    [branch]
    if (r > 0.0f && M.MaterialID != FOLIAGE_ID)
    {
        float detailFade = 1.0f - smoothstep(7.0f, 26.0f, P.z);
        float2 flow = abs(WorldN.xz);
        float3 water = 0.0f;
        [branch]
        if (detailFade > 0.0f)
        {
            waterSplash = GetNVNMap(s_water, WorldP.xz * 0.75f, timers.x * lerp(0.7f, 1.4f, r)) * detailFade;
            water = waterSplash * smoothstep(0.75f, 0.8f, up);
            float3 tc1 = WorldP * 0.5f;
            float scroll = tc1.y + RainDensity.y;
            float2 strength = saturate(flow - 0.15f) * (0.35f * detailFade);
            float dominant = smoothstep(-0.07f, 0.07f, flow.x - flow.y);
            strength *= float2(dominant, 1.0f - dominant);
            [branch]
            if (strength.x > 0.0f)
                water += GetWaterNMap(s_waterFall, float2(tc1.z, scroll)).yxz * strength.x;
            [branch]
            if (strength.y > 0.0f)
                water += GetWaterNMap(s_waterFall, float2(tc1.x, scroll)).zxy * strength.y;
        }
        N += mul((float3x3)m_V, water) * s;
    }

    float puddle = 0.0f;
    [branch]
    if (canPool)
    {
#if SSS_GROUND_PUDDLES
        float basin = ValueNoise(WorldPoint.xz * 0.48f) * 0.58f
                    + ValueNoise(WorldPoint.xz * 1.34f + 4.7f) * 0.29f
                    + edgeNoise * 0.13f;
        float fill = smoothstep(0.025f, 0.96f, wet);
        float level = lerp(0.22f, SSS_PUDDLE_LEVEL * PuddleSize / 0.8f, sqrt(fill));
        float width = max(0.01f, 0.15f * (1.0f - PuddleHardness)) + 0.04f * smoothstep(6.0f, 24.0f, P.z);
        puddle = 1.0f - smoothstep(level - width, level + width, basin);
#endif
#ifdef USE_RAIN_MASK
        float2 tc = WorldPoint.xz * m_level_scale.zw - m_level_scale.xy;
        float mask = s_mask.SampleLevel(smp_linear, tc, 0).x;
        float mapped = 1.0f - smoothstep(max(wet - 0.1f, 0.0f), wet, mask);
        float valid = all(tc >= 0.0f) && all(tc <= 1.0f) ? 1.0f : 0.0f;
        puddle = lerp(puddle, max(mapped, puddle * 0.35f), valid);
#endif
        [branch]
        if (puddle > 0.0f)
        {
            float slope = abs(dot(GetFlatNormal(TexCoord), upVS));
            puddle *= smoothstep(0.89f, 0.985f, slope) * smoothstep(0.45f, 0.8f, up);
            puddle *= smoothstep(0.01f, 0.32f, wet) * smoothstep(0.02f, 0.7f, coverage);
            float3 ripple = mul((float3x3)m_V, waterSplash) * (0.075f * r);
            N = lerp(N, upVS + ripple, puddle * (2.0f - puddle));
            float film = saturate(wet * 2.0f) * smoothstep(0.0f, 0.22f, puddle);
            s = max(s, film * PuddleWetness) * (1.0f - puddle);
        }
    }

#ifdef USE_LEGACY_LIGHT
    s *= saturate(dot(M.Color.xyz, float3(0.33f, 0.33f, 0.33f)));
    M.Color.xyz *= max(1.0f - sqrt(s), 0.5f) * lerp(float3(1,1,1), PuddleTint, puddle);
    M.Gloss = lerp(saturate(0.8f * s + M.Gloss + gloss), saturate(0.56f + PuddleReflectivity), puddle);
#else
    float F90 = saturate(dot(M.Color.xyz, float3(0.333f, 0.333f, 0.333f)));
    M.Roughness = lerp(max(0.055f, M.Roughness - gloss), 0.055f, puddle);
    M.Specular = lerp(saturate(M.Specular + gloss * 0.35f), 0.5f, puddle);
    M.Color.xyz *= lerp(float3(1,1,1), GammaToLinear(PuddleTint) * M.AO, puddle);
    M.AO = lerp(M.AO, 1.0f, puddle);

    M.Color *= lerp(1.0f, lerp(0.66f, 1.0f, M.Metalness), s);

    M.Roughness = lerp(M.Roughness, min(0.2f, M.Roughness), s);
    M.Specular = lerp(M.Specular, 0.5f * max(0.5f * F90, M.Specular), s);
#endif

    M.Normal = dot(N, N) > 1e-8f ? normalize(N) : M.Normal;

    GbufferPack(O, M);

    u_color[DTid] = O.Color;
    u_normal[DTid] = O.Normal;
    u_surface[DTid] = O.Material;
}
