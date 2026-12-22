# Lua 5.1 headers

- `include/` holds the Lua 5.1.5 public headers (MIT licence, see the notice at the end of `lua.h`).
  They come from the Ubuntu `liblua5.1-0-dev` package. Its `luaconf.h` only differs from upstream in the
  non-Windows default search paths, which don't affect the Windows build.
- `lua.def` lists the exports of DCS World's own `bin/lua.dll` (64-bit Lua 5.1). CMake turns it into
  `lua.lib` with MSVC's `lib.exe`, so the mod links against the Lua that DCS already has loaded.
  Regenerate it if a DCS update ever changes `lua.dll`.
