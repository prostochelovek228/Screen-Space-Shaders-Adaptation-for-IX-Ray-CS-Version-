#include "common.hlsli"
#include "sss_options.hlsli"

struct v2p
{
    float2 tc : TEXCOORD0;
    float4 c : COLOR0;

    float3 tctexgen : TEXCOORD1;
    float4 hpos : SV_POSITION;
    float fog : FOG;
};

Texture2D s_distort;
float4 main(v2p I) : SV_Target
{
    float3 world = mul(m_invV, float4(I.tctexgen, 1.0f)).xyz;
    float3 planeNormal = cross(ddx(world), ddy(world));
    planeNormal *= rsqrt(max(dot(planeNormal, planeNormal), 1e-12f));
    float3 axis = abs(planeNormal);
    float2 uv = axis.x > max(axis.y, axis.z) ? world.yz : (axis.y > axis.z ? world.zx : world.xy);
    float2 bump = s_distort.Sample(smp_base, uv * 0.5f).rg * 2.0f - 1.0f;
    float3 delta = world - eye_position;
    float distanceToGlass = max(0.001f, length(delta));
    float3 viewDir = delta / distanceToGlass;
    float fresnel = pow(saturate(dot(reflect(viewDir, planeNormal), viewDir)), 5.0f);
    float refraction = SSS_GLASS_REFRACTION + 0.05f * fresnel;
#ifdef USE_SSLR_ON_WATER
    refraction = 0.0f;
#endif
    float nearScale = clamp(rcp(distanceToGlass), 1.0f, 2.5f);
    float fade = 1.0f - smoothstep(12.0f, 45.0f, distanceToGlass);
    float2 offset = bump * (refraction * nearScale * fade);
    float amount = saturate(I.c.x + SSS_GLASS_FRESNEL * fresnel) * saturate(I.fog * I.fog) * fade;
#ifdef USE_SSLR_ON_WATER
    amount = 0.0f;
#endif
    return float4(saturate(0.5f + offset), 0.0f, amount);
}
