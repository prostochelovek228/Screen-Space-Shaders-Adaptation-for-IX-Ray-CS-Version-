#include "common.hlsli"
struct v_vert
{
    float4 P : POSITION;
    float4 N : NORMAL;
    float4 T : TANGENT;
    float4 B : BINORMAL;
    float4 color : COLOR0;
    int2 uv : TEXCOORD0;
};
struct vf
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
void main(in v_vert v, out vf o)
{
    v.N = unpack_D3DCOLOR(v.N);
    v.T = unpack_D3DCOLOR(v.T);
    v.B = unpack_D3DCOLOR(v.B);
    v.color = unpack_D3DCOLOR(v.color);
    float4 P = v.P;

    o.pos = P.xyz;
    o.v2point = P.xyz - eye_position;
    o.tbase = P.xz * 0.3;
    o.tnorm0 = o.tbase;
    o.tnorm1 = o.tbase;
    float3 N = normalize(unpack_bx2(v.N.xyz));
    float3 T = float3(-1.0f, 0.0f, 0.0f);
    T = normalize(T - dot(T, N) * N);
    float3 B = cross(N, T);
    float3x3 xform = mul((float3x3)m_W, float3x3(
        T.x, B.x, N.x,
        T.y, B.y, N.y,
        T.z, B.z, N.z));
    o.M1 = xform[0];
    o.M2 = xform[1];
    o.M3 = xform[2];
    o.hpos = mul(m_VP, P);
    o.c0 = float4(v.color.xyz, v.N.w);
    o.hpos.xy += m_taa_jitter.xy * o.hpos.w;
    o.tctexgen = mul(m_V, P).xyz;
}
