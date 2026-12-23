#include "sss_options.hlsli"
#ifndef reflections_h_2134124_inc
#define reflections_h_2134124_inc

#define SKYBLED_FADE


float2 gbuf_unpack_uv(float3 position)
{
    float4 Point = mul(m_P, float4(position, 1.0f));
    Point.xy = Point.xy * float2(0.5f, -0.5f) * rcp(Point.w) + 0.5f;

    return saturate(Point.xy);
}

#define SSLR_STEPS 20
#define MAX_FIND_STEP 4

float BinaryRefinement(inout float3 EndProj, float3 Reflect)
{
    float HitDepth = 0.0f;

    [unroll]
    for(int i = 0; i < MAX_FIND_STEP; ++i)
    {
        HitDepth = s_env_dist.SampleLevel(smp_nofilter, EndProj.xyz, 0).x;
        HitDepth *= HitDepth;

        Reflect *= 0.5f;
        EndProj += dot(EndProj, EndProj) > HitDepth ? -Reflect : Reflect;
    }

    HitDepth = s_env_dist.SampleLevel(smp_nofilter, EndProj.xyz, 0).x;
    HitDepth *= HitDepth;

    return HitDepth;
}

float4 FastViewReflections(float3 Point, float3 Reflect)
{
    float RadiusS = fog_params.z * fog_params.z;
    float DistanceS = dot(Point, Point);

    if(DistanceS >= RadiusS)
    {
        return float4(Reflect, 0.0f);
    }

    float3 SamplePoint = Reflect;

    float Step = rcp(SSLR_STEPS + 1) * 0.02f;
    float L = 0.011f;

    Step *= fog_params.z - sqrt(DistanceS);

    bool Fade = false;

    float Delta = 0.0f;
    float OldDelta = 0.0f;
    float SampleHitPointLen = 0;

    float MaxLen = 0;

    [loop]
    for(uint i = 0; i < SSLR_STEPS; ++i)
    {
        float JStep = Step * lerp(0.8f, 1.2f, Hash(dot(sin(SamplePoint.xyz * timers.x), float3(12.989, 42.364, 78.233))));
        L += JStep;

        Step *= 1.342264f;

        SamplePoint.xyz = Point.xyz + Reflect * L;

        SampleHitPointLen = s_env_dist.SampleLevel(smp_nofilter, SamplePoint.xyz, 0).x;
        SampleHitPointLen *= SampleHitPointLen;

        MaxLen = max(MaxLen, SampleHitPointLen);
        Delta = dot(SamplePoint, SamplePoint) - SampleHitPointLen;

        if (Delta > 0 && OldDelta <= 0)
        {
            float3 JReflect = Reflect * JStep * 0.5f;
            SamplePoint.xyz -= JReflect;

            SampleHitPointLen = BinaryRefinement(SamplePoint.xyz, JReflect);
            MaxLen = max(MaxLen, SampleHitPointLen);

            Delta = dot(SamplePoint.xyz, SamplePoint.xyz) - SampleHitPointLen;
            Fade = abs(Delta) / max(dot(SamplePoint.xyz, SamplePoint.xyz), SampleHitPointLen) < 0.1f;

#ifdef VSLR_SLOW_BREAK
            if(Fade)
#endif
            break;
        }

        OldDelta = Delta;
    }

    SamplePoint = normalize(SamplePoint) * sqrt(SampleHitPointLen);
    MaxLen = Fade ? 1.0f : 1.0f - saturate(2.5f * sqrt(MaxLen) * fog_params.w + fog_params.x);

    return float4(SamplePoint, MaxLen);
}

float2 SSSProjectRay(float3 p, bool hud)
{
    float4 q = hud ? mul(m_P_hud, float4(p, 1.0f)) : mul(m_P, float4(p, 1.0f));
    return q.xy / max(q.w, 1e-5f) * float2(0.5f, -0.5f) + 0.5f;
}

bool SSSTraceDepth(float2 uv, bool hud, out float3 scene)
{
    float depth = s_position.SampleLevel(smp_nofilter, uv, 0).x;
    scene = GbufferGetPointRealUnjitter(uv, depth);
    return depth < 0.99999f && ((depth < 0.02f) == hud);
}

float SSSRayDepth(float startZ, float endZ, float t)
{
    return startZ * endZ / max(1e-5f, lerp(endZ, startZ, t));
}

float4 FastViewReflectionsSSR(float3 origin, float3 direction, bool hud)
{
    float4 miss = float4(origin.xy, max(origin.z, 0.01f), 0.0f);
    if (origin.z <= 0.01f) return miss;

    float reach = hud ? 1.0f : 150.0f;
    if (direction.z < -1e-5f)
        reach = min(reach, (origin.z - 0.01f) / -direction.z);
    float3 endPoint = origin + direction * reach;
    float2 startUV = SSSProjectRay(origin, hud);
    float2 delta = SSSProjectRay(endPoint, hud) - startUV;
    if (any(startUV < 0.0f) || any(startUV > 1.0f)) return miss;

    float2 edge = lerp(startUV, 1.0f - startUV, step(0.0f, delta));
    float2 limit = edge / max(abs(delta), 1e-6f);
    float stride = min(1.0f, min(limit.x, limit.y)) / float(SSS_SSR_STEPS);
    if (stride < 1e-7f) return miss;

    float tolerance = hud ? 0.04f : 1.25f;
    int candidates = 0;
    [loop]
    for (int i = 1; i <= SSS_SSR_STEPS; ++i)
    {
        float t = stride * i;
        float2 uv = startUV + delta * t;
        float3 hit;
        if (!SSSTraceDepth(uv, hud, hit)) continue;
        float diff = SSSRayDepth(origin.z, endPoint.z, t) - hit.z;
        if (diff <= 0.0f || (!hud && hit.z <= 1.3f)) continue;

        if (candidates >= 3)
        {
            if (diff < tolerance * 0.35f) return float4(hit, 1.0f);
            continue;
        }
        candidates += 1;
        float low = t - stride;
        float high = t;
        float best = diff;
        float3 pointVS = hit;
        [unroll]
        for (int k = 0; k < 3; ++k)
        {
            float mid = (low + high) * 0.5f;
            float3 refined;
            bool found = SSSTraceDepth(startUV + delta * mid, hud, refined);
            float error = SSSRayDepth(origin.z, endPoint.z, mid) - refined.z;
            if (found && (hud || refined.z > 1.3f) && abs(error) < best)
            {
                best = abs(error);
                pointVS = refined;
            }
            if (found && error > 0.0f) high = mid;
            else low = mid;
        }
        if (best < tolerance)
        {
            float confidence = 1.0f - smoothstep(0.35f * tolerance, tolerance, best);
            return float4(pointVS, confidence);
        }
    }
    return miss;
}

float4 ScreenSpaceLocalReflections(float3 Point, float3 Reflect)
{
    float4 HitPos = FastViewReflectionsSSR(Point, Reflect, false);
    if (HitPos.w <= 0.0f) return 0.0f;
    float2 ReflUV = gbuf_unpack_uv(HitPos.xyz);
    float Fade = HitPos.w;

    float Attention = GetBorderAtten(ReflUV, 0.125f);

    float4 PrevSpecularUV = mul(m_VP_old, float4(mul(m_invV, float4(HitPos.xyz, 1.0f)).xyz, 1.0f));
    if (PrevSpecularUV.w <= 1e-5f) return 0.0f;
    ReflUV.xy = PrevSpecularUV.xy / PrevSpecularUV.w * float2(0.5f, -0.5f) + 0.5f;

#ifndef USE_OFFSCREEN_REFLECTIONS
    Fade *= min(Attention, GetBorderAtten(ReflUV, 0.125f));
#else
    Fade *= min(Attention, GetBorderAtten(ReflUV, 0.025f));
#endif

#ifdef SKYBLED_FADE
    float Fog = saturate(length(HitPos.xyz) * fog_params.w + fog_params.x);
    Fade *= 1.f - Fog * Fog;
#endif

    float3 Color = s_image.SampleLevel(smp_rtlinear, ReflUV, 0).xyz;
    Color = clamp(Color, 0.0f, 20.0f);

    return float4(Color, Fade);
}
#endif
