-- See https://wiki.hypr.land/configuring/layouts/dwindle-layout/ for more
hl.config({
    dwindle = {
        preserve_split = true, -- You probably want this
    },
})

-- See https://wiki.hypr.land/configuring/layouts/master-layout/ for more
hl.config({
    master = {
        new_status = "master",
    },
})

-- See https://wiki.hypr.land/configuring/layouts/scrolling-layout/ for more
hl.config({
    general = {
      layout = "scrolling"
    },
    scrolling = {
        follow_focus = 2,
        follow_min_visible = 0.0,
        focus_fit_method = 1,
        fullscreen_on_one_column = true,
    },
})

