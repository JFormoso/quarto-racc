# El filtro envía solo la información necesaria para las copias editoriales.
options(encoding = "UTF-8")
aviso <- function(...) cat(paste0(...), "\n", sep = "")
paquete <- function(nombre) {
  if (!requireNamespace(nombre, quietly = TRUE)) {
    stop(sprintf('Falta %s. Ejecutá install.packages("%s") en R.', nombre, nombre))
  }
}

# Para PNG, la resolución física se expresa en píxeles por metro.
resolucion <- function(img, info) {
  if (info$format == "PNG") {
    meta <- magick::image_attributes(img)
    p <- meta$value[meta$property == "png:pHYs"]
    if (!length(p) || !grepl("units=1", p[1], fixed = TRUE)) return(NA_real_)
    xy <- as.numeric(regmatches(p[1], gregexpr("[0-9]+", p[1]))[[1]])
    return(round(min(xy[1:2]) * 0.0254))
  }
  xy <- as.numeric(strsplit(info$density, "x", fixed = TRUE)[[1]])
  if (length(xy) != 2L || any(!is.finite(xy))) return(NA_real_)
  min(xy)
}

figura <- function(x, destino, salida) {
  paquete("magick")
  ruta <- x$path
  if (grepl("^[a-zA-Z]+:|^//", ruta) || !grepl("[.](png|tiff?|jpe?g)$", ruta, ignore.case = TRUE))
    stop("Usá una imagen local PNG, JPEG o TIFF.")
  if (!file.exists(ruta)) ruta <- utils::URLdecode(ruta)
  if (!file.exists(ruta)) stop("No se encontró la imagen local.")
  if (file.exists(salida) && normalizePath(ruta) == normalizePath(salida))
    stop("El original coincide con el destino. Guardá los originales fuera de figuras/tiff/.")
  img <- magick::image_read(ruta)
  info <- magick::image_info(img)
  if (nrow(info) != 1L) stop("Se requiere una sola imagen por archivo.")
  dpi <- resolucion(img, info)
  # Si el PNG generado por R no informa su resolución,
  # calcularla a partir de las dimensiones declaradas en el chunk.
  if (is.na(dpi) && !is.null(x$preview)) {
    fuente <- sub("_files/figure-docx/.*$", ".qmd", ruta)
    
    if (file.exists(fuente) && endsWith(fuente, ".qmd")) {
      lineas <- readLines(fuente, warn = FALSE, encoding = "UTF-8")
      bloques <- split(lineas, cumsum(!grepl("^\\s*#\\|", lineas)))
      
      for (b in bloques) {
        opciones <- trimws(sub("^\\s*#\\|", "", b[-1]))
        if (!paste("label:", x$id) %in% opciones) next
        
        valor <- function(clave) {
          v <- grep(paste0("^", clave, ": *[0-9.]+$"),
                    opciones, value = TRUE)
          as.numeric(sub("^[^:]+:", "", v[1]))
        }
        
        tam <- c(valor("fig-width"), valor("fig-height"))
        
        if (all(is.finite(tam) & tam > 0))
          dpi <- round(min(c(info$width, info$height) / tam))
      }
    }
  }
  if (is.na(dpi) || dpi < 1200)
    stop(sprintf("Resolución %s. Exportá el original a 1200 dpi o más. No se amplió la imagen.",
                 if (is.na(dpi)) "desconocida" else paste(dpi, "dpi")))
  # La copia para Word conserva el tamaño físico y los colores del gráfico.
  if (!is.null(x$preview)) {
    tam <- sprintf("%dx%d!", max(1, round(info$width * 300 / dpi)),
                   max(1, round(info$height * 300 / dpi)))
    magick::image_write(magick::image_resize(img, tam), path = x$preview,
                        format = "png", density = "300x300", depth = 8)
  }
  img <- magick::image_background(img, "white", flatten = TRUE)
  img <- magick::image_strip(magick::image_convert(img, colorspace = "gray", depth = 8, matte = FALSE))
  magick::image_write(img, path = destino, format = "tiff", compression = "lzw",
                      density = "1200x1200", depth = 8)
}

tabla <- function(x, destino) {
  paquete("openxlsx")
  wb <- openxlsx::createWorkbook(creator = "")
  hoja <- "Tabla"
  openxlsx::addWorksheet(wb, hoja, gridLines = FALSE)
  openxlsx::modifyBaseFont(wb, fontSize = 11, fontName = "Arial")
  m <- do.call(rbind, lapply(x$rows, unlist, use.names = FALSE))
  n <- ncol(m)
  anchos <- vapply(seq_len(n), function(j) max(nchar(m[, j], type = "width")), numeric(1))
  anchos <- pmin(48, pmax(14, anchos + 5, 72/n))
  openxlsx::setColWidths(wb, hoja, cols = seq_len(n), widths = anchos)
  estilo <- function(...) openxlsx::createStyle(valign = "center", wrapText = TRUE, ...)
  linea <- function(fila, texto, formato) {
    openxlsx::writeData(wb, hoja, texto, startRow = fila, colNames = FALSE)
    if (n > 1) openxlsx::mergeCells(wb, hoja, cols = seq_len(n), rows = fila)
    openxlsx::addStyle(wb, hoja, formato, rows = fila, cols = seq_len(n), gridExpand = TRUE)
    openxlsx::setRowHeights(wb, hoja, rows = fila,
      heights = max(23, 18 * ceiling(nchar(texto) / (sum(anchos) * .85)) + 5))
  }
  linea(1, x$label, estilo(textDecoration = "bold"))
  linea(2, x$title, estilo(textDecoration = "italic"))
  cabecera <- estilo(textDecoration = "bold", border = c("top", "bottom"), halign = "center")
  cuerpo <- estilo()
  # Pasar a número solo valores decimales simples, sin perder ceros iniciales.
  # El texto que empieza por "=" se escribe literalmente, nunca como fórmula.
  for (i in seq_len(nrow(m))) {
    fila <- 2L + i
    openxlsx::setRowHeights(wb, hoja, rows = fila,
      heights = max(22, 17 * ceiling(nchar(m[i, ]) / (anchos * .84)) + 4))
    for (j in seq_len(n)) {
      v <- m[i, j]
      formato <- if (i <= x$headers) cabecera else cuerpo
      if (i > x$headers && grepl("^-?(0|[1-9][0-9]*)([.][0-9]+)?$", v) &&
          nchar(gsub("[^0-9]", "", v)) <= 15L) {
        if (grepl(".", v, fixed = TRUE)) {
          dec <- nchar(sub(".*[.]", "", v))
          formato <- estilo(numFmt = paste0("0.", strrep("0", dec)))
        }
        v <- as.numeric(v)
      }
      openxlsx::writeData(wb, hoja, v, startCol = j, startRow = fila, colNames = FALSE)
      openxlsx::addStyle(wb, hoja, formato, rows = fila, cols = j)
    }
  }
  openxlsx::addStyle(wb, hoja, openxlsx::createStyle(border = "bottom"),
                     rows = fila, cols = seq_len(n), stack = TRUE, gridExpand = TRUE)
  if (nzchar(x$note)) linea(fila + 1L, x$note, estilo())
  openxlsx::pageSetup(wb, hoja, fitToWidth = 1, fitToHeight = 0, paperSize = 9)
  # Algunas versiones de openxlsx agregan vínculos vacíos a dibujos
  # inexistentes. Estas hojas solo contienen texto y datos.
  rels <- wb$worksheets_rels[[1]]
  wb$worksheets_rels[[1]] <- rels[!grepl("/drawings/", rels, fixed = TRUE)]
  wb$worksheets[[1]]$drawing <- character(0)
  openxlsx::saveWorkbook(wb, destino, overwrite = TRUE)
}

exportar <- function(x) {
  es_tabla <- startsWith(x$id, "tbl-")
  carpeta <- if (es_tabla) "tablas/excel" else "figuras/tiff"
  ext <- if (es_tabla) ".xlsx" else ".tiff"
  salida <- file.path(carpeta, paste0(x$id, ext))
  dir.create(carpeta, recursive = TRUE, showWarnings = FALSE)
  tmp <- tempfile(tmpdir = carpeta, fileext = ext)
  on.exit(unlink(tmp))
  if (es_tabla) tabla(x, tmp) else figura(x, tmp, salida)
  if (!file.copy(tmp, salida, overwrite = TRUE)) stop("No se pudo guardar el archivo. Si está abierto, cerralo.")
  if (!es_tabla && file.size(salida) > 1e6) aviso(salida, " supera 1 MB. Revisá el tamaño antes de enviarlo.")
}

paquete("jsonlite")
entrada <- readLines(file("stdin", encoding = "UTF-8"), warn = FALSE)
objetos <- jsonlite::fromJSON(paste(entrada, collapse = "\n"), simplifyVector = FALSE)
for (x in objetos) {
  tryCatch(exportar(x), error = function(e)
    aviso("No se exportó ", x$id, ". ", conditionMessage(e), " Si existe una copia anterior, no se actualizó."))
}
