#include "sss_options.hlsli"
#include "common.hlsli"
#include "sss_vegetation.hlsli"

cbuffer LodConstants
{
    float4 consts;
    float4 wind;
    float4 wave;

    float4 consts_old;
    float4 wave_old;
    float4 wind_old;

    float TreeInstanceScale;
}

Buffer<float4> TreeInstances : register(t0);

void main(in v_tree I, uint InstanceIndex : TREE_INSTANCE, out p_bumped_new O)
{
    uint Row = InstanceIndex * 6u;
    float3x4 Transform = float3x4(TreeInstances[Row], TreeInstances[Row + 1], TreeInstances[Row + 2]);
    float3x3 ViewTransform = mul((float3x3)m_V, (float3x3)Transform);
    float4 c_scale = TreeInstances[Row + 3] * TreeInstanceScale;
    float4 c_bias = TreeInstances[Row + 4] * TreeInstanceScale;
    float2 c_sun = TreeInstances[Row + 5].xy * TreeInstanceScale;

    float4 pos = float4(mul(Transform, I.P).xyz, 1.0);
    float4 pos_old = pos;

    float2 tc = I.tc.xy * consts.xy;
    float sun = I.Nh.w * c_sun.x + c_sun.y;
    float hemi = saturate((I.Nh.w * c_scale.w + c_bias.w) * 0.5f);
#if SSS_FLORA
    hemi = max(0.3f, hemi);
#endif

#if defined(USE_LENGTH_BUFFER) && !defined(USE_LM_HEMI)
    O.lmap = I.Nh.w * c_scale.xyz + c_bias.xyz;
#endif

#ifdef USE_TREEWAVE
    float2 texAndFlex = I.tc.yz * consts.yx;
    pos.xyz = MoveTree(pos.xyz, Transform._24, texAndFlex, wave, wind.xz, timers.x, eye_position);
#if !defined(DISABLE_MOTION_VECTORS) && !defined(USE_LENGTH_BUFFER)
    float3 oldEye = eye_position;
#if SSS_GRASS
    oldEye = PreviousFoliageEye();
#endif
    pos_old.xyz = MoveTree(pos_old.xyz, Transform._24, I.tc.yz * consts_old.yx,
                           wave_old, wind_old.xz, timers.y, oldEye);
#endif
#endif

    float3 Pe = mul(m_V, pos);

    O.tcdh = float4(tc.xy, hemi, sun);
    O.position = float4(Pe, 1.0f);
#if SSS_FLORA && defined(USE_TREEWAVE)
    O.position.w = -1.0f - Hash(floor(Transform._14_34 + Transform._11 * 10.0f));
#endif

    float3 N = unpack_bx4(unpack_D3DCOLOR(I.Nh).xyz);
#if SSS_FLORA && defined(USE_TREEWAVE)
    float branchMask = BranchWeight(mul(Transform, I.P).xyz, Transform._24, texAndFlex);
    float3 radial = I.P.xyz * rsqrt(max(dot(I.P.xyz, I.P.xyz), 1e-6f));
    float3 foliageN = lerp(N, radial, branchMask);
    if (dot(foliageN, foliageN) > 1e-6f)
        N = normalize(foliageN);
#endif

#if defined(USE_BUMP) || defined(USE_TDETAIL_BUMP)
    float3 T = unpack_bx4(unpack_D3DCOLOR(I.T).xyz);
    float3 B = unpack_bx4(unpack_D3DCOLOR(I.B).xyz);
#if SSS_FLORA && defined(USE_TREEWAVE)
    if (branchMask > 0.0f)
    {
        float3 basis = abs(N.z) > 0.99f ? float3(0,1,0) : float3(0,0,1);
        float3 tangent = T - N * dot(N, T);
        T = normalize(dot(tangent, tangent) > 1e-6f ? tangent : cross(N, basis));
        float3 axis = cross(N, T);
        B = dot(axis, B) < 0.0f ? -axis : axis;
    }
#endif

    float3x3 xform = mul(ViewTransform, float3x3(
        T.x, B.x, N.x,
        T.y, B.y, N.y,
        T.z, B.z, N.z));

    O.M1 = xform[0];
    O.M2 = xform[1];
    O.M3 = xform[2];
#else
    N = mul(ViewTransform, N);

    O.M1 = N.xxx;
    O.M2 = N.yyy;
    O.M3 = N.zzz;
#endif

    O.hpos = mul(m_VP, pos);

#if !defined(DISABLE_MOTION_VECTORS) && !defined(USE_LENGTH_BUFFER)
    O.hpos_curr = O.hpos;
    O.hpos_old = mul(m_VP_old, pos_old);
#endif

    O.hpos.xy += m_taa_jitter.xy * O.hpos.w;
}
