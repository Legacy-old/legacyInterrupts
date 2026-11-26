std = "lua51"

-- StyLua owns line width; Luacheck checks semantics and explicit API boundaries.
ignore = { "631" }

-- Runtime code reaches the client only through the injected `api` table (Bootstrap passes _G).
-- Add a read_global here only with a real use in the right layer.
read_globals = {}

files["**/*.lua"] = {
    implicit_defined_globals = false,
}

-- Tests install explicit fake ports, without broad WoW global exemptions.
files["Tests/**/*.lua"] = {
    ignore = { "212" },
}
