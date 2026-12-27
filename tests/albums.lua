-- Run from the plugin directory with lua tests/albums.lua (Lua 5.4).
-- Substitute only the audio and network boundaries, never contact a service.
local f = assert(io.open("main.lua", "r"))
local code = f:read("*a")
f:close()
local start = assert(code:find("\nreturn {\n  init = init,", 1, true))
local test = [=[
jarvis = {
  now = function() return 0 end,
  json = {decode = function() return {} end, encode = function() return "" end},
  urlencode = tostring,
  norm = tostring,
  audio = {play = function() return {} end, stop = function() end},
}
state.accounts = {{id="a", token="fixture", label="", aliases={}, voiceprint_id=""}}
state.default_account_id = "a"
resolve_stream_url = function() return "fixture" end
for phrase, want in pairs({
  ["альбом группа крови"] = "группа крови",
  ["альбом группы кино"] = "группы кино",
  ["включи мне весь альбом группа крови"] = "группа крови",
  ["кино альбом группа крови"] = "кино группа крови",
  ["кино чёрный альбом"] = "кино чёрный альбом",
  ["альбом чёрный альбом"] = "чёрный альбом",
  ["album the wall"] = "the wall",
}) do
  assert(album_query(phrase) == want, phrase .. " / " .. tostring(album_query(phrase)))
end
for _, phrase in ipairs({"кино группа крови", "песню из альбома кино", "песня альбом", "альбомная", "the album leaf"}) do
  assert(album_query(phrase) == nil, phrase)
end

local found, asked
api_request = function(_, path)
  if path:find("/search?type=album", 1, true) then
    asked = path
    return {albums={results=found}}
  elseif path:find("/search?type=track", 1, true) then
    return {tracks={results={{id=99, title="Песня", artists={{name="Кино"}}}}}}
  elseif path == "/albums/10/with-tracks" then
    return {title="Группа крови", volumes={{{id=1,title="Раз"},{id=2,title="Два"}},{{id=3,title="Три"}}}}
  end
  return {}
end
local single = {id=9, title="Группа крови", type="single", artists={{name="Кавер"}}}
local full = {id=10, title="Группа крови", artists={{name="КИНО"}}}
local function call(op, args) return music({op=op, args=args}).value end

found = {full, single}
local r = call("play", {query="альбом группа крови"})
assert(asked:find("text=группа крови&", 1, true))
assert(r.Title == "альбом «Группа крови» — КИНО" and r.track.ID == "1")
assert(state.track.ID == "1" and #state.queue == 2 and state.playlist and not state.wave_mode)
advance_next(false)
advance_next(false)
assert(state.track.ID == "3" and #state.queue == 0)

found = {single, full}
assert(find_album("группа крови").ID == "10")
found = {single}
assert(find_album("группа крови").ID == "9")
found = {}
local ok, err = pcall(call, "play", {query="альбом нет такого"})
assert(not ok and tostring(err):find("Не нашёл альбом", 1, true), "missing album must fail")

found = {full}
call("play", {query="кино песня"})
assert(state.track.ID == "99")
call("enqueue", {query="альбом группа крови"})
assert(state.track.ID == "99" and #state.queue == 3)
print("Yandex Music album tests passed")
]=]
assert(load(code:sub(1,start)..test, "@main.lua"))()
