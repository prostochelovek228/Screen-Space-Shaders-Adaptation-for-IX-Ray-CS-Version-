#include "common.hlsli"
#include "shadow.hlsli"

struct v2p
{
    float3 lightToPos : TEXCOORD0;
    float3 vPos : TEXCOORD1;
    float fDensity : TEXCOORD2;
};

uniform float4 m_lmap[2];

float4 main(v2p I) : SV_Target
{
    float4 P4 = float4(I.vPos, 1.0f);
    float4 PS = mul(m_shadow, P4);
    if (PS.w <= 1e-5f) return 0.0f;
    float3 coord = PS.xyz / PS.w;
    float occ = s_smap.SampleCmpLevelZero(smp_smap, coord.xy, coord.z);
    float2 uv = float2(dot(P4, m_lmap[0]), dot(P4, m_lmap[1])) / PS.w;
    float3 lightmap = s_lmap.SampleLevel(smp_rtlinear, uv, 0).rgb;
    float rsqr = dot(I.lightToPos, I.lightToPos);
    float att = saturate(1.0f - rsqr * Ldynamic_pos.w);
    att *= saturate(mul(m_P, P4).z * 2.5f);
    float3 result = I.fDensity * occ * att * lightmap * Ldynamic_color.xyz;
    return float4(GammaToLinear(max(result, 0.0f)), 0.0f);
}
