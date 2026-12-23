#ifndef SSS_RIPPLES_INCLUDED
#define SSS_RIPPLES_INCLUDED

static const float3 SSFX_ripples_speed = float3( 1.05f, 1.31f, 1.58f ); 
static const float4 SSFX_ripples_offset = float4( 0.5f, 0.25f, 0.31f, 0.5f );
static const float SSFX_ripples_PI = 3.141592f;
float2 ssfx_process_ripples(float4 ripples, float3 setup)
{
	float2 ripples_N = ripples.yz * 2.0 - 1.0;
	float RFrac = frac(ripples.w + timers.x * setup.x); 
	float TimeFrac = RFrac - 1.0f + ripples.x; 
	float RFreq = clamp(TimeFrac * setup.z, 0.0f, 4.0); 
	float FinalFactor = saturate(0.7f - RFrac) * ripples.x * sin( RFreq * SSFX_ripples_PI); 
	FinalFactor *= (1.0f - smoothstep(0.0f, 4.0f, RFreq));
	ripples_N *= FinalFactor * setup.y;
	return ripples_N;
}

float2 SSSRainRings(float2 uv, float distanceVS, float density)
{
    float2 dx = ddx(uv);
    float2 dy = ddy(uv);
    float fade = saturate(1.0f - distanceVS / 15.0f);
    [branch]
    if (density * fade <= 0.001f) return 0.0f;
    float4 a = s_rainsplash.SampleGrad(smp_base, uv, dx, dy);
    float4 b = s_rainsplash.SampleGrad(smp_base, uv * 0.61f + SSFX_ripples_offset.xy, dx * 0.61f, dy * 0.61f);
    float4 c = s_rainsplash.SampleGrad(smp_base, uv * 0.87f + SSFX_ripples_offset.zw, dx * 0.87f, dy * 0.87f);
    float3 speed = SSFX_ripples_speed * 0.85f;
    float2 rings = ssfx_process_ripples(a, float3(speed.x, 1.0f, 10.0f));
    rings += ssfx_process_ripples(b, float3(speed.y, 1.0f, 10.0f));
    rings += ssfx_process_ripples(c, float3(speed.z, 1.0f, 10.0f));
    return clamp(rings * fade, -1.0f, 1.0f) * saturate(density);
}
#endif
