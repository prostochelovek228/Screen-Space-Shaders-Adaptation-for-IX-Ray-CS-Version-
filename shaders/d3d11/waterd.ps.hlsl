#include "common.hlsli"
Texture2D s_nmap;
#include "sss_water.hlsli"

struct WaterDistort
{
    float2 tbase : TEXCOORD0;
    float2 tnorm0 : TEXCOORD1;
    float2 tnorm1 : TEXCOORD2;
    float3 M1 : TEXCOORD3;
    float3 M2 : TEXCOORD4;
    float3 M3 : TEXCOORD5;
    float3 v2point : TEXCOORD6;
    float3 tctexgen : TEXCOORD7;
    float3 pos : TEXCOORD8;
    float4 c0 : COLOR0;
    float4 hpos : SV_POSITION;
};

float4 main(WaterDistort I) : SV_Target
{
    float alpha = 1.0f - s_base.Sample(smp_base, I.tbase).w;
    float variation;
    float2 slope = SurfaceSlope(I.pos.xz, I.tnorm0, I.tnorm1, WaterCycle(),
                                length(I.v2point), I.c0.w, variation);
#ifdef USE_SOFT_WATER
    float3 bottom = GbufferGetPoint(I.hpos.xy).xyz;
    alpha *= saturate(length(bottom - I.tctexgen) * 3.75f);
#endif
    float fog = 1.0f - calc_fogging(I.pos);
    return float4(saturate(0.5f + slope * 0.5f), 0.08f, alpha * fog * 0.25f);
}
