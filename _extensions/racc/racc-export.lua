-- Enviar a R únicamente los objetos numerados. Los textos se pasan como datos.
local function table_rows(tbl)
  local rows, headers = {}, 0
  local function add(group, header)
    for _, row in ipairs(group) do
      local cells = {}
      for _, cell in ipairs(row.cells) do
        if cell.col_span ~= 1 or cell.row_span ~= 1 then return false end
        cells[#cells + 1] = pandoc.utils.stringify(cell.contents)
      end
      if #cells ~= #tbl.colspecs then return false end
      rows[#rows + 1] = cells
      if header then headers = headers + 1 end
    end
    return true
  end
  if not add(tbl.head.rows, true) then return end
  for _, body in ipairs(tbl.bodies) do
    if not add(body.head, false) or not add(body.body, false) then return end
  end
  if not add(tbl.foot.rows, false) or #rows == 0 then return end
  return rows, headers
end

return function(items, options, warn)
  local jobs, seen = {}, {}
  for _, item in ipairs(items) do
    local obj = item.object
    local id = obj.identifier
    local is_table = id:match("^tbl%-") ~= nil
    if (is_table and options["exportar-excel"]) or (not is_table and options["exportar-tiff"]) then
      local job = {id=id, label=item.label, title=item.title, note=item.note or ""}
      local found = {}
      obj:walk({
        Table = function(t) if is_table then found[#found + 1] = t end end,
        Image = function(img) if not is_table then found[#found + 1] = img end end
      })
      local reason
      if not id:match("^[%w_%-]+$") or seen[id:lower()] then
        reason = "usá un identificador único con letras sin tilde, números, guiones o guiones bajos."
      elseif #found ~= 1 then
        reason = "se requiere una tabla simple o una sola imagen por identificador."
      elseif is_table then
        job.rows, job.headers = table_rows(found[1])
        if not job.rows then reason = "no se admiten tablas vacías ni celdas combinadas." end
      else
        job.path = found[1].src
      end
      if reason then
        warn("No se exportó "..id..". "..reason)
      else
        jobs[#jobs+1] = job
        seen[id:lower()] = true
      end
    end
  end
  if #jobs == 0 then return end
  local helper = quarto.utils.resolve_path("racc-export.R")
  pandoc.system.with_temporary_directory("racc", function(dir)
    for _, job in ipairs(jobs) do
      if job.path and job.path:match("_files/figure%-docx/.*%.png$") then
        job.preview = pandoc.path.join({dir, job.id..".png"})
      end
    end
    local ok, output = pcall(pandoc.pipe, "Rscript", {"--vanilla", helper},
                             pandoc.json.encode(jobs))
    if not ok then
      warn("No se completó la exportación. Revisá Rscript y los paquetes de R. "..tostring(output))
      return
    end
    for line in output:gmatch("[^\r\n]+") do warn(line) end
    -- Sustituir solo la imagen que Pandoc va a incrustar en Word.
    for _, job in ipairs(jobs) do
      local f = job.preview and io.open(job.preview, "rb")
      if f then
        pandoc.mediabag.insert(job.path, "image/png", f:read("a"))
        f:close()
      end
    end
  end)
end
