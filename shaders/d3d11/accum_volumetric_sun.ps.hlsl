#include "sss_options.hlsli"
#include "common.hlsli"

struct PSInput
{
    float4 hpos : SV_POSITION;
    float2 texcoord : TEXCOORD0;
};

#undef USE_ULTRA_SHADOWS

#define RAY_PATH 2.0h
#define JITTER_TEXTURE_SIZE 64.0f

#ifdef SUN_SHAFTS_QUALITY
#if SUN_SHAFTS_QUALITY == 1

#define RAY_SAMPLES 20
#elif SUN_SHAFTS_QUALITY == 2

#define RAY_SAMPLES 20
#elif SUN_SHAFTS_QUALITY == 3

#define RAY_SAMPLES 40
#endif
#endif

#include "shadow.hlsli"

float4 sun_shafts_intensity;

float4 main(PSInput I) : SV_Target
{
#ifndef SUN_SHAFTS_QUALITY
    return float4(0, 0, 0, 0);
#else
    IXRayGbuffer O = (IXRayGbuffer)NULL;
    GbufferUnpack((uint2)I.hpos.xy, O);

    float3 P = O.Point;

    float4 J0 = s_blue_noise[uint3(uint2(I.hpos.xy) % 128, uint(m_taa_jitter.w) % 32)];
    float coeff = (RAY_SAMPLES - J0.x) / (RAY_SAMPLES * RAY_SAMPLES);
    float3 direction = P * coeff;

    float depth = P.z;
    float deltaDepth = direction.z;

    P = mul(m_invV, float4(P, 1.0f)).xyz;
    direction = mul((float3x3)m_invV, direction);

    float4 current = mul(m_shadow_sun[2], float4(P, 1.0f));
    float4 delta = mul(m_shadow_sun[2], float4(direction, 0.0f));

    float res = 0.0f;
    float max_density = sun_shafts_intensity.x;
    float density = max_density / RAY_SAMPLES;

    if(O.Depth > 0.9999f)
    {
        depth = 0.0f;
        res = max_density;
    }

    [loop]
    for(int i = 0; i < RAY_SAMPLES; ++i)
    {
        if (depth > 0.3)
        {
            res += density * SampleSunShaft(current.xyz);
        }

        depth -= deltaDepth;
        current -= delta;
    }

    float fSturation = dot(O.View, -Ldynamic_dir.xyz);

    fSturation = 0.4f * fSturation + 0.6f;

    float fog = saturate(O.ViewDist * fog_params.w + fog_params.x);
#if SSS_HEIGHT_FOG
    float altitude = mul(m_invV, float4(O.PointReal, 1.0f)).y;
    float lowFog = 1.0f - smoothstep(-Fog_Height, Fog_Height, altitude);
    fog = saturate(fog * (1.0f + lowFog * Fog_Density));
    float scatter = smoothstep(0.1f, 1.0f - Fog_Scatter * 0.8f, fog * fog);
    res += max(0.0f, max_density - res) * scatter * Fog_Scatter * 0.25f;
#endif
    res = lerp(res, max_density, fog);
    res *= fSturation;

    return GammaToLinear(res * Ldynamic_color);
#endif
}
