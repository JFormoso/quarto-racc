# Quarto journal template para la Revista Argentina de Ciencias del Comportamiento (RACC)

[![DOI](https://zenodo.org/badge/github/1517176196.svg)](https://doi.org/10.5281/zenodo.25769280)
[![Licencia MIT](https://img.shields.io/github/license/JFormoso/quarto-racc?label=licencia)](https://github.com/JFormoso/quarto-racc/blob/main/LICENSE)
[![Pruebas de renderizado](https://github.com/JFormoso/quarto-racc/actions/workflows/tests.yml/badge.svg?branch=main)](https://github.com/JFormoso/quarto-racc/actions/workflows/tests.yml)


Plantilla no oficial de [Quarto](https://quarto.org/) para preparar un artículo para la [Revista Argentina de Ciencias del Comportamiento](https://revistas.unc.edu.ar/index.php/racc/). 


- [Requisitos e instalación](#requisitos-e-instalación)
- [Crear un artículo](#crear-un-artículo)
- [Usar un proyecto existente](#usar-un-proyecto-existente)
- [Adaptar el manuscrito](#adaptar-el-manuscrito)
- [Revisar el envío](#revisar-el-envío)

## Requisitos e instalación

**Para usar el ejemplo completo**, instalá [Quarto 1.4.556 o posterior](https://quarto.org/docs/get-started/) y [R](https://cran.r-project.org/). Después ejecutá este comando una sola vez en la **consola de R**.

```r
install.packages(c("rmarkdown", "magick", "openxlsx"))
```

Al instalar `rmarkdown` también se instalan `knitr` y `jsonlite`. La instalación de R incluye `Rscript`.

**Si ya tenés un manuscrito**, elegí qué instalar según las funciones que vayas a usar.

| Herramienta o paquete | Para qué se usa | Cuándo lo necesitás |
|---|---|---|
| Quarto 1.4.556 o posterior | Generar los documentos en Word o HTML | Siempre |
| R | Ejecutar los análisis y preparar las copias para la editorial | Si el manuscrito incluye código de R o activás alguna exportación |
| `rmarkdown` y `knitr` | Ejecutar los bloques y las expresiones de R en línea | Si el manuscrito incluye código de R |
| `Rscript` y `jsonlite` | Pasar la información de las figuras y tablas de la extensión al script de R | Si activás alguna exportación |
| `magick` | Guardar las figuras en TIFF | Si usás `exportar-tiff: true` |
| `openxlsx` | Guardar las tablas en Excel | Si usás `exportar-excel: true` |

En Linux, si compilás `magick` desde el código fuente, instalá primero las bibliotecas de desarrollo de ImageMagick, por ejemplo `libmagick++-dev` en Ubuntu.

## Crear un artículo

### 1. Descargá la plantilla desde GitHub

Abrí la **terminal** en la carpeta donde guardás tus proyectos. Si usás RStudio, elegí la pestaña **Terminal**. Ejecutá el siguiente comando.

```bash
quarto use template JFormoso/quarto-racc
```

Confirmá la instalación cuando Quarto te lo solicite. Elegí crear una carpeta nueva y escribí un nombre, por ejemplo `mi-articulo`. Quarto usa ese nombre para el archivo principal y conserva los nombres de la carátula y la lista de revisores/as.


### 2. Generá los documentos

Entrá en la carpeta recién creada. Si seguiste el ejemplo, usá estos comandos en la terminal.

```bash
cd mi-articulo
quarto render
```

También podés abrir `quarto-racc.Rproj` en RStudio. Si la terminal ya está en la carpeta que contiene `_quarto.yml`, ejecutá solo `quarto render`.

| Archivo generado | Qué contiene | Dónde se edita |
|---|---|---|
| `mi-articulo.docx` | Manuscrito para revisión anónima | `mi-articulo.qmd` y `references.bib` |
| `caratula.docx` | Autoría, filiaciones, ORCID y datos de contacto | [caratula.qmd](caratula.qmd) |
| `revisores-sugeridos.docx` | Personas propuestas para evaluar el artículo | [revisores.qmd](revisores.qmd) |


## Usar un proyecto existente

Si ya escribiste el artículo en Quarto, abrí la terminal en la carpeta del proyecto e instalá solo la extensión.

```bash
quarto add JFormoso/quarto-racc
```

Este comando agrega los formatos `racc-docx` y `racc-html`. Conservá tu manuscrito y adaptá su encabezado YAML siguiendo el [ejemplo completo](template.qmd). Un encabezado para Word puede quedar así.

```yaml
---
title: "Título del artículo en español"
title-en: "Article title in English"
lang: es
abstract: |
  Escribí aquí el resumen en español.
keywords: [término 1, término 2, término 3, término 4]
abstract-en: |
  Write your abstract in English here.
keywords-en: [term 1, term 2, term 3, term 4]
bibliography: references.bib
format: racc-docx
racc:
  documento: manuscrito
  tipo: empirico
---
```

Ajustá `bibliography` al nombre de tu archivo bibliográfico. Si también querés generar los documentos complementarios, copiá [caratula.qmd](caratula.qmd) y [revisores.qmd](revisores.qmd) al proyecto. Para compartir los títulos, mové `title`, `title-en` y `lang` a tu [\_quarto.yml](_quarto.yml). Si el proyecto ya define una lista de archivos en `project.render`, agregá allí los dos documentos.

## Adaptar el manuscrito

### Títulos, idioma y tipo de artículo

En la plantilla completa, editá los títulos en español e inglés una sola vez en [\_quarto.yml](_quarto.yml). El campo `lang` admite `es`, `en` o `pt`. Al cambiarlo se actualizan los rótulos automáticos y los encabezados del ejemplo marcados con `{.racc}`. Traducí el texto, los títulos de tablas y figuras y los demás contenidos que hayas escrito.

En el archivo principal completá ambos resúmenes, con un máximo de 150 palabras **cada uno**, y entre cuatro y cinco palabras clave por idioma. En `racc.tipo`, elegí la opción que corresponda.

| Valor | Tipo de trabajo | Aviso sobre la bibliografía |
|---|---|---|
| `empirico` | Artículo empírico | Más de 40 referencias |
| `teorico` | Trabajo teórico | Más de 50 referencias |
| `metodologico` | Aporte metodológico | Sin límite automático. Confirmá la categoría de envío con la revista. |

### Citas y referencias

Reemplazá las entradas de [references.bib](references.bib) por las de tu artículo. Podés exportarlas en formato BibTeX desde Zotero o Mendeley. La extensión incluye el estilo APA 7.

| Para escribir | Usá | Resultado en español |
|---|---|---|
| Una cita narrativa | `@list2017` | List y Alexander (2017) |
| Una cita parentética | `[@ato2013]` | (Ato et al., 2013) |

Conservá este bloque donde querés que aparezca la bibliografía, antes de las declaraciones de ciencia abierta.

```markdown
# Referencias {.racc}

::: {#refs}
:::
```

### Tablas, figuras y resultados

El ejemplo incluido por defecto se muestran cuatro formas de incorporar objetos al manuscrito. Para citarlos en el texto, usá `@` seguido de su identificador. Quarto asigna los números según el orden en que aparecen.

| Ejemplo | Cómo se crea | Referencia en el texto |
|---|---|---|
| Tabla de estadísticos descriptivos | Bloque de R con `knitr::kable()` | `@tbl-descriptivos` |
| Gráfico de dispersión | Bloque de R con `plot()` | `@fig-lectura` |
| Tabla de observaciones individuales | Tabla escrita en Markdown | `@tbl-observaciones` |
| Esquema del procedimiento | Imagen guardada en [figuras/](figuras/) | `@fig-procedimiento` |

Al cambiar los datos de R, se recalculan la tabla de descriptivos, el gráfico y los valores escritos con R en línea. **La tabla en Markdown y la imagen externa se actualizan a mano.** Revisá también la interpretación de los resultados y los textos alternativos.

En Word, cada tabla y figura numerada aparece en una hoja aparte al final del manuscrito. En su lugar queda una indicación como «[Insertar Figura 1 aquí]». Para que una nota se traslade junto con su tabla o figura, escribila inmediatamente debajo del objeto.

```markdown
::: {custom-style="RACC Nota"}
*Nota.* Cada punto representa una observación simulada.
:::
```

Para ver los objetos junto al texto mientras escribís, agregá `tablas-al-final: false` al bloque `racc` existente. La opción se aplica tanto a tablas como a figuras. Quitala antes del envío.

```yaml
racc:
  documento: manuscrito
  tipo: empirico
  tablas-al-final: false
```

### Copias para la editorial

Al renderizar el manuscrito en **Word**, la plantilla puede preparar archivos independientes para enviar si la revista los solicita. La guía admite las figuras al final del manuscrito o en archivos individuales (sección 11, p. 6). Las copias no se envían automáticamente.

En el encabezado del manuscrito, editá las dos opciones del bloque `racc`. En el ejemplo están activadas. En documentos existentes, cada opción que se omita tiene el valor `false`.

```yaml
racc:
  documento: manuscrito
  tipo: empirico
  exportar-tiff: true
  exportar-excel: true
```

Podés desactivar una o ambas con `false` mientras escribís. Para preparar el envío, volvé a activarlas y ejecutá `quarto render`. La carátula, la lista de revisores/as y la versión HTML no generan estas copias.

Para que la extensión pueda calcular la resolución cuando el PNG no la indique, definí el ancho (`fig-width`) y el alto (`fig-height`) en el bloque de R de cada figura. Usá valores numéricos en pulgadas, con punto decimal y sin unidades. Escribí la etiqueta sin comillas, como en este ejemplo del manuscrito.

````markdown
```{r}
#| label: fig-lectura
#| fig-cap: "Relación entre tiempo de lectura y aciertos"
#| fig-alt: "Doce puntos con tendencia ascendente entre cinco y trece minutos de lectura."
#| fig-width: 5.2
#| fig-height: 3.2

plot(datos$minutos, datos$aciertos,
     xlab = "Tiempo de lectura (minutos)", ylab = "Aciertos (de 10)")
```
````

En algunos sistemas, como macOS con Quartz, el PNG puede guardarse sin indicar la resolución. En ese caso, la extensión divide las dimensiones en píxeles por las pulgadas declaradas en el bloque y toma el menor de los dos resultados. En el ejemplo, 6240 × 3840 píxeles a 5,2 × 3,2 pulgadas equivalen a 1200 dpi en ambos ejes. Este cálculo se aplica solo a los gráficos generados por R.

**Si falta un TIFF**, revisá los avisos de la terminal. Si aparece «Resolución desconocida», comprobá que el bloque del archivo `.qmd` principal incluya `label`, `fig-width` y `fig-height` con el formato del ejemplo. Si la extensión no puede determinar la resolución o esta es inferior a 1200 dpi, omite esa copia y conserva el gráfico en Word.

**Borradores.** Con `exportar-tiff: false` se omite la exportación y Word recibe el gráfico con su resolución original. Para reducir el tiempo de renderizado y el tamaño del Word, podés agregar `fig-dpi: 300` al nivel de `format` en el encabezado. Quitá esa línea antes de volver a activar la exportación.

**Si venís de la versión 0.5.0**, actualizá la extensión, eliminá el bloque `configurar-tiff` y quitá `#| fig-dpi: 300` de los gráficos que quieras exportar. Conservá las opciones `exportar-tiff` y `exportar-excel` del encabezado.

**Imágenes externas.** Usá una imagen local PNG, JPEG o TIFF por figura, con resolución de origen de al menos 1200 dpi. Si la resolución informada es insuficiente o no se puede determinar, el filtro avisa y omite esa copia. Volvé a exportar la imagen desde su fuente original. Cambiar solo el valor de dpi no agrega detalle. Las copias TIFF se guardan en escala de grises, con fondo blanco y compresión LZW. Si superan 1 MB, aparece una advertencia. Revisá el contraste, el tamaño final y la legibilidad.

**Tablas.** Se exporta un libro editable por tabla simple, incluidas las tablas Markdown y las generadas con `knitr::kable()` en formato `pipe`. Se conservan el rótulo, el título, los valores presentados y la nota de estilo `RACC Nota`. Los números se exportan con la precisión mostrada. Las celdas combinadas, las imágenes de tablas y los objetos complejos requieren preparación manual.

**Antes de adjuntar las copias**, verificá los avisos de la terminal y los archivos generados. Si una exportación falla, el Word puede haberse generado de todos modos. Cada renderizado reemplaza las copias con el mismo nombre. Si eliminás o renombrás un objeto, o si su exportación falla, puede quedar una copia anterior. Mantené tus originales fuera de las carpetas de exportación. El repositorio excluye ambas carpetas mediante `.gitignore`.

### Ciencia abierta y conflictos de intereses

Después de las referencias, completá las secciones **Disponibilidad de datos**, **Disponibilidad de métodos analíticos** (incluye software y código) y **Disponibilidad de materiales**. Debajo de cada una hay cinco modelos comentados, basados en los apartados 8 a 10 de la guía de la revista.

En cada sección, reemplazá el párrafo visible por el modelo que corresponda, sin copiar las marcas del comentario. Completá los campos entre corchetes. Si hay restricciones de acceso, explicá los motivos. Citá los datos, el código y los materiales utilizados en el texto y en las referencias, preferentemente con DOI.

Revisá también la declaración de conflicto de intereses y los aspectos éticos. Los textos del ejemplo deben adaptarse a cada investigación.

## Completar la carátula y la lista de revisores/as

En [caratula.qmd](caratula.qmd), agregá una entrada por cada autor/a. Indicá nombre, ORCID, correo y filiaciones. Usá `corresponding: true` para identificar a la persona de contacto. Adaptá o eliminá el financiamiento y los agradecimientos de ejemplo.

Podés escribir las instituciones dentro de cada autor/a o definirlas una sola vez mediante `id` y vincularlas con `ref`. Para esta segunda opción, reemplazá el bloque `author` del ejemplo por los dos bloques siguientes. Conservá el resto del encabezado.

```yaml
affiliations:
  - id: universidad
    name: Universidad de ejemplo
    city: Ciudad
    country: País
  - id: instituto
    name: Instituto de ejemplo
    city: Ciudad
    country: País

author:
  - name: Nombre Apellido
    orcid: "0000-0000-0000-0000"
    email: autor1@example.org
    corresponding: true
    affiliations:
      - ref: universidad
      - ref: instituto
  - name: Otro Apellido
    orcid: "0000-0000-0000-0000"
    email: autor2@example.org
    affiliations:
      - ref: instituto
```

En [revisores.qmd](revisores.qmd), completá una fila por persona. Conservá los nombres en la segunda columna. La plantilla avisa si encuentra menos de cinco nombres distintos. Verificá que ninguna de las personas propuestas tenga conflictos de interés con quienes firman el artículo.

## Generar una versión HTML

Para leer el manuscrito en el navegador con las figuras junto al texto, ejecutá en la terminal el siguiente comando. Ajustá el nombre del archivo si corresponde.

```bash
quarto render mi-articulo.qmd --to racc-html
```

El HTML es opcional. La carátula y la lista de revisores/as se generan únicamente en Word.

## Revisar el envío

Consultá la [Guía para Autores/as](https://drive.google.com/file/d/1inTCveyXIQzhrsPEOglAVoBJm8dSZcAC/view) y los [requisitos de envío de la RACC](https://revistas.unc.edu.ar/index.php/racc/about/submissions) antes de presentar el artículo.

- [ ] Confirmá que el artículo sea inédito y que no esté en evaluación en otro medio.
- [ ] Cargá en la plataforma el nombre, las filiaciones separadas por punto y coma, el ORCID y el correo de cada autor/a.
- [ ] Reemplazá los ejemplos, revisá los avisos de Quarto y comprobá que estén completas las declaraciones de ciencia abierta, ética y conflictos de intereses.
- [ ] Comprobá el anonimato del manuscrito y de los archivos complementarios. Revisá las propiedades de Word, los comentarios, los cambios registrados, las autocitas y los enlaces a repositorios. La extensión omite metadatos de autoría al generar el Word, pero no puede detectar todos los datos identificatorios.
- [ ] Revisá el formato A4, Arial 11, interlineado simple, ambos resúmenes en una página y la extensión del artículo. La guía indica hasta 20 páginas en total para trabajos empíricos y 30 páginas de texto para revisiones teóricas o metodológicas.
- [ ] Verificá que las tablas y figuras estén en blanco y negro y que cada una quepa en una hoja. Si enviás figuras individuales, la revista prefiere TIFF a 1200 dpi y recomienda no superar 1 MB por archivo. Si adjuntás libros de Excel, inspeccioná también sus propiedades y comprobá el anonimato.
- [ ] Adjuntá por separado el manuscrito anonimizado, la carátula y la lista de al menos cinco revisores/as.
- [ ] Completá los [formularios oficiales](https://drive.google.com/drive/folders/1eo46aKKDFMr4DJtnVpqRolB0IXxw5OAv?usp=sharing) y adjuntá dos PDF independientes, uno de originalidad y otro de cesión de derechos.

Mantené los archivos con datos personales fuera de los repositorios públicos, incluidas las fuentes de la carátula y de la lista de revisores/as.

## Contribuir

Si detectás un problema o tenés una sugerencia para mejorar este template, [abrí un issue](https://github.com/JFormoso/quarto-racc/issues) con la versión de Quarto (`quarto --version`), el sistema operativo y un ejemplo mínimo sin datos personales.

Para probar cambios en la extensión, ejecutá `python3 .github/test_render.py` desde la raíz del repositorio. Las pruebas usan Python 3 estándar, Quarto, R, `rmarkdown`, `knitr`, `magick` y `openxlsx`. GitHub Actions las ejecuta con la versión mínima de Quarto y la versión estable más reciente.

## Licencias

El código se distribuye bajo la [licencia MIT](LICENSE). Podés citar este template como:

Formoso, J. (2026). quarto-racc: Plantilla de Quarto para la Revista Argentina de Ciencias del Comportamiento (Versión 1.0.0) [Software]. Zenodo. https://doi.org/10.5281/zenodo.25769280

El [estilo APA 7](https://www.zotero.org/styles/apa), de Brenton M. Wiernik y Andrew Dunning, conserva su licencia [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/).
