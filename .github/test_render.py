"""Pruebas de integración con Quarto, R, knitr, rmarkdown y Python estándar."""
import os
import re
from pathlib import Path
import shutil
import struct
import zlib
import subprocess
import tempfile
import unittest
import xml.etree.ElementTree as ET
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
QUARTO = os.environ.get("QUARTO", "quarto")


def word(path):
    with ZipFile(path) as z:
        xml = z.read("word/document.xml")
    root = ET.fromstring(xml)
    lines = ["".join(t.text or "" for t in p.findall(".//{*}t"))
             for p in root.findall(".//{*}p")]
    return "\n".join(lines).replace("\xa0", " "), xml.decode()


class Render(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.d = Path(temp.name) / "ejemplo"
        shutil.copytree(ROOT, self.d, ignore=shutil.ignore_patterns(
            ".quarto", ".git", ".github", "*.html", "*_files", "*_cache",
            ".Rproj.user", ".Rhistory", ".RData", ".Renviron", ".DS_Store"))
        for f in self.d.glob("*.docx"):
            f.unlink()
        self.doc = self.d / "template.docx"
        self.tiff = self.d / "figuras" / "tiff"
        self.excel = self.d / "tablas" / "excel"
        for folder in (self.tiff, self.excel):
            if folder.exists():
                shutil.rmtree(folder)  # Solo en la copia temporal.
        # Los casos de formato no necesitan repetir la exportación a 1200 dpi.
        if self._testMethodName not in ("test_project", "test_html", "test_use_template"):
            self.edit("exportar-tiff: true", "exportar-tiff: false")
            self.edit("exportar-excel: true", "exportar-excel: false")

            if self._testMethodName not in ("test_low_dpi", "test_r_dpi_override"):
                self.edit("format: racc-docx", "fig-dpi: 150\nformat: racc-docx")

    def edit(self, before, after, name="template.qmd"):
        path = self.d / name
        src = path.read_text(encoding="utf8")
        self.assertIn(before, src)
        path.write_text(src.replace(before, after, 1), encoding="utf8")

    def render(self, *args, fail=False):
        r = subprocess.run([QUARTO, "render", *args], cwd=self.d,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                           encoding="utf8", errors="replace")
        self.assertEqual(r.returncode != 0, fail, r.stdout)
        return r.stdout

    def check_copies(self, folder):
        figures = folder / "figuras" / "tiff"
        tables = folder / "tablas" / "excel"
        expected = {"fig-lectura": (6240, 3840), "fig-procedimiento": (6614, 992)}
        self.assertEqual({p.stem for p in figures.glob("*.tiff")}, set(expected))
        for name, dims in expected.items():
            data = (figures / (name + ".tiff")).read_bytes()
            self.assertLessEqual(len(data), 1000000)
            # Leer dimensiones, compresión y resolución en el directorio TIFF.
            order = {b"II": "<", b"MM": ">"}[data[:2]]
            get = lambda fmt, pos: struct.unpack_from(order + fmt, data, pos)[0]
            offset = get("I", 4)
            tags = {}
            for k in range(get("H", offset)):
                pos = offset + 2 + k * 12
                tag, kind = get("H", pos), get("H", pos+2)
                n = get("H" if kind == 3 else "I", pos+8)
                if tag in (282, 283):
                    n = get("I", n) / get("I", n+4)
                tags[tag] = n
            self.assertEqual((tags[256], tags[257]), dims)
            self.assertEqual((tags[259], tags[282], tags[283], tags[296]), (5, 1200, 1200, 2))
        # Los metadatos de resolución por sí solos no detectan una figura vacía.
        subprocess.run(["Rscript", "--vanilla", "-e", """
            for (f in list.files("figuras/tiff", full.names = TRUE)) {
              img <- magick::image_read(f)
              mini <- magick::image_resize(img, "400x400")
              valores <- as.integer(magick::image_data(mini, "gray"))
              stopifnot(mean(valores) > 170, min(valores) < 150, max(valores) > 245)
            }
        """], cwd=folder, check=True)
        self.assertEqual({p.stem for p in tables.glob("*.xlsx")},
                         {"tbl-descriptivos", "tbl-observaciones"})
        for table, key, value in [("tbl-descriptivos", "B4", 8.75),
                                  ("tbl-observaciones", "C15", 9)]:
            with ZipFile(tables / (table + ".xlsx")) as z:
                core = ET.fromstring(z.read("docProps/core.xml"))
                for field in ("creator", "lastModifiedBy"):
                    self.assertFalse(core.findtext("{*}" + field))
                sheet = ET.fromstring(z.read("xl/worksheets/sheet1.xml"))
                self.assertEqual(float(sheet.findtext(f".//{{*}}c[@r='{key}']/{{*}}v")), value)
                self.assertIsNone(sheet.find(".//{*}f"))
                self.assertIn(b"Nota.", z.read("xl/sharedStrings.xml"))
                self.assertNotIn(b"/drawings/", z.read("xl/worksheets/_rels/sheet1.xml.rels"))

    def test_project(self):
        self.render()
        self.check_copies(self.d)
        with ZipFile(self.doc) as z:
            sizes = [struct.unpack(">II", z.read(n)[16:24]) for n in z.namelist()
                     if n.startswith("word/media/") and n.endswith(".png")]
        self.assertIn((1560, 960), sizes)
        self.assertNotIn((6240, 3840), sizes)
        self.assertEqual({p.name for p in self.d.glob("*.docx")},
                         {"caratula.docx", "revisores-sugeridos.docx", "template.docx"})
        self.assertFalse(list(self.d.glob("*.pdf")) + list(self.d.glob("*.html")))
        body, xml = word(self.doc)
        self.assertIn("List y Alexander (2017)", body)
        self.assertIn("(Ato et al., 2013)", body)
        self.assertIn("r(10) = .69", body)
        self.assertNotIn("knitr::kable", body)
        self.assertEqual(xml.count('w:type="page"'), 5)
        root = ET.fromstring(xml)
        tables = root.findall(".//{*}tbl")
        self.assertEqual([len(t.findall("./{*}tr")) for t in tables], [3, 13])
        self.assertEqual(len(root.findall(".//{*}drawing")), 2)
        # Las cuatro marcas comienzan con un salto de línea, las notas no.
        markers = []
        for para in root.findall(".//{*}p"):
            txt = "".join(t.text or "" for t in para.findall(".//{*}t")).replace("\xa0", " ")
            if txt.startswith("[Insertar"):
                markers.append(txt)
                self.assertEqual(len(para.findall(".//{*}br")), 1)
            elif txt.startswith("Nota."):
                self.assertIsNone(para.find(".//{*}br"))
        labels = ["Tabla 1", "Figura 1", "Tabla 2", "Figura 2"]
        self.assertEqual(markers, [f"[Insertar {label} aquí]" for label in labels])
        notes = ["Nota. N = 12", "Nota. Cada punto", "Nota. Los datos", "Nota. El tiempo"]
        pos = body.index("Disponibilidad de materiales")
        for label, note in zip(labels, notes):
            pos = body.index("\n" + label + "\n", pos)
            pos = body.index(note, pos)
        self.assertEqual(xml.count('w:val="TableCaption"'), 8)
        self.assertIn("[Insertar Tabla 1 aquí]", body)
        self.assertIn("[Insertar Figura 1 aquí]", body)
        self.assertLess(body.index("Ato, M."), body.index("\nTabla 1\n"))
        self.assertLess(body.index("Nota. N = 12"), body.index("\nFigura 1\n"))
        self.assertLess(body.index("List, A."), body.index("Disponibilidad de datos"))
        self.assertLess(body.index("Disponibilidad de datos"), body.index("Disponibilidad de métodos analíticos"))
        self.assertLess(body.index("Disponibilidad de métodos analíticos"), body.index("Disponibilidad de materiales"))
        self.assertIn("fue publicado en el propio artículo.", body)
        self.assertNotIn("está disponible mediante solicitud", body)
        self.assertNotIn("motivo de la restricción", xml)
        self.assertIn("autor1@example.org", word(self.d / "caratula.docx")[0])

    def test_html(self):
        self.render("template.qmd", "--to", "racc-html")
        self.assertFalse(self.tiff.exists() or self.excel.exists())
        html = (self.d / "template.html").read_text(encoding="utf8")
        self.assertFalse("está disponible mediante solicitud" in html)
        for key in ("tbl-descriptivos", "tbl-observaciones", "fig-lectura", "fig-procedimiento"):
            self.assertTrue(f'id="{key}"' in html, key)
        self.assertGreaterEqual(html.count("data:image/png"), 2)
        self.assertNotIn("motivo de la restricción", html)
        self.assertIn("data:image/png", html)
        self.assertIn("List y Alexander", html)
        self.assertNotIn("[Insertar", html)
        self.assertNotIn("Para una revisión, describí", html)
        self.assertIn("Reading time and multiple-text comprehension", html)

    def test_identity(self):
        self.edit("abstract: |", """author: TestPrivadoNombre
email: TestPrivadoEmail
orcid: TestPrivadoOrcid
affiliation: TestPrivadoUniversidad
agradecimientos: TestPrivadoGracias
financiamiento: TestPrivadoBeca
otro: TestPrivadoExtra
abstract: |""")
        self.render("template.qmd")
        with ZipFile(self.doc) as z:
            for name in z.namelist():
                self.assertFalse(b"TestPrivado" in z.read(name), name)

    def test_invalid_mode(self):
        self.edit("documento: manuscrito", "documento: manuscrit")
        self.assertIn("[RACC]", self.render("template.qmd", fail=True))
        self.assertFalse(self.doc.exists())

    def test_nocite(self):
        self.edit("bibliography:", 'nocite: "@*"\nbibliography:')
        with (self.d / "references.bib").open("a", encoding="utf8") as bib:
            for i in range(41):
                bib.write(f"\n@book{{a{i},author={{Autor{i}, A.}},title={{Test}},year={{2020}}}}\n")
        self.assertIn("43 referencias", self.render("template.qmd"))
        self.edit("tipo: empirico", "tipo: metodologico")
        self.assertNotIn("máximo 40", self.render("template.qmd"))

    def test_languages(self):
        for code, tag, conj in [("en", "Insert Table 1 here", "and"),
                                ("pt", "Inserir Tabela 1 aqui", "e")]:
            self.edit("lang: es", "lang: " + code, "_quarto.yml")
            self.render("template.qmd")
            body, _ = word(self.doc)
            self.assertIn(tag, body)
            self.assertIn("Introduction" if code == "en" else "Introdução", body)
            self.assertIn("List " + conj + " Alexander", body)
            self.edit("lang: " + code, "lang: es", "_quarto.yml")

    def test_extension_only(self):
        (self.d / "_quarto.yml").unlink()
        self.edit("abstract: |", "title: Ejemplo\ntitle-en: Example\nabstract: |")
        self.edit("::: {#refs}\n:::", "")
        self.render("template.qmd")
        body, xml = word(self.doc)
        self.assertEqual(xml.count('w:val="TableCaption"'), 8)
        self.assertLess(body.index("Ato, M."), body.index("Disponibilidad de datos"))

    def test_multiple_figures(self):
        self.edit("# Resultados {.racc}", """# Resultados {.racc}

::: {.cell}
::: {.cell-output-display}
![Primera](figuras/procedimiento.png){#fig-primera}
:::

::: {.cell-output-display}
![Segunda](figuras/procedimiento.png){#fig-segunda}
:::
:::
""")
        self.render("template.qmd")
        body, xml = word(self.doc)
        self.assertEqual(xml.count('w:type="page"'), 7)
        for number in (1, 2, 3, 4):
            self.assertIn(f"[Insertar Figura {number} aquí]", body)

    def test_control_messages(self):
        self.edit("abstract: |", "abstract: |\n  " + "palabra " * 151)
        self.edit("keywords-en:", "keywords-en: [a, b, c]\n#")
        self.edit("# Resultados {.racc}", "# Resultados {.racc}\n\nTexto^[Nota de prueba].")
        log = self.render("template.qmd")
        for part in ["máximo 150", "keywords-en", "notas al pie"]:
            self.assertIn(part, log)
        self.assertTrue(self.doc.exists())

    def test_inline(self):
        self.edit("tipo: empirico", "tablas-al-final: false")
        self.render("template.qmd")
        body, xml = word(self.doc)
        self.assertNotIn("[Insertar", body)
        self.assertEqual(xml.count('w:type="page"'), 1)
        self.assertLess(body.index("\nTabla 1\n"), body.index("Discusión"))

    def test_reviewers(self):
        self.assertIn("0 nombres distintos", self.render("revisores.qmd"))
        path = self.d / "revisores.qmd"
        src = path.read_text(encoding="utf8")
        for i, name in enumerate(["Ana López", "B", "C", "D", "ana  lópez"], 1):
            src, changed = re.subn(rf"(?m)^(\| *{i} *\|) *\|", rf"\g<1> {name} |", src)
            self.assertEqual(changed, 1)
        path.write_text(src, encoding="utf8")
        self.assertIn("4 nombres distintos", self.render("revisores.qmd"))
        self.edit("ana  lópez", "Elena Mora", "revisores.qmd")
        self.assertNotIn("[RACC]", self.render("revisores.qmd"))
        self.assertIn("Elena Mora", word(self.d / "revisores-sugeridos.docx")[0])
        self.render("template.qmd")
        self.assertNotIn("Elena Mora", word(self.doc)[0])

    def test_affiliations(self):
        # Usar una carátula mínima en la copia temporal. Las afiliaciones
        # también se pueden declarar directamente dentro de cada autor.
        (self.d / "caratula.qmd").write_text("""---
author:
  - name: Ana Pérez
    email: ana@example.org
    orcid: "0000-0000-0000-0000"
    affiliations:
      - name: Universidad
        city: Ciudad
        country: País
      - name: Otra universidad
racc:
  documento: caratula
format: racc-docx
---
""", encoding="utf8")
        self.render("caratula.qmd")
        body, _ = word(self.d / "caratula.docx")
        self.assertIn("Universidad, Ciudad, País; Otra universidad", body)

    def test_shared_affiliations(self):
        # Definir las instituciones una sola vez. El orden de los id difiere
        # del de las referencias para verificar que se respete cada ref.
        (self.d / "caratula.qmd").write_text("""---
author:
  - name: Ana Pérez
    email: ana@example.org
    orcid: "0000-0000-0000-0000"
    affiliations:
      - ref: conicet
      - ref: ejemplo1
  - name: Luis Gómez
    email: luis@example.org
    orcid: "0000-0000-0000-0001"
    affiliations:
      - ref: conicet
      - ref: ejemplo2
affiliations:
  - id: ejemplo1
    name: Universidad del Sur
  - id: ejemplo2
    name: Instituto del Norte
  - id: conicet
    name: CONICET
    country: Argentina
racc:
  documento: caratula
format: racc-docx
---
""", encoding="utf8")
        self.render("caratula.qmd")
        body, _ = word(self.d / "caratula.docx")
        self.assertEqual(body.count("CONICET, Argentina; "), 2)
        for nombre, propia, ajena in [
            ("Ana Pérez", "Universidad del Sur", "Instituto del Norte"),
            ("Luis Gómez", "Instituto del Norte", "Universidad del Sur"),
        ]:
            with self.subTest(autor=nombre):
                lineas = [linea for linea in body.splitlines() if nombre in linea]
                self.assertEqual(len(lineas), 1, body)
                self.assertIn("CONICET, Argentina; " + propia, lineas[0])
                self.assertNotIn(ajena, lineas[0])

    def test_r_calculations(self):
        self.edit("minutos = c(5, 6", "minutos = c(8, 6")
        self.render("template.qmd")
        body, _ = word(self.doc)
        self.assertIn("9.00 minutos", body)
        self.assertNotIn("8.75", body)

    def test_use_template(self):
        # Probar una instalación limpia sin descargar nada de GitHub.
        source = self.d
        self.d = source.parent / "mi-articulo"
        self.d.mkdir()
        subprocess.run([QUARTO, "use", "template", "../ejemplo", "--no-prompt"],
                       cwd=self.d, check=True, stdout=subprocess.PIPE)
        for name in ["mi-articulo.qmd", "_quarto.yml", "figuras/procedimiento.png",
                     "caratula.qmd", "revisores.qmd", "references.bib",
                     "_extensions/racc/racc-reference.docx"]:
            self.assertTrue((self.d / name).is_file(), name)
        self.render()
        self.check_copies(self.d)
        self.assertEqual({p.name for p in self.d.glob("*.docx")},
                         {"mi-articulo.docx", "caratula.docx", "revisores-sugeridos.docx"})

    def test_add(self):
        # Manuscrito independiente, sin plantilla ni bloque de configuración.
        self.d = self.d.parent / "articulo"
        self.d.mkdir()
        subprocess.run([QUARTO, "add", "../ejemplo", "--no-prompt"],
                       cwd=self.d, check=True, stdout=subprocess.PIPE)
        (self.d / "articulo.qmd").write_text("""---
title: Prueba
title-en: Test
format: racc-docx
racc:
  documento: manuscrito
  exportar-tiff: true
---

La @fig-prueba muestra cuatro puntos.

```{r}
#| label: fig-prueba
#| fig-cap: "Ejemplo"
#| fig-width: 3
#| fig-height: 2
plot(1:4)
```
""", encoding="utf8")
        out = self.render("articulo.qmd")
        self.assertTrue((self.d / "figuras/tiff/fig-prueba.tiff").is_file(), out)
        self.assertIn("[Insertar Figura 1 aquí]", word(self.d / "articulo.docx")[0])

    def test_r_dpi_override(self):
        self.edit("exportar-tiff: false", "exportar-tiff: true")
        self.edit("#| label: fig-lectura", "#| label: fig-lectura\n#| fig-dpi: 300")
        self.assertIn("300 dpi", self.render("template.qmd"))
        self.assertFalse((self.tiff / "fig-lectura.tiff").exists())
        self.assertTrue((self.tiff / "fig-procedimiento.tiff").is_file())

    def test_excel_only(self):
        self.edit("exportar-excel: false", "exportar-excel: true")
        self.edit("tipo: empirico", "tablas-al-final: false")
        self.render("template.qmd")
        self.assertEqual(len(list(self.excel.glob("*.xlsx"))), 2)
        self.assertFalse(self.tiff.exists())
        self.assertNotIn("[Insertar", word(self.doc)[0])

    def test_low_dpi(self):
        self.edit("exportar-tiff: false", "exportar-tiff: true")
        path = self.d / "figuras" / "procedimiento.png"
        png = path.read_bytes()
        at = png.index(b"pHYs")
        chunk = b"pHYs" + struct.pack(">IIB", 11811, 11811, 1)
        path.write_bytes(png[:at] + chunk + struct.pack(">I", zlib.crc32(chunk)) + png[at+17:])
        self.assertIn("300 dpi", self.render("template.qmd"))
        self.assertFalse((self.tiff / "fig-procedimiento.tiff").exists())
        self.assertTrue((self.tiff / "fig-lectura.tiff").is_file())
        self.assertFalse(self.excel.exists())
        self.assertTrue(self.doc.is_file())

    def test_no_exports(self):
        self.edit("  exportar-excel: false", "")
        self.edit("  exportar-tiff: false", "")
        self.render("template.qmd")
        self.assertTrue(self.doc.is_file())
        self.assertFalse(self.tiff.exists() or self.excel.exists())

    def test_invalid_export_option(self):
        self.edit("exportar-tiff: false", 'exportar-tiff: "true"')
        self.assertIn("exportar-tiff admite", self.render("template.qmd", fail=True))

    def test_cover(self):
        self.edit('orcid: "0000', 'orcid: "https://orcid.org/0000', "caratula.qmd")
        self.render("caratula.qmd")
        with ZipFile(self.d / "caratula.docx") as z:
            rels = z.read("word/_rels/document.xml.rels")
            self.assertIn(b"https://orcid.org/0000-", rels)
            self.assertNotIn(b"orcid.org/https", rels)


if __name__ == "__main__":
    unittest.main(verbosity=2)
