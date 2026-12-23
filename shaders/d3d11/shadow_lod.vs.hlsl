#include "sss_options.hlsli"
#include "common.hlsli"
#include "sss_vegetation.hlsli"

uniform float4 consts;
uniform float4 wind, wave;
Buffer<float4> TreeInstances : register(t0);

void main(in v_shadow_direct_aref I, uint InstanceIndex : TREE_INSTANCE, out p_shadow O)
{
    uint Row = InstanceIndex * 6u;
    float3x4 Transform = float3x4(TreeInstances[Row], TreeInstances[Row + 1], TreeInstances[Row + 2]);
    float4 pos = float4(mul(Transform, I.P).xyz, 1.0f);

#ifdef USE_TREEWAVE
    float2 texAndFlex = I.tc.yz * consts.yx;
    pos.xyz = MoveTree(pos.xyz, Transform._24, texAndFlex, wave, wind.xz, timers.x, eye_position);
#endif

    O.hpos = mul(m_VP, pos);
    O.tc0 = I.tc.xy * consts.xy;
}
