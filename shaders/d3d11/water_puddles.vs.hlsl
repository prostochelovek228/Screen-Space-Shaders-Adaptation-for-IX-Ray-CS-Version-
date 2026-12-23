#include "common.hlsli"

float puddle_constants;

struct PuddleVertex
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
    float2 localXZ : TEXCOORD9;
    float4 c0 : COLOR0;
    float4 hpos : SV_POSITION;
};

PuddleVertex main(uint vertex : SV_VertexID)
{
    static const float2 corners[6] = {
        float2(-1,-1), float2(-1,1), float2(1,-1),
        float2(-1,1), float2(1,1), float2(1,-1)
    };
    PuddleVertex v;
    v.localXZ = corners[vertex % 6];
    v.pos = mul(m_W, float4(v.localXZ.x, puddle_constants, v.localXZ.y, 1.0f));
    float4 world = float4(v.pos, 1.0f);
    v.v2point = v.pos - eye_position;
    v.tctexgen = mul(m_V, world).xyz;
    v.hpos = mul(m_VP, world);
    v.hpos.xy += v.hpos.w * m_taa_jitter.xy;
    v.tbase = world.xz * 0.3f;
    v.tnorm0 = world.xz * 0.86f;
    v.tnorm1 = float2(max(0.0f, puddle_constants), 0.0f);
    v.M1 = float3(-1,0,0);
    v.M2 = float3(0,0,1);
    v.M3 = float3(0,-1,0);
    v.c0 = float4(0,0,0,0.7f);
    return v;
}
