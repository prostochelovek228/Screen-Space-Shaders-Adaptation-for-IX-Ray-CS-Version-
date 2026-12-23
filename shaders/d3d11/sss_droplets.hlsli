#ifndef SSS_DROPLETS
#define SSS_DROPLETS
#include "sss_options.hlsli"
Texture2D s_hud_rain;
uniform float4 rain_params;

float3 ssfx_process_drops(float4 droplets, float speed, float intensity )
{
    float2 droplets_N = droplets.yz * 2 - 1;

    float DropsTime = timers.x * 2.0f * speed;
    float DropsFrac = 1.0f - frac(droplets.w + DropsTime);
    float DropsInt = saturate((DropsFrac * droplets.x) - 0.14f);

    DropsInt *= intensity;
    droplets_N *= DropsInt;

    return float3(droplets_N, DropsInt);
}

#endif
