#ifndef SSS_REFRACT
#define SSS_REFRACT

float SSSTransmittedUV(inout float2 uv)
{
#ifndef DISABLE_MOTION_VECTORS
    int2 pixel = int2(clamp(uv * pos_decompression_params2.xy, 0.0f, pos_decompression_params2.xy - 1.0f));
    float2 velocity = s_velocity.Load(int3(pixel, 0)).xy;
    uv += velocity * float2(-0.5f, 0.5f);
#endif
    float edge = min(min(uv.x, uv.y), min(1.0f - uv.x, 1.0f - uv.y));
    uv = saturate(uv);
    return smoothstep(0.0f, 0.015f, edge);
}
#endif
