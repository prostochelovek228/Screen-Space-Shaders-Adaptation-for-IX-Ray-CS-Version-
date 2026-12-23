#include "common.hlsli"

Texture2D<float> t_coc_prev;
Texture2D<float> t_focus;

float4 dof_params;

float4 main(PSInputFullscreen I) : SV_Target
{
    float rawDepth = s_position.SampleLevel(smp_nofilter, I.texcoord.xy, 0).x;
    float depth = GbufferGetPointRealUnjitter(I.texcoord.xy, rawDepth).z;
    if (rawDepth < 0.02f)
    {
        float blur = 1.1f * (1.0f - smoothstep(0.15f, 0.40f, depth));
        float2 center = I.texcoord.xy - 0.5f;
        center.x *= pos_decompression_params2.x / max(pos_decompression_params2.y, 1.0f);
        float radial = length(center);
        float edge = smoothstep(0.0f, 0.7f, radial);
        blur *= smoothstep(0.025f, 0.14f, radial);
        return saturate(blur + pow(edge, 1.5f) * 1.33f * 0.30f);
    }
    float focus = t_focus.Sample(smp_nofilter, 0.5f).x;
    float coc = dof_params.x * dof_params.x / max(abs(dof_params.y * (focus - dof_params.x)), 1e-6f);
    return saturate(coc * abs(depth - focus) / max(abs(depth), 1e-5f) * abs(dof_params.z));
}
