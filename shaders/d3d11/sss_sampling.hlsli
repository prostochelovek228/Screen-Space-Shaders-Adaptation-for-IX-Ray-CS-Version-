#ifndef SSS_CS_SAMPLING
#define SSS_CS_SAMPLING
#include "sss_options.hlsli"
static const float3 ssfx_hemisphere[16] = {
    float3(-0.134, 0.044, -0.825),
    float3(0.045, -0.431, -0.529),
    float3(-0.537, 0.195, -0.371),
    float3(0.525, -0.397, 0.713),
    float3(0.895, 0.302, 0.139),
    float3(-0.613, -0.408, -0.141),
    float3(0.307, 0.822, 0.169),
    float3(-0.819, 0.037, -0.388),
    float3(0.376, 0.009, 0.193),
    float3(-0.006, -0.103, -0.035),
    float3(0.098, 0.393, 0.019),
    float3(0.542, -0.218, -0.593),
    float3(0.526, -0.183, 0.424),
    float3(-0.529, -0.178, 0.684),
    float3(0.066, -0.657, -0.570),
    float3(-0.214, 0.288, 0.188)
};

bool SSSProject(float3 p, bool hud, out uint2 pixel)
{
    float4 clipPos = hud ? mul(m_P_hud, float4(p, 1)) : mul(m_P, float4(p, 1));
    float2 uv = clipPos.xy / max(clipPos.w, 0.00001f) * float2(0.5f, -0.5f) + 0.5f;
    pixel = uint2(min(saturate(uv) * pos_decompression_params2.xy, pos_decompression_params2.xy - 1.0f));
    return clipPos.w > 0.0f && all(uv >= 0.0f) && all(uv < 1.0f);
}

float3 SSSRay(float3 ray, float2 rotation)
{
    return float3(ray.x * rotation.x - ray.y * rotation.y,
                  ray.x * rotation.y + ray.y * rotation.x, ray.z);
}
#endif
