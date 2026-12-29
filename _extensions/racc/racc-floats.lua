-- Word. Quarto envuelve los objetos numerados en una tabla de diseño.
-- El rótulo ya contiene el idioma y el número asignados por Quarto.
local stringify = pandoc.utils.stringify

local function unwrap(block)
  if block.t ~= "Table" or #block.bodies ~= 1 then return end
  local rows = block.bodies[1].body
  if #rows ~= 1 or #rows[1].cells ~= 1 then return end
  local contents = rows[1].cells[1].contents
  local div = contents[1]
  if #contents == 1 and div.t == "Div" and
     (div.identifier:match("^tbl%-") or div.identifier:match("^fig%-")) then
    return div
  end
end

local function caption(div, style)
  for i, p in ipairs(div.content) do
    if p.t == "Para" then
      local label, title = pandoc.Inlines{}, pandoc.Inlines{}
      local target = label
      for _, item in ipairs(p.content) do
        if target == label and item.t == "Str" and (item.text == ":" or item.text == ".") then
          target = title
        elseif item.t ~= "RawInline" or item.format ~= "openxml" or not item.text:find("<w:pPr") then
          if #target > 0 or item.t ~= "Space" then target:insert(item) end
        end
      end
      if #title > 0 and stringify(label):match("%d") then
        div.content[i] = style("Table Caption", {pandoc.Strong(label)})
        div.content:insert(i + 1, style("Table Caption", {pandoc.Emph(title)}))
        return stringify(label)
      end
    end
  end
end

return function(doc, move, marker, style, pagebreak, warn)
  local objects, items = {}, {}
  local function process(blocks)
    local output = pandoc.Blocks{}
    local previous
    for _, b in ipairs(blocks) do
      local obj = unwrap(b)
      local is_note = b.t == "Div" and b.attributes["custom-style"] == "RACC Nota"
      if obj then
        local label = caption(obj, style)
        if not label then warn("Revisá el título de " .. obj.identifier .. ".") end
        for j, item in ipairs(obj.content) do
          if (item.t == "Plain" or item.t == "Para") and #item.content == 1
              and item.content[1].t == "Image" then
            obj.content[j] = pandoc.Div({item}, {["custom-style"] = "RACC Figura"})
          end
        end
        items[#items + 1] = {object = obj, label = label or obj.identifier,
                             title = label and stringify(obj.content[2]) or ""}
        if move then
          previous = pandoc.Blocks{obj}
          table.insert(objects, previous)
          output:insert(style("RACC Nota", {
            pandoc.LineBreak(),
            pandoc.Str(string.format(marker, label or obj.identifier))
          }))
        else
          previous = output
          output:insert(obj)
        end
      elseif previous and is_note then
        local item = items[#items]
        item.note = (item.note and item.note .. " " or "") .. stringify(b)
        previous:insert(b)
      else
        previous = nil
        -- Una celda puede contener varias salidas y texto entre ellas.
        if b.t == "Div" and (b.classes:includes("cell") or b.classes:includes("cell-output-display")) then
          local before = #items
          b.content = process(b.content)
          if #items > before then previous = move and objects[#objects] or output end
        end
        output:insert(b)
      end
    end
    return output
  end
  doc.blocks = process(doc.blocks)
  -- Dejar juntas la bibliografía y las declaraciones, antes del apéndice.
  for _, group in ipairs(objects) do
    doc.blocks:insert(pagebreak())
    doc.blocks:extend(group)
  end
  return items
end
