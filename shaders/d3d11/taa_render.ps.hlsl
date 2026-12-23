#include "sss_options.hlsli"
#include "common.hlsli"

Texture2D s_image_prev;
float4 scaled_screen_res;

float3 Lottes_Tonemap(float3 c)
{
    return saturate(c * rcp(max(c.x, max(c.y, c.z)) + 1.0));
}

float3 Lottes_Tonemap_Inverse(float3 c)
{
    return c * rcp(max(1e-5f, 1.0f - max(c.x, max(c.y, c.z))));
}

static const int2 offset_3x3[9] =
{
    int2(-1, -1),
    int2(0, -1),
    int2(1, -1),
    int2(-1, 0),
    int2(0, 0),
    int2(1, 0),
    int2(-1, 1),
    int2(0, 1),
    int2(1, 1),
};

float3 SMAABicubicFilter(
    float3 current_top,
    float3 current_bottom,
    float3 current_left,
    float3 current_right,
    float3 current_center,
    float3 previous_center,
    float2 texcoord,
    float4 rt_metrics,
    float sharpness_scale
)
{
    float2 f = frac(rt_metrics.zw * texcoord - 0.5);
    float c = 0.8 * sharpness_scale / 100.0;
    float2 w = c * (f*f-f);
    float4 color =
        float4(lerp(current_left, current_right, f.x), 1.0) * w.x +
        float4(lerp(current_top, current_bottom, f.y), 1.0) * w.y;
    color += float4((1.0 + color.w) * previous_center - color.w * current_center, 1.0);
    return color.xyz / color.w;
}

void get_3x3_depth(float2 texcoord, float2 gather_texcoord, inout float d_3x3[9])
{
    float4 d_gather0 = s_position.Gather(smp_nofilter, gather_texcoord);
    float4 d_gather1 = s_position.Gather(smp_nofilter, gather_texcoord, int2(-1, -1));

    d_3x3[0] = d_gather1.w;
    d_3x3[1] = d_gather1.z;
    d_3x3[2] = s_position.SampleLevel(smp_nofilter, texcoord, 0, int2(1, -1)).x;
    d_3x3[3] = d_gather1.x;
    d_3x3[4] = d_gather0.w;
    d_3x3[5] = d_gather0.z;
    d_3x3[6] = s_position.SampleLevel(smp_nofilter, texcoord, 0, int2(-1, 1)).x;
    d_3x3[7] = d_gather0.x;
    d_3x3[8] = d_gather0.y;
}

void get_3x3_color(float2 texcoord, float2 gather_texcoord, inout float3 c_3x3[9])
{
    float4 c_gather0_r = s_image.GatherRed(smp_nofilter, gather_texcoord);
    float4 c_gather0_g = s_image.GatherGreen(smp_nofilter, gather_texcoord);
    float4 c_gather0_b = s_image.GatherBlue(smp_nofilter, gather_texcoord);

    c_3x3[0] = s_image.SampleLevel(smp_nofilter, texcoord, 0, int2(-1, -1)).xyz;
    c_3x3[1] = s_image.SampleLevel(smp_nofilter, texcoord, 0, int2(0, -1)).xyz;
    c_3x3[2] = s_image.SampleLevel(smp_nofilter, texcoord, 0, int2(1, -1)).xyz;
    c_3x3[3] = s_image.SampleLevel(smp_nofilter, texcoord, 0, int2(-1, 0)).xyz;
    c_3x3[4] = float3(c_gather0_r.w, c_gather0_g.w, c_gather0_b.w);
    c_3x3[5] = float3(c_gather0_r.z, c_gather0_g.z, c_gather0_b.z);
    c_3x3[6] = s_image.SampleLevel(smp_nofilter, texcoord, 0, int2(-1, 1)).xyz;
    c_3x3[7] = float3(c_gather0_r.x, c_gather0_g.x, c_gather0_b.x);
    c_3x3[8] = float3(c_gather0_r.y, c_gather0_g.y, c_gather0_b.y);
}

#include "sss_taa_clip.hlsli"

float4 main(PSInputFullscreen I) : SV_Target
{
    float2 gather_texcoord = I.texcoord.xy + scaled_screen_res.zw * 0.5;

    float d_3x3[9];
    get_3x3_depth(I.texcoord.xy, gather_texcoord, d_3x3);

    float3 c_3x3[9];
    get_3x3_color(I.texcoord.xy, gather_texcoord, c_3x3);

    bool hud = d_3x3[4] < 0.02f;
    bool sky = d_3x3[4] >= 0.99999f;
    float closest = d_3x3[4];
    int2 offset = int2(0, 0);
    float3 center = Lottes_Tonemap(c_3x3[4]);
    bool skyEdge = false;
    float count = 0.0f;
    [unroll]
    for (int i = 0; i < 9; ++i)
    {
        float z = d_3x3[i];
        bool valid = ((z < 0.02f) == hud) && ((z >= 0.99999f) == sky);
        if (valid && z < closest)
        {
            closest = z;
            offset = offset_3x3[i];
        }
        c_3x3[i] = valid ? Lottes_Tonemap(c_3x3[i]) : center;
        skyEdge = skyEdge || ((z >= 0.99999f) != sky);
        count += valid ? 1.0f : 0.0f;
    }

    int2 pixel = clamp(int2(I.hpos.xy) + offset, int2(0,0), int2(scaled_screen_res.xy) - 1);
    float2 velocity = s_velocity.Load(int3(pixel, 0)).xy * float2(0.5f, -0.5f);
    float2 prev = I.texcoord.xy - velocity;
    float2 edge = scaled_screen_res.zw * 0.5f;
    if (any(prev < edge) || any(prev > 1.0f - edge) || count < 2.0f)
        return float4(Lottes_Tonemap_Inverse(center), 0.0f);

    float3 history = Lottes_Tonemap(s_image_prev.SampleLevel(smp_rtlinear, prev, 0).rgb);
    history = SMAABicubicFilter(c_3x3[1], c_3x3[7], c_3x3[3], c_3x3[5], center,
                                history, prev, scaled_screen_res.zwxy, 65.0f);
    float speed = length(velocity);
    float3 clipped;
    [branch]
    if (skyEdge)
    {
        float3 lo = min(center, min(min(c_3x3[1], c_3x3[3]), min(c_3x3[5], c_3x3[7])));
        float3 hi = max(center, max(max(c_3x3[1], c_3x3[3]), max(c_3x3[5], c_3x3[7])));
        float3 fullLo = min(lo, min(min(c_3x3[0], c_3x3[2]), min(c_3x3[6], c_3x3[8])));
        float3 fullHi = max(hi, max(max(c_3x3[0], c_3x3[2]), max(c_3x3[6], c_3x3[8])));
        float3 bounded = clamp(history, (fullLo + lo) * 0.5f, (fullHi + hi) * 0.5f);
        clipped = lerp(history, bounded, saturate(0.4f + speed * 100.0f));
    }
    else
    {
        clipped = SSSHistoryClip(center, history, c_3x3);
    }
    float weight = hud ? TAA_HudHistory : (skyEdge ? 0.95f : TAA_History);
    weight = saturate(weight - min(0.6f, speed * 60.0f));
    float3 result = lerp(center, clamp(clipped, 0.0f, 0.9999f), weight);
    return float4(Lottes_Tonemap_Inverse(result), 1.0f);
}
