#include "common.hlsli"
#include "sss_options.hlsli"

uniform float4 ui_emissive_tint;

struct LaserRay
{
    float2 tc0 : TEXCOORD0;
    float4 c0 : COLOR0;
    float3 position : TEXCOORD1;
    float4 hpos : SV_POSITION;
    float fog : FOG;
};

float4 main(LaserRay I) : SV_Target
{
    float4 beam = s_base.Sample(smp_base, I.tc0);
    float z = s_position.Load(int3(I.hpos.xy, 0)).x;
    float2 uv = I.hpos.xy * pos_decompression_params2.zw;
    float depth = z >= 0.99999f ? 10000.0f : GbufferGetPointRealUnjitter(uv, z).z;
    float fade = I.position.z > 5.0f ? 1.0f - smoothstep(10.0f, 300.0f, depth) : 1.0f;
    float fog = 1.0f - saturate(I.fog);
#if SSS_HEIGHT_FOG
    float y = mul(m_invV, float4(I.position, 1.0f)).y;
    fog = saturate(fog + fog * Fog_Density * (1.0f - smoothstep(-Fog_Height, Fog_Height, y)));
#endif
    float visibility = (1.0f - fog) * (1.0f - fog);
    return float4(GammaToLinear(beam.rgb) * ui_emissive_tint.rgb, saturate(beam.a * I.c0.a * fade * visibility));
}
