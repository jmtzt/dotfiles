-- tmux keys, with ctrl+a as the prefix. tmux windows are Rex tabs, tmux panes are Rex panes.

-- Pressing ctrl+a twice sends ctrl+a to the program.
rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })

-- Tabs
rex.bind("ctrl+a>c", "client.tab.new")
rex.bind("ctrl+a>,", "client.tab.rename")
rex.bind("ctrl+a>shift+7", "client.tab.close")
rex.bind("ctrl+a>ctrl+h", "client.tab.previous")
rex.bind("ctrl+a>ctrl+l", "client.tab.next")
rex.bind("ctrl+a>ctrl+shift+h", "client.tab.move.backward")
rex.bind("ctrl+a>ctrl+shift+l", "client.tab.move.forward")
for i = 1, 9 do
  rex.bind("ctrl+a>" .. i, "client.tab.goto", { index = i })
end

-- Panes
rex.bind("ctrl+a>-", "pane.split.down")
rex.bind("ctrl+a>shift+-", "pane.split.right")
rex.bind("ctrl+a>h", "pane.focus.left")
rex.bind("ctrl+a>j", "pane.focus.down")
rex.bind("ctrl+a>k", "pane.focus.up")
rex.bind("ctrl+a>l", "pane.focus.right")
rex.bind("ctrl+a>o", "pane.focus_next")
rex.bind("ctrl+a>shift+h", "pane.resize", { direction = "left" })
rex.bind("ctrl+a>shift+j", "pane.resize", { direction = "down" })
rex.bind("ctrl+a>shift+k", "pane.resize", { direction = "up" })
rex.bind("ctrl+a>shift+l", "pane.resize", { direction = "right" })
rex.bind("ctrl+a>z", "pane.zoom")
rex.bind("ctrl+a>shift+=", "pane.zoom")
rex.bind("ctrl+a>x", "pane.close")

-- Sessions
rex.bind("ctrl+a>ctrl+f", "session.switch")

-- sesh picker in a popup, as in tmux. Actions run without the shell's PATH.
local home = os.getenv("HOME")

local function first_file(paths)
  for _, p in ipairs(paths) do
    local f = io.open(p, "r")
    if f then
      f:close()
      return p
    end
  end
end

local sesh = first_file({ "/opt/homebrew/bin/sesh", home .. "/go/bin/sesh", "/usr/local/bin/sesh" })
local rex_dir = home .. "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS"
local path = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:" .. rex_dir

if sesh then
  rex.action({
    name = "sesh_pick",
    title = "Sesh Picker",
    category = "Sessions",
    run = function(ctx)
      local ok, err = rex.session.new_layer({
        bounds = { 0.1, 0.1, 0.8, 0.8 },
        focus = true,
        layout = rex.layout.block({
          flavor = "com.superlogical.terminal.shell",
          options = {
            command = { "/usr/bin/env", "PATH=" .. path, "SESH_REX_CLIENT=" .. (ctx.client_id or ""), sesh, "picker", "--icons" },
            shell = "none",
          },
        }),
      })
      if ok == nil then
        error(err, 0)
      end
    end,
  })
  rex.bind("ctrl+a>f", "sesh_pick")
end
