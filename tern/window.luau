tern.command({
    id = "paste",
    title = "Paste in Pi",
    run = function(cx)
        local pane = cx.session:pane("@focused")
        -- Tern reports the launching shell as the program, even while Pi runs.
        if pane and pane.program and pane.title:match("^π %- ") and cx.hosts:current().kind == "local" then
            cx:run(pane.pane, "\x16") -- Ctrl+V
        else
            cx:command("paste")
        end
    end,
})
