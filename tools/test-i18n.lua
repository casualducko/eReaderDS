-- Checks for app/i18n.lua (optional Simplified Chinese interface).
--   luajit tools/test-i18n.lua        (run from the repository root)
local calls, font_calls, current_font, font_sizes = {}, {}, nil, {}
local function fakefont(size)
    local u = newproxy(true)
    getmetatable(u).__index = { setFallbacks = function(self, fb) font_calls[#font_calls + 1] = { font = self, fallback = fb } end }
    font_sizes[u] = size
    return u
end
love = {
    filesystem = { newFileData = function(path) assert(path == "ui-cjk.otf", path) return { kind = "ui-cjk-font-data" } end },
    graphics = {
        print = function(text, ...) calls[#calls + 1] = { "print", text }; return "printed:" .. tostring(text) end,
        printf = function(text, ...) calls[#calls + 1] = { "printf", text }; return "printed:" .. tostring(text) end,
        getFont = function() return current_font end,
        newFont = function(data, size) assert(data.kind == "ui-cjk-font-data"); return fakefont(size) end,
    },
}
package.path = "app/?.lua;" .. package.path
local I = require("i18n")
local function eq(a, b, m) if a ~= b then error((m or "") .. " expected " .. tostring(b) .. " got " .. tostring(a), 2) end end

I.install()
eq(I.language(), "en", "English is the default")
eq(I.active(), false)
-- Default English: no translation, no Chinese fallback font loaded for the UI.
local ui30, ui22, ui44 = fakefont(30), fakefont(22), fakefont(44)
eq(love.graphics.print("My Books"), "printed:My Books")
eq(love.graphics.printf("Reading  ·  16%"), "printed:Reading  ·  16%")
eq(I.add_fallback(ui30, 30), false)
eq(I.add_fallback(ui22, 22), false)
eq(#font_calls, 0, "no font loaded/attached before zh")
eq(I.translate("Finished ✓"), "Finished ✓")
eq(I.hint("open"), "open")
eq(I.header("Page layout"), "PAGE LAYOUT")
eq(I.library_empty("roms/ebook", nil), "Copy .epub, .cbz or .txt files into the roms/ebook folder (folders inside it are fine), or tap Get Books to download some or send them from a phone or computer.")

-- Reading text always bypasses translation: a book word "Save" is not UI.
local read40, read48 = fakefont(40), fakefont(48)
I.set_reading_fonts({ r = read40, h = read48 })
I.set_language("zh")
eq(I.active(), true)
eq(#font_calls, 2, "switching to zh attaches fallbacks to existing UI sizes")
eq(ui30.getFallbacks, nil) -- (proxy lookup goes through __index; the recorded calls are authoritative)
eq(font_sizes[font_calls[1].fallback] + font_sizes[font_calls[2].fallback], 52, "one fallback per existing size")
current_font = ui30
eq(love.graphics.print("My Books"), "printed:我的书架")
eq(love.graphics.print("Settings"), "printed:设置")
eq(love.graphics.printf("Reading  ·  16%"), "printed:在读  ·  已读 16%")
eq(love.graphics.print("Finished ✓"), "printed:已读完 ✓")
eq(love.graphics.print("Page 12 of 340"), "printed:第 12 / 共 340 页")
eq(love.graphics.print("37.5% read"), "printed:已读 37.5%")
eq(love.graphics.print("You have v1.28.1"), "printed:当前版本 v1.28.1")
eq(love.graphics.print("eReaderDS v1.29 is available: press Start"), "printed:eReaderDS v1.29 有新版本：按 Start 更新")
eq(love.graphics.print("Your 3 finished books are hidden. Press Y to show them."), "printed:已读完的 3 本书已隐藏。按 Y 显示。")
eq(I.translate("Select"), "选择")
eq(I.library_empty("roms/ebook", nil), "将 .epub、.cbz 或 .txt 文件放进 roms/ebook 文件夹（可以放在其中的子文件夹里），或轻触「获取书籍」下载一些，也可以从手机或电脑发送过来。")
eq(I.library_empty("Ebook", "on your SD card"), "将 .epub、.cbz 或 .txt 文件放进 Ebook 文件夹，位于 SD 卡上（可以放在其中的子文件夹里），或轻触「获取书籍」下载一些，也可以从手机或电脑发送过来。")

-- Menu headings are translated before upper-casing, so they don't collide with status badges.
eq(I.header("Reading"), "阅读"); eq(I.header("This book"), "本书")
eq(I.header("Page layout"), "页面布局"); eq(I.header("More settings"), "更多设置")
eq(I.header("Top of page"), "页首"); eq(I.header("unknown heading"), "UNKNOWN HEADING")

-- Lower-case hint vocabulary is separate from ordinary text and keeps its spacing data in sync.
for src, want in pairs({ ["open"] = "打开", ["options"] = "选项", ["sort"] = "排序", ["filter"] = "筛选",
        ["back"] = "返回", ["change"] = "更改", ["select"] = "选择", ["try again"] = "重试",
        ["show code"] = "显示代码", ["download"] = "下载", ["note, colour…"] = "笔记、颜色…" }) do eq(I.hint(src), want, src) end
eq(I.hint("more 2/5"), "更多 2/5")
current_font = ui22
eq(love.graphics.print("‹ Title ›"), "printed:‹ Title ›") -- composite sort label is translated at source
eq(I.translate("Title"), "书名")
eq(love.graphics.print("open"), "printed:open", "ordinary lowercase draw is not the hint vocabulary")

-- User content drawn with reading fonts passes through untouched in every language.
current_font = read40
love.graphics.print("Save") -- the captured argument below is what reached the real print function
eq(calls[#calls][2], "Save")
eq(I.translate("Finished ✓"), "已读完 ✓") -- explicit UI translation still works, but draw path bypasses
-- A Chinese title/book text is passed through as-is; fallback rendering happens in LÖVE.
current_font = ui44
eq(love.graphics.print("三体全集（全三部）"), "printed:三体全集（全三部）")
eq(love.graphics.print("Unknown title stays intact"), "printed:Unknown title stays intact")

-- A UI font created after the language switch gets its fallback directly.
local uiOld = #font_calls
local later = fakefont(34)
eq(I.add_fallback(later, 34), true)
eq(#font_calls, uiOld + 1, "new UI font attached while zh active")

-- Switching back is immediate, leaves the user's reading fonts and data alone, and can switch again.
I.set_language("en")
current_font = ui30
eq(love.graphics.print("My Books"), "printed:My Books")
eq(love.graphics.printf("Finished ✓"), "printed:Finished ✓")
eq(I.hint("open"), "open"); eq(I.header("Reading"), "READING")
I.set_language("zh"); current_font = ui30
eq(love.graphics.print("My Books"), "printed:我的书架")
eq(I.translate("Interface language"), "界面语言")
eq(I.translate("English"), "英语")
print("i18n: ok")
