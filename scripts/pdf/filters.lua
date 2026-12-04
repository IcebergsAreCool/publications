-- Pandoc Lua filter for the book PDF (LaTeX output only).
--
-- * Div.web-only (e.g. the PDF download button) -> removed
-- * Div.callout (converted MkDocs admonitions) -> tcolorbox "callout"
-- * Code blocks that pandoc does not highlight -> fvextra Verbatim with
--   line breaking, so long lines and ASCII trees do not run off the page.

if not FORMAT:match("latex") then
  return {}
end

local function latex_escape(s)
  return (s:gsub("[\\{}$&#^_%%~]", function(c)
    if c == "\\" then return "\\textbackslash{}" end
    if c == "^" then return "\\textasciicircum{}" end
    if c == "~" then return "\\textasciitilde{}" end
    return "\\" .. c
  end))
end

local CALLOUT_COLORS = {
  note = "calloutnote", info = "calloutnote", abstract = "calloutnote",
  tip = "callouttip", success = "callouttip", example = "callouttip",
  warning = "calloutwarning", caution = "calloutwarning", question = "calloutwarning",
  danger = "calloutdanger", failure = "calloutdanger", bug = "calloutdanger",
}

function Div(el)
  -- Website-only content, such as the PDF download button
  if el.classes:includes("web-only") then
    return {}
  end
  if not el.classes:includes("callout") then
    return nil
  end
  local kind = el.classes[2] or "note"
  local color = CALLOUT_COLORS[kind] or "calloutnote"
  local title = el.attributes["title"] or (kind:gsub("^%l", string.upper))
  local blocks = { pandoc.RawBlock("latex",
    "\\begin{callout}{" .. color .. "}{" .. latex_escape(title) .. "}") }
  for _, block in ipairs(el.content) do
    table.insert(blocks, block)
  end
  table.insert(blocks, pandoc.RawBlock("latex", "\\end{callout}"))
  return blocks
end

-- Blocks without a language (or marked as plain text) are not highlighted by
-- pandoc and would otherwise become a plain `verbatim` without line breaks.
local PLAIN = { [""] = true, text = true, plaintext = true, txt = true, console = true }

function CodeBlock(el)
  local lang = el.classes[1] or ""
  if not PLAIN[lang] then
    return nil -- leave it to pandoc's syntax highlighting
  end
  return pandoc.RawBlock("latex",
    "\\begin{PlainCode}\n" .. el.text .. "\n\\end{PlainCode}")
end

-- Center images that stand alone in a paragraph (rendered diagrams have no
-- caption, so pandoc would otherwise place them at the left margin).
function Para(el)
  if #el.content == 1 and el.content[1].t == "Image" then
    return {
      pandoc.RawBlock("latex", "\\begin{center}"),
      el,
      pandoc.RawBlock("latex", "\\end{center}"),
    }
  end
end
