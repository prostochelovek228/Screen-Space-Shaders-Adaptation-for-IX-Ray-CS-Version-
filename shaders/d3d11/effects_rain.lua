function normal(shader, t_base, t_second, t_detail)
    shader:begin("effects_rain", "effects_rain")

    :zb(true, false)
    :blend(true, blend.srcalpha, blend.invsrcalpha)

    shader:dx10texture("s_base", "fx\\rain_drop")
    shader:dx10texture("s_accumulator", "$user$accum")
    shader:dx10texture("s_image", "$user$generic")
    shader:dx10texture("s_position", "$user$position")
    shader:dx10texture("s_velocity", "$user$velocity")
    shader:dx10sampler("smp_rtlinear")
    shader:dx10sampler("smp_base")
end
