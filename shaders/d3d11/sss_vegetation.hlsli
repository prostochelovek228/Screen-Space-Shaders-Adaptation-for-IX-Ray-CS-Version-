#ifndef SSS_VEGETATION
#define SSS_VEGETATION

#if SSS_GRASS
float3 FoliageBend(float3 pos, float3 viewer, float weight, float2 strength)
{
    float3 delta = pos - viewer;
    float d2 = dot(delta.xz, delta.xz);
    float heightLimit = saturate(1.0f - abs(delta.y) * 0.5f) * weight;
    float bend = saturate(1.0f - sqrt(d2) / 1.001f);
    float2 dir = delta.xz * rsqrt(max(dot(delta, delta), 1e-5f));
    return float3(dir.x * strength.x, -strength.y, dir.y * strength.x) * (bend * heightLimit);
}

#ifndef DISABLE_MOTION_VECTORS
float3 PreviousFoliageEye()
{
    float4 clipPos = mul(m_VP_old, float4(eye_position, 1.0f));
    float3 right = m_VP_old[0].xyz;
    float3 up = m_VP_old[1].xyz;
    float3 eye = eye_position - m_VP_old[3].xyz * clipPos.w;
    eye -= right * (clipPos.x / max(dot(right, right), 1e-6f));
    eye -= up * (clipPos.y / max(dot(up, up), 1e-6f));
    return eye;
}
#endif
#endif

#ifdef USE_TREEWAVE
#if SSS_GRASS || SSS_TREE_WIND
#include "sss_wind_wave.hlsli"

uniform float4 env_wind;

struct FoliageWind
{
    float2 direction;
    float speed;
};

FoliageWind FoliageWeather()
{
    FoliageWind w;
    float mag = dot(env_wind.xz, env_wind.xz);
    w.direction = mag > 1e-6f ? env_wind.xz * rsqrt(max(mag, 1e-6f)) : float2(0.8f, 0.6f);
    w.speed = clamp(env_wind.w, 0.1f, 1.0f);
    return w;
}

float2 WindTravel(float t)
{
    return float2(-0.8f, -0.6f) * (t * 0.32f);
}
#endif

#if SSS_GRASS
float3 GrassWind(float3 pos, float height, float t)
{
    FoliageWind w = FoliageWeather();
    float limit = saturate(height * height - 0.01f) * saturate(1.0f - height * 0.1f);
    float3 flow = WindSample((pos.xz + WindTravel(t) * 9.5f) * 0.018f);
    float2 motion = (flow.xy * 2.0f - 1.0f) * Grass_Turbulence;
    motion += flow.z * w.direction * Grass_Push;
    return float3(motion.x, flow.z * Grass_Wave, motion.y) * (w.speed * limit);
}
#endif

#if SSS_TREE_WIND
float3 TreeWind(float3 pos, float baseY, float flexibility, float t)
{
    FoliageWind w = FoliageWeather();
    float h = max(0.0f, pos.y - baseY);
    float phase = baseY + t * Tree_Trunk;
    float sway = (cos(phase) * sin(phase * 5.0f) + 0.5f) * Tree_Bend;
    float speed = saturate(sqrt(w.speed * 1.66f) * 1.5f);
    float2 bend = w.direction * (speed * speed * 0.006f * saturate(1.0f - h * 0.005f) * h * h * sway);
    float3 motion = float3(bend.x, 0.0f, bend.y);
    [branch]
    if (flexibility > 0.0f)
    {
        float2 offset = WindTravel(t) * 11.0f;
        float3 flow = WindSample((pos.xz + offset) * 0.02f);
        float3 detail = WindSample((pos.xz + offset * 0.2f) * 0.1f);
        float3 twig = float3(flow.x, detail.y, flow.y) * 2.0f - 1.0f;
        twig.xz *= saturate((sway + 1.0f) * 0.5f) * clamp(h * 0.1f, 1.0f, 2.5f);
        twig.xz += detail.z * w.direction;
        twig.y *= saturate(h * 0.1f);
        motion += twig * (flexibility * w.speed);
    }
    return motion;
}
#endif

float BranchWeight(float3 pos, float baseY, float2 texAndFlex)
{
    return saturate(pos.y - baseY) * saturate(abs(texAndFlex.y)) * saturate(1.0f - texAndFlex.x);
}

float3 MoveTree(float3 pos, float baseY, float2 texAndFlex, float4 gust, float2 windDir, float t, float3 viewer)
{
    float weight = BranchWeight(pos, baseY, texAndFlex);
#if SSS_TREE_WIND
    pos += TreeWind(pos, baseY, weight, t);
#else
    float dp = calc_cyclic(gust.w + dot(pos, gust.xyz));
    pos.xz += calc_xz_wave(windDir * ((pos.y - baseY) * dp), texAndFlex.y);
#endif
#if SSS_GRASS
    pos += FoliageBend(pos, viewer, weight, float2(2.25f, 0.67f));
#endif
    return pos;
}
#endif
#endif
