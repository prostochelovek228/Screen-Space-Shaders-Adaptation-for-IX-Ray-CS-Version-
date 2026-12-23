#include "common.hlsli"

#ifdef USE_OFFSCREEN_REFLECTIONS
#define USE_VIEW_REFLECTIONS
#endif

#include "metalic_roughness_light.hlsli"
#include "metalic_roughness_ambient.hlsli"
#include "reflections.hlsli"

#include "sss_light.hlsli"
#include "sss_ao_filter.hlsli"
#if SSS_HUD_DROPS
uniform float4 rain_params;

float2 SSSDropShape(float2 coord, float time)
{
    float3 seed = frac(floor(coord).xyx * float3(0.1031f, 0.11369f, 0.13787f));
    seed += dot(seed, seed.yzx + 19.19f);
    seed = frac((seed.xxy + seed.yzz) * seed.zyx);
    float age = frac(time + seed.z);
    float life = smoothstep(0.0f, 0.12f, age) * (1.0f - smoothstep(0.54f, 1.0f, age));
    float2 q = frac(coord) - lerp(0.28f, 0.72f, seed.xy);
    q.y = (q.y + 0.06f * age * age) * 0.87f;
    q /= lerp(0.095f, 0.18f, seed.z);
    float d = dot(q, q);
    float body = (1.0f - smoothstep(0.58f, 1.0f, d)) * life;
    float2 glint = q - float2(-0.28f, 0.33f);
    float shine = saturate(1.0f - dot(glint, glint) * 3.4f);
    return float2(body, body * (shine * shine + 0.28f * saturate(-q.y)));
}
#endif

float4 main(PSInputFullscreen I) : SV_Target
{
    IXRayGbuffer O = (IXRayGbuffer)NULL;
    GbufferUnpack((uint2)I.hpos.xy, O);

    float3 Light = s_accumulator.Load(int3(I.hpos.xy, 0)).xyz;

#ifdef USE_R2_STATIC_SUN
#ifdef USE_LEGACY_LIGHT
        Light += O.Sun * DirectLightLegacy(Ldynamic_color, Ldynamic_dir, O.Normal, O.View.xyz, O.Color, O.Material, O.Gloss);
#else
        Light += O.Sun * DirectLight(Ldynamic_color, Ldynamic_dir, O.Normal, O.View.xyz, O.Color, O.Specular, O.Roughness);
#endif
#endif

    float Occ = SSSFilterAO(int2(I.hpos.xy), O.Depth, O.PointReal.z);

    if (O.MaterialID == FOLIAGE_ID)
    {
        float WorldNormalY = mul((float3x3)m_invV, O.Normal.xyz).y;
        O.Hemi = min(O.Hemi, WorldNormalY * 0.25f + 0.5f);
    }

#ifndef USE_LEGACY_LIGHT
    Occ *= O.AO;
#endif

#ifndef USE_LEGACY_LIGHT
#ifdef USE_SSLR_REFLECTIONS
        float3 SpecularIrradance = saturate(s_refl.Load(int3(I.hpos.xy, 0)).xyz);
        SpecularIrradance *= SpecularIrradance < 1.0f ? rcp(1.0f - SpecularIrradance) : 1.0f;
#else
        float3 SpecularIrradance = CompureSpecularIrradance
        (
            reflect(O.View, O.Normal),
#ifdef USE_VIEW_REFLECTIONS
            O.Depth > 0.02 ? O.Hemi : 1.0f,
#else
            O.Hemi,
#endif
            O.Roughness
        );
#endif

    float3 DiffuseIrradance = CompureDiffuseIrradance(O.Normal, O.Hemi) + L_ambient.xyz;
    float3 Ambient = AmbientLightingImpl(DiffuseIrradance, SpecularIrradance, max(0.0, dot(O.Normal, -O.View.xyz)), O.Color, O.Specular, O.Roughness);
#else
    float3 Ambient = AmbientLightingLegcay(O.View, O.Normal, O.Color, O.Material, O.Gloss, O.Hemi);
#endif

    float3 Color = Occ * SSSApplyIndirect(O, Ambient, I.hpos.xy) + Light;
#if SSS_HUD_DROPS
    [branch]
    if (O.Depth > 0.0f && O.Depth < 0.02f && rain_params.x > 0.0f)
    {
        float2 tc = O.PointReal.xy / max(abs(O.PointReal.z), 0.05f);
        float2 beads = SSSDropShape(tc * 46.0f, timers.x * 0.32f);
        beads += SSSDropShape(tc * 81.0f + 7.31f, timers.x * 0.49f) * 0.62f;
        float amount = saturate(rain_params.x * 2.0f) * SSS_DROP_STRENGTH;
        float lighting = dot(max(Color, 0.0f), float3(0.213f, 0.715f, 0.072f));
        Color *= 1.0f - 0.32f * saturate(beads.x * amount);
        Color += beads.y * amount * (1.8f * min(lighting, 0.65f) + 0.13f * sqrt(saturate(lighting)));
    }
#endif

    float Fog = saturate(O.ViewDist * fog_params.w + fog_params.x);
    float3 fogTint = SSSFog(O, Fog);
    Fog = GammaToLinear(Fog);

    Color = lerp(Color, GammaToLinear(fogTint), Fog);

    return float4(Color, Fog * Fog);
}
