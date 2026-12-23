float2 SpiralOffset(inout float2 axis, inout float radius)
{
    radius += rcp(radius);
    axis = mul(axis, float2x2(-0.666276f, 0.745705f, -0.745705f, -0.666276f));
    return axis * (radius - 1.0f);
}
