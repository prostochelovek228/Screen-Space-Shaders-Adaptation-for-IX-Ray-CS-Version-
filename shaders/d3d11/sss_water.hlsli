#ifndef SSS_CS_WATER
#define SSS_CS_WATER

Texture2D s_sss_perlin;
Texture2D s_rainsplash;
#include "sss_ripples.hlsli"
Texture2D s_sss_wind;
Texture2D s_wave_height;
uniform float4 env_wind;
uniform float4 rain_params;

static const float WaterFlowSpeed = 1.0f;
static const float WaterDistortion = 0.6f;
static const float WaterReflection = 0.8f;
static const float WaterCaustics = 0.3f;
static const float WaterRipples = 0.5f;
static const float ShoreFoam = 0.52f;

float SSFX_calc_fresnel(float3 V, float3 N, float ior)
{
    float cosi = clamp(dot(V, N), -1.0f, 1.0f);
    float etai = 1, etat = ior;
    if (cosi > 0)
    {
        etai = ior;
        etat = 1;
    }

    float sint = etai / etat * sqrt(max(0.f, 1 - cosi * cosi));

    if (sint >= 1)
        return 1.0f;

    float cost = sqrt(max(0.f, 1 - sint * sint));
    cosi = abs(cosi);
    float Rs = ((etat * cosi) - (etai * cost)) / ((etat * cosi) + (etai * cost));
    float Rp = ((etai * cosi) - (etat * cost)) / ((etai * cosi) + (etat * cost));

    return (Rs * Rs + Rp * Rp) / 2;
}

float3 WaterCycle()
{
    float phase = timers.x * 0.16f * WaterFlowSpeed;
    float2 cycle = frac(float2(phase, phase + 0.5f)) * 2.0f - 1.0f;
    return float3(cycle, abs(cycle.x));
}

float2 SurfaceSlope(float2 world, float2 uv0, float2 uv1, float3 cycle,
                    float distanceToEye, float exposure, out float variation)
{
    float fade = 1.0f - smoothstep(12.0f, 60.0f, distanceToEye);
    float2 direction = env_wind.xz;
    float force = saturate(env_wind.w);
    float len2 = dot(direction, direction);
    direction = len2 > 1e-6f ? direction * rsqrt(len2) : float2(0.859f, -0.512f);
    float2 windTC = mul(world, float2x2(direction.x, direction.y, -direction.y, direction.x));
    float2 column = windTC * float2(0.03f, 0.06f);
    float row = floor(column.y * 15.0f);
    float f = frac(column.y * 15.0f);
    float randRow = frac(sin(row * 127.1f) * 43758.5453f);
    float speed = (0.65f + 0.7f * randRow) * (0.2f + force) * 0.06f;
    float2 windUV = column + float2(randRow + timers.x * speed, 0.0f);
    float2 wind = s_sss_wind.SampleGrad(smp_base, windUV, ddx(column), ddy(column)).rg * 2.0f - 1.0f;
    wind *= saturate(f * 5.0f) * saturate((1.0f - f) * 5.0f) * (0.2f + force);
    float2 flow = direction * (0.045f + 0.045f * force);
    float2 tc = world * 0.15f + flow * timers.x * 0.07f;
    float2 gx = ddx(tc);
    float2 gy = ddy(tc);
    float2 gradient = 0.0f;
    float footprint = 1024.0f * max(length(gx), length(gy));
    [branch]
    if (fade > 0.01f && footprint < 3.0f)
    {
        float4 s1 = s_wave_height.GatherRed(smp_base, tc, int2(-1,-1));
        float4 s2 = s_wave_height.GatherRed(smp_base, tc);
        gradient = float2(s1.x - s2.z, s2.x - s1.z);
        gradient *= fade * (1.0f - smoothstep(1.0f, 3.0f, footprint));
    }
    float2 shift = gradient * 0.25f;
    float2 n0 = s_nmap.Sample(smp_base, uv0 + shift + flow * cycle.x).xy;
    float2 n1 = s_nmap.Sample(smp_base, uv0 + shift + flow * cycle.y).xy;
    float2 slope = lerp(n0, n1, cycle.z) * 2.0f - 1.0f;
    float anim = timers.x * clamp(force * 0.2f, 0.07f, 0.2f);
    float2 detail = s_nmap.Sample(smp_base, uv1 + shift + float2(anim, 0.0f)).xy;
    detail += s_nmap.Sample(smp_base, uv1 + shift - float2(anim, 0.33f)).xy;
    detail -= 1.0f;
    variation = s_sss_perlin.Sample(smp_base, world * 0.03f + slope * 0.15f).r;
    float rain = saturate(rain_params.x) * smoothstep(0.1f, 0.3f, exposure);
    slope = (slope * 0.75f + detail * (0.5f * fade)) * WaterDistortion;
    float2 phase = float2(dot(world, float2(1.12f, 0.62f)), dot(world, float2(-0.87f, 1.83f)));
    phase += timers.x * WaterFlowSpeed * float2(1.52f, -2.04f);
    float2 waves = cos(phase);
    slope += (waves.x * float2(0.041f, 0.023f) + waves.y * float2(-0.014f, 0.030f))
           * (WaterDistortion * fade * (0.5f + variation));
    slope += wind * (0.125f * saturate(0.25f + variation));
    float2 rings = SSSRainRings(world * 1.8f, distanceToEye, rain);
    slope += rings * WaterRipples;
    return slope * saturate(0.3f + variation) * lerp(0.35f, 1.0f, fade);
}
#endif
