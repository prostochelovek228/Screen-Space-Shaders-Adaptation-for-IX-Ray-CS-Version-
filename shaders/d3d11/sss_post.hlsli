#include "sss_options.hlsli"
Texture2D s_lut_atlas;
#include "sss_droplets.hlsli"
#include "sss_atmosphere.hlsli"
#if SSS_LENS && !defined(NO_BLOOM)
#include "sss_lens.hlsli"
#endif

float3 ssfx_lut_pp(float3 base_col)
{
    float3 cells = base_col * 32.0f - base_col;
    float lut_frac = frac(cells.b);
    cells.rg = float2(0.5f / 1024.0f, 0.5f / 128.0f) + cells.rg * float2(1.0f / 1024.0f, 1.0f / 128.0f);
    cells.r += (cells.b - lut_frac) * (1.0f / 32.0f);

    float4 uvs = float4(cells.rg, cells.r + (1.0f / 32.0f), cells.g);

    float2 grp_offset = float2(0.0, float(SSS_LUT_GROUP) * 0.25f);

    float3 lut_col = lerp(  s_lut_atlas.SampleLevel(smp_linear, uvs.xy + grp_offset, 0).rgb,
                            s_lut_atlas.SampleLevel(smp_linear, uvs.zw + grp_offset, 0).rgb,
                            lut_frac);

    return lerp(base_col, lut_col, SSS_LUT_BLEND);
}

float3 SSSPost(float3 color, float2 uv)
{
    uint w, h;
    s_position.GetDimensions(w, h);
    uint2 px = min(uint2(saturate(uv) * float2(w,h)), uint2(w-1,h-1));
    float z = s_position.Load(int3(px, 0)).x;
#if SSS_HUD_DROPS
    float3 hudPoint = GbufferGetPointRealUnjitter(uv, clamp(z, 1e-6f, 0.02f));
    float3 dx = ddx(hudPoint);
    float3 dy = ddy(hudPoint);
#endif
#if SSS_DEBAND
    [branch]
    if (z >= 0.99999f) color = SSSDebandSky(color, uv, 1.0f / float2(w, h));
#endif
#if SSS_HEIGHT_FOG
    color = SSSFogScatter(color, uv, z, 1.0f / float2(w, h));
#endif
#if SSS_HUD_DROPS
    [branch]
    if (z > 0.0f && z < 0.02f && rain_params.x > 0.0f)
    {
        float intensity = saturate(rain_params.x * 2.2f) * SSS_DROP_STRENGTH;
        float3 axis = abs(cross(dx, dy));
        axis *= rsqrt(max(dot(axis, axis), 1e-24f));
        int3 ma = axis.x > max(axis.y, axis.z) ? int3(0,1,2) :
                  (axis.y > axis.z ? int3(1,2,0) : int3(2,0,1));
        float2 tc = float2(hudPoint[ma.y], hudPoint[ma.z]) * 1.25f;
        float2 gx = float2(dx[ma.y], dx[ma.z]) * 1.25f;
        float2 gy = float2(dy[ma.y], dy[ma.z]) * 1.25f;
        float4 layer0 = s_hud_rain.SampleGrad(smp_base, tc * 15.0f, gx * 15.0f, gy * 15.0f);
        float4 layer1 = s_hud_rain.SampleGrad(smp_base, (tc + float2(0.23f,0.46f)) * 8.0f, gx * 8.0f, gy * 8.0f);
        intensity *= pow(saturate(axis[ma.x]), 5.0f);
        float3 drops = ssfx_process_drops(layer0, 0.2f, intensity);
        drops += ssfx_process_drops(layer1, 0.1f, intensity);
        float2 offset = clamp(drops.xy, -1.0f, 1.0f) * 0.006f;
        uint2 samplePx = min(uint2(saturate(uv + offset) * float2(w,h)), uint2(w-1,h-1));
        float sampleDepth = s_position.Load(int3(samplePx, 0)).x;
        if (sampleDepth <= 0.0f || sampleDepth >= 0.02f) offset = 0.0f;
        float3 refracted = s_base0.SampleLevel(smp_rtlinear, saturate(uv + offset), 0).rgb;
        color = lerp(color, refracted, saturate(drops.z)) + saturate(-drops.y) * 0.19f * sqrt(saturate(dot(color, float3(0.30f, 0.59f, 0.11f))));
    }
#endif
#if SSS_LENS && !defined(NO_BLOOM)
    color = SSSLens(color, uv);
#endif
#if SSS_LUT
    color = ssfx_lut_pp(saturate(color));
#endif
    return color;
}
