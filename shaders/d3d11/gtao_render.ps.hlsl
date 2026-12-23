#include "common.hlsli"
#include "sss_ao.hlsli"

uint main(PSInputFullscreen I) : SV_Target0
{
    uint2 pixel = uint2(I.hpos.xy);
    float z = s_position.Load(int3(pixel, 0)).x;
    if (z >= 0.99999f) return f32tof16(1000.0f) | (f32tof16(1.0f) << 16);
    float4 data = s_normal.Load(int3(pixel, 0));
    float3 n = NormalDecode(data.xy * 2.0f - 1.0f);
    float3 p = GbufferGetPointRealUnjitter(I.texcoord.xy, z);
    float ao = SSSOcclusion(pixel, z, p, n, uint(data.w * MAX_ID));
    return f32tof16(p.z) | (f32tof16(ao) << 16);
}
