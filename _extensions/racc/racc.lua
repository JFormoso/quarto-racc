-- Metadatos, controles y primera página de la RACC.
local floats = dofile(quarto.utils.resolve_path("racc-floats.lua"))
local stringify = pandoc.utils.stringify
local labels = {
  es = {join="y", marker="[Insertar %s aquí]", contact="autor/a de correspondencia",
        email="Correo electrónico", thanks="Agradecimientos", reviewers="Revisores/as sugeridos/as"},
  en = {join="and", marker="[Insert %s here]", contact="corresponding author",
        email="Email", thanks="Acknowledgements", reviewers="Suggested reviewers"},
  pt = {join="e", marker="[Inserir %s aqui]", contact="autor/a para correspondência",
        email="E-mail", thanks="Agradecimentos", reviewers="Pareceristas sugeridos/as"}
}

-- Solo traducir encabezados marcados en el ejemplo, sin alterar títulos propios.
local headings = {
  ["Introducción"] = {en="Introduction", pt="Introdução"},
  ["Método"] = {en="Method", pt="Método"},
  ["Diseño y procedimiento"] = {en="Design and procedure", pt="Delineamento e procedimento"},
  ["Análisis de datos"] = {en="Data analysis", pt="Análise de dados"},
  ["Aspectos éticos"] = {en="Ethical considerations", pt="Aspectos éticos"},
  ["Resultados"] = {en="Results", pt="Resultados"},
  ["Discusión"] = {en="Discussion", pt="Discussão"},
  ["Conflicto de intereses"] = {en="Conflict of interest", pt="Conflito de interesses"},
  ["Referencias"] = {en="References", pt="Referências"},
  ["Disponibilidad de datos"] = {en="Data availability", pt="Disponibilidade de dados"},
  ["Disponibilidad de métodos analíticos"] = {en="Availability of analytical methods", pt="Disponibilidade de métodos analíticos"},
  ["Disponibilidad de materiales"] = {en="Materials availability", pt="Disponibilidade de materiais"}
}

local function warn(message)
  quarto.log.warning("[RACC] " .. message)
end

local function require_option(ok, message)
  assert(ok, "[RACC] " .. message)
end

local function text(value)
  return value and stringify(value):match("^%s*(.-)%s*$") or ""
end

local function list(value)
  if not value then return {} end
  if pandoc.utils.type(value) == "List" then return value end
  return {value}
end

local function settings(meta)
  local r = meta.racc
  if r == nil then r = {} end
  require_option(pandoc.utils.type(r) == "table", "'racc' debe ser un mapa YAML.")
  for key in pairs(r) do
    require_option(key == "documento" or key == "tipo" or key == "tablas-al-final"
                   or key == "exportar-tiff" or key == "exportar-excel",
                   "Opción desconocida en racc: " .. key)
  end
  local mode = r.documento == nil and "manuscrito" or text(r.documento)
  local kind = r.tipo == nil and "empirico" or text(r.tipo)
  for _, key in ipairs({"exportar-tiff", "exportar-excel"}) do
    require_option(r[key] == nil or type(r[key]) == "boolean", key.." admite true o false.")
  end
  local move = r["tablas-al-final"]
  local lang = text(meta.lang or "es"):lower():match("^%a+")
  require_option(labels[lang], "Usá lang: es, en o pt.")
  require_option(mode == "manuscrito" or mode == "caratula" or mode == "revisores",
                 "Documento inválido. Usá manuscrito, caratula o revisores.")
  require_option(kind == "empirico" or kind == "teorico" or kind == "metodologico",
                 "Tipo inválido. Usá empirico, teorico o metodologico.")
  require_option(move == nil or type(move) == "boolean", "tablas-al-final admite true o false.")
  return mode, kind, move ~= false, labels[lang], lang
end

local function style(name, content)
  local blocks = content
  if pandoc.utils.type(content) ~= "Blocks" then
    blocks = {pandoc.Para(pandoc.Inlines(content))}
  end
  return pandoc.Div(blocks, {["custom-style"]=name})
end

local function pagebreak()
  return pandoc.RawBlock("openxml", '<w:p><w:r><w:br w:type="page"/></w:r></w:p>')
end

local function abstract(meta, suffix, heading, kwlabel, word)
  local title, summary = meta["title"..suffix], meta["abstract"..suffix]
  local keys = list(meta["keywords"..suffix])
  local words, keywords = 0, {}
  for _ in text(summary):gmatch("%S+") do words = words + 1 end
  for _, key in ipairs(keys) do
    if text(key) ~= "" then table.insert(keywords, text(key)) end
  end
  if text(title) == "" then warn("Falta title"..suffix..".") end
  if words == 0 then warn("Falta abstract"..suffix..".") end
  if words > 150 then warn(heading..": "..words.." palabras (máximo 150).") end
  if #keywords < 4 or #keywords > 5 then
    warn("keywords"..suffix..": se requieren 4 o 5 palabras clave.")
  end
  local b = pandoc.Blocks{}
  if title and (word or suffix ~= "") then
    b:insert(word and style("RACC Titulo", title) or
      pandoc.Div({pandoc.Para(title)}, {class="subtitle"}))
  end
  if summary then
    b:insert(style("RACC Encabezado Resumen", {pandoc.Strong(heading)}))
    b:insert(style("RACC Resumen", summary))
  end
  if #keywords > 0 then
    local line = pandoc.Inlines{pandoc.Emph(kwlabel), pandoc.Space()}
    line:extend(pandoc.Inlines(table.concat(keywords, ", ")))
    b:insert(style("RACC Palabras clave", line))
  end
  if word then return b end
  return {pandoc.Div(b, {class="racc-abstract", lang=suffix == "" and "es" or "en"})}
end

local function cover(meta, l)
  local b = pandoc.Blocks{}
  for _, key in ipairs({"title", "title-en"}) do
    if meta[key] then b:insert(style("RACC Titulo", meta[key])) else warn("Falta "..key..".") end
  end
  local authors = list(meta["by-author"])
  if #authors == 0 then warn("La carátula no tiene autores.") end
  for _, a in ipairs(authors) do
    local name = text(a.name and (a.name.literal or a.name))
    local line = pandoc.Inlines{pandoc.Strong(name)}
    if a.attributes and text(a.attributes.corresponding) == "true" then
      line:extend(pandoc.Inlines(" ("..l.contact..")"))
    end
    local affiliations = {}
    for _, aff in ipairs(list(a.affiliations)) do
      local parts = {}
      for _, k in ipairs({"name","department","city","region","country"}) do
        if text(aff[k]) ~= "" then table.insert(parts, text(aff[k])) end
      end
      if #parts > 0 then table.insert(affiliations, table.concat(parts, ", ")) end
    end
    if #affiliations == 0 then warn("Falta la filiación o ciudad y país de "..name..".") end
    line:insert(pandoc.LineBreak())
    line:extend(pandoc.Inlines(table.concat(affiliations, "; ")))
    local function link(label, value, prefix)
      if value == "" then warn("Falta "..label.." de "..name..".") return end
      line:insert(pandoc.LineBreak())
      line:extend(pandoc.Inlines(label..": "))
      line:insert(pandoc.Link(value, prefix..value))
    end
    local orcid = text(a.orcid):gsub("^https?://orcid%.org/",""):gsub("/$","")
    link("ORCID", orcid, "https://orcid.org/")
    link(l.email, text(a.email), "mailto:")
    b:insert(style("RACC Caratula", line))
  end
  if meta.financiamiento or meta.agradecimientos then
    b:insert(style("RACC Encabezado Resumen", l.thanks))
    for _, key in ipairs({"financiamiento","agradecimientos"}) do
      if meta[key] then b:insert(style("RACC Nota", meta[key])) end
    end
  end
  return b
end

local function references(doc, kind, l)
  if not (doc.meta.bibliography or doc.meta.references) then return doc end
  -- Si se borró #refs, aprovechar el encabezado estándar antes de llamar a citeproc.
  local position
  for i, block in ipairs(doc.blocks) do
    if block.t == "Div" and block.identifier == "refs" then
      position = nil
      break
    end
    if block.t == "Header" and (text(block) == "Referencias" or text(block) == "References"
        or text(block) == "Referências") then position = i + 1 end
  end
  if position then doc.blocks:insert(position, pandoc.Div({}, {id="refs"})) end
  -- Conservar el orden de citación y contar las entradas finales, incluido nocite.
  doc = pandoc.utils.citeproc(doc)
  local count = 0
  doc = doc:walk({
    Div = function(d)
      if d.classes:includes("csl-entry") then count = count + 1 end
    end,
    Cite = function(c)
      local first = c.citations[1]
      if not first or first.mode ~= "AuthorInText" then return end
      -- Solo en la parte narrativa. El localizador y las citas entre paréntesis se conservan.
      for i, item in ipairs(c.content) do
        if item.t == "Str" and item.text:match("^%(") then break end
        if item.t == "Str" and item.text == "&" then
          c.content[i] = pandoc.Str(l.join)
          return c
        end
      end
    end
  })
  local limit = ({empirico=40, teorico=50})[kind]
  if limit and count > limit then warn(count.." referencias (máximo "..limit..").") end
  return doc
end

-- La segunda columna de la tabla de ejemplo contiene los nombres.
-- Contar nombres distintos, sin asumir que el correo o la institución son obligatorios.
local function check_reviewers(doc)
  local checked, seen, count = false, {}, 0
  doc:walk({Table = function(tbl)
    -- El ejemplo actual tiene cuatro columnas. Antes incluía una quinta para especialidad.
    if checked or (#tbl.colspecs ~= 4 and #tbl.colspecs ~= 5) then return end
    checked = true
    for _, body in ipairs(tbl.bodies) do
      for _, row in ipairs(body.body) do
        local cell = row.cells[2]
        local name = cell and text(cell.contents) or ""
        name = pandoc.text.lower(name:gsub("%s+", " "))
        if name ~= "" and not seen[name] then
          seen[name] = true
          count = count + 1
        end
      end
    end
  end})
  if not checked then
    warn("No se pudo comprobar la tabla de revisores. Verificá que haya al menos 5 personas sin conflictos de interés con ningún autor ni autora.")
  elseif count < 5 then
    warn("Revisores: se encontraron "..count.." nombres distintos en la segunda columna. Se requieren al menos 5 personas sin conflictos de interés con ningún autor ni autora.")
  end
end

function Pandoc(doc)
  local mode, kind, move, l, lang = settings(doc.meta)
  local word = quarto.doc.is_format("docx")
  require_option(word or mode == "manuscrito", "El HTML solo está disponible para el manuscrito.")
  local front = pandoc.Blocks{}
  if mode == "manuscrito" then
    if doc.meta.author or doc.meta["by-author"] or doc.meta.email or doc.meta.orcid then
      warn("Se omiten datos de autoría. Completá caratula.qmd y revisá el texto.")
    end
    local notes = 0
    doc = doc:walk({
      Note = function() notes = notes + 1 end,
      Header = function(h)
        if not h.classes:includes("racc") then return end
        local translated = headings[text(h)]
        if translated and translated[lang] then
          h.content = pandoc.Inlines(translated[lang])
          return h
        end
      end
    })
    if notes > 0 then warn("La RACC no admite notas al pie. Se detectaron "..notes..".") end
    doc = references(doc, kind, l)
    front:extend(abstract(doc.meta, "", "Resumen", "Palabras clave:", word))
    front:extend(abstract(doc.meta, "-en", "Abstract", "Keywords:", word))
    if word then
      front:insert(pagebreak())
      if doc.meta.title then front:insert(style("RACC Titulo", doc.meta.title)) end
      local items = floats(doc, move, l.marker, style, pagebreak, warn)
      local r = doc.meta.racc or {}
      if r["exportar-tiff"] or r["exportar-excel"] then
        local export = dofile(quarto.utils.resolve_path("racc-export.lua"))
        export(items, r, warn)
      end
    end
  elseif mode == "caratula" then
    front = cover(doc.meta, l)
  else
    if doc.meta.title then front:insert(style("RACC Titulo", doc.meta.title)) end
    check_reviewers(doc)
    front:insert(pandoc.Header(1, l.reviewers))
  end
  front:extend(doc.blocks)
  doc.blocks = front
  if word then
    -- Pandoc escribe incluso campos desconocidos en docProps/custom.xml.
    -- Autorizar únicamente el idioma después de consumir todos los metadatos.
    doc.meta = pandoc.Meta{lang=doc.meta.lang}
  else
    -- No publicar las instrucciones comentadas en el código fuente del HTML.
    doc = doc:walk({RawBlock=function(b)
      if b.format == "html" and b.text:match("^%s*<!%-%-.-%-%->%s*$") then return {} end
    end})
    for _, k in ipairs({"author","authors","by-author","by-affiliation","affiliation",
        "affiliations","author-meta","email","orcid","abstract","abstract-en","keywords",
        "keywords-en","date","funding","thanks","financiamiento","agradecimientos"}) do
      doc.meta[k] = nil
    end
  end
  return doc
end
