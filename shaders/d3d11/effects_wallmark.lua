function normal(shader, t_base, t_second, t_detail)
    local blood = t_base and string and string.find(string.lower(t_base), "blood", 1, true)
    shader:begin("effects_wallmark", blood and "sss_blood" or "stub_default_ma")
        :blend(true, blood and blend.srcalpha or blend.destcolor, blood and blend.invsrcalpha or blend.srccolor)
        :zb(true, false)
    shader:dx10texture("s_base", t_base)
    shader:dx10sampler("smp_rtlinear")
    shader:dx10color_write_enable(true, true, true, false)
end
