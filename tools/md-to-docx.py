#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Convert CASE-STUDY.md to a formatted DOCX without external dependencies."""

from __future__ import annotations

import re
import sys
from pathlib import Path

from docx import Document
from docx.enum.table import WD_ALIGN_VERTICAL, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.opc.constants import RELATIONSHIP_TYPE as RT
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor


NAVY = RGBColor(0x1A, 0x36, 0x5D)
NAVY_DARK = RGBColor(0x12, 0x2A, 0x49)
GOLD = RGBColor(0xB0, 0x8A, 0x5A)
INK = RGBColor(0x2D, 0x37, 0x48)
MUTED = RGBColor(0x56, 0x62, 0x74)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)

HEADER_FILL = "1A365D"
CODE_FILL = "F3F6FA"
ALT_FILL = "F8F9FA"
BORDER = "CBD6E2"

INLINE_RE = re.compile(r"(\*\*.+?\*\*|`[^`]+`|\[[^\]]+\]\([^)]+\))")
IMAGE_RE = re.compile(r"^!\[([^\]]*)\]\(([^)]+)\)$")


def set_run_font(run, name: str = "Arial", size: float | None = None,
                 bold: bool | None = None, color: RGBColor | None = None,
                 italic: bool | None = None) -> None:
    run.font.name = name
    if size is not None:
        run.font.size = Pt(size)
    if bold is not None:
        run.bold = bold
    if italic is not None:
        run.italic = italic
    if color is not None:
        run.font.color.rgb = color
    rpr = run._element.get_or_add_rPr()
    rfonts = rpr.get_or_add_rFonts()
    rfonts.set(qn("w:eastAsia"), name)
    rfonts.set(qn("w:cs"), name)


def add_field(paragraph, instruction: str) -> None:
    run = paragraph.add_run()
    fld_begin = OxmlElement("w:fldChar")
    fld_begin.set(qn("w:fldCharType"), "begin")
    instr = OxmlElement("w:instrText")
    instr.set(qn("xml:space"), "preserve")
    instr.text = f" {instruction} "
    fld_sep = OxmlElement("w:fldChar")
    fld_sep.set(qn("w:fldCharType"), "separate")
    text = OxmlElement("w:t")
    text.text = "1"
    fld_end = OxmlElement("w:fldChar")
    fld_end.set(qn("w:fldCharType"), "end")
    run._r.append(fld_begin)
    run._r.append(instr)
    run._r.append(fld_sep)
    run._r.append(text)
    run._r.append(fld_end)


def add_hyperlink(paragraph, url: str, text: str) -> None:
    part = paragraph.part
    r_id = part.relate_to(url, RT.HYPERLINK, is_external=True)
    hyperlink = OxmlElement("w:hyperlink")
    hyperlink.set(qn("r:id"), r_id)

    new_run = OxmlElement("w:r")
    r_pr = OxmlElement("w:rPr")
    color = OxmlElement("w:color")
    color.set(qn("w:val"), "1A365D")
    r_pr.append(color)
    underline = OxmlElement("w:u")
    underline.set(qn("w:val"), "single")
    r_pr.append(underline)
    new_run.append(r_pr)

    t = OxmlElement("w:t")
    t.set(qn("xml:space"), "preserve")
    t.text = text
    new_run.append(t)
    hyperlink.append(new_run)
    paragraph._p.append(hyperlink)


def add_inline(paragraph, text: str) -> None:
    pos = 0
    for match in INLINE_RE.finditer(text):
        before = text[pos:match.start()]
        if before:
            set_run_font(paragraph.add_run(before))

        token = match.group(0)
        if token.startswith("**") and token.endswith("**"):
            run = paragraph.add_run(token[2:-2])
            set_run_font(run, bold=True)
        elif token.startswith("`") and token.endswith("`"):
            run = paragraph.add_run(token[1:-1])
            set_run_font(run, name="Consolas", size=9.5, color=NAVY_DARK)
        else:
            link_match = re.match(r"\[([^\]]+)\]\(([^)]+)\)", token)
            if link_match:
                label, url = link_match.group(1), link_match.group(2)
                if url.startswith("#"):
                    set_run_font(paragraph.add_run(label))
                else:
                    add_hyperlink(paragraph, url, label)
            else:
                set_run_font(paragraph.add_run(token))

        pos = match.end()

    tail = text[pos:]
    if tail:
        set_run_font(paragraph.add_run(tail))


def set_cell_shading(cell, fill: str) -> None:
    tc_pr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:fill"), fill)
    tc_pr.append(shd)


def set_cell_margins(cell, top: int = 70, start: int = 90,
                     bottom: int = 70, end: int = 90) -> None:
    tc = cell._tc
    tc_pr = tc.get_or_add_tcPr()
    tc_mar = tc_pr.first_child_found_in("w:tcMar")
    if tc_mar is None:
        tc_mar = OxmlElement("w:tcMar")
        tc_pr.append(tc_mar)
    for margin, value in (("top", top), ("start", start),
                          ("bottom", bottom), ("end", end)):
        node = tc_mar.find(qn(f"w:{margin}"))
        if node is None:
            node = OxmlElement(f"w:{margin}")
            tc_mar.append(node)
        node.set(qn("w:w"), str(value))
        node.set(qn("w:type"), "dxa")


def set_repeat_table_header(row) -> None:
    tr_pr = row._tr.get_or_add_trPr()
    tbl_header = OxmlElement("w:tblHeader")
    tbl_header.set(qn("w:val"), "true")
    tr_pr.append(tbl_header)


def set_row_cant_split(row) -> None:
    tr_pr = row._tr.get_or_add_trPr()
    cant_split = OxmlElement("w:cantSplit")
    cant_split.set(qn("w:val"), "true")
    tr_pr.append(cant_split)


def add_bottom_border(paragraph, color: str = BORDER, size: int = 6) -> None:
    p_pr = paragraph._p.get_or_add_pPr()
    p_bdr = p_pr.find(qn("w:pBdr"))
    if p_bdr is None:
        p_bdr = OxmlElement("w:pBdr")
        p_pr.append(p_bdr)
    bottom = OxmlElement("w:bottom")
    bottom.set(qn("w:val"), "single")
    bottom.set(qn("w:sz"), str(size))
    bottom.set(qn("w:space"), "4")
    bottom.set(qn("w:color"), color)
    p_bdr.append(bottom)


def add_left_border(paragraph, color: str = "B08A5A", size: int = 16) -> None:
    p_pr = paragraph._p.get_or_add_pPr()
    p_bdr = p_pr.find(qn("w:pBdr"))
    if p_bdr is None:
        p_bdr = OxmlElement("w:pBdr")
        p_pr.append(p_bdr)
    left = OxmlElement("w:left")
    left.set(qn("w:val"), "single")
    left.set(qn("w:sz"), str(size))
    left.set(qn("w:space"), "10")
    left.set(qn("w:color"), color)
    p_bdr.append(left)


def shade_paragraph(paragraph, fill: str) -> None:
    p_pr = paragraph._p.get_or_add_pPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:fill"), fill)
    p_pr.append(shd)


def add_quote(doc: Document, text: str) -> None:
    p = doc.add_paragraph()
    p.paragraph_format.left_indent = Cm(0.8)
    p.paragraph_format.right_indent = Cm(0.5)
    p.paragraph_format.space_before = Pt(6)
    p.paragraph_format.space_after = Pt(8)
    add_left_border(p)
    add_inline(p, text)
    for run in p.runs:
        run.italic = True
        run.font.color.rgb = MUTED


def add_image(doc: Document, alt: str, raw_path: str, base: Path) -> None:
    """Insert a screenshot when the file exists, otherwise a visible slot."""
    path = (base / raw_path).resolve()
    if path.is_file():
        try:
            paragraph = doc.add_paragraph()
            paragraph.alignment = WD_ALIGN_PARAGRAPH.CENTER
            paragraph.paragraph_format.space_before = Pt(4)
            paragraph.paragraph_format.space_after = Pt(2)
            paragraph.add_run().add_picture(str(path), width=Cm(15.5))
            if alt:
                caption = doc.add_paragraph()
                caption.alignment = WD_ALIGN_PARAGRAPH.CENTER
                caption.paragraph_format.space_after = Pt(8)
                set_run_font(caption.add_run(alt), size=9, italic=True, color=MUTED)
            return
        except Exception as exc:  # noqa: BLE001 - a broken image must not kill conversion
            reason = f"не удалось вставить: {exc}"
    else:
        reason = "файл ещё не добавлен"

    placeholder = doc.add_paragraph()
    placeholder.paragraph_format.left_indent = Cm(0.4)
    placeholder.paragraph_format.right_indent = Cm(0.4)
    placeholder.paragraph_format.space_before = Pt(4)
    placeholder.paragraph_format.space_after = Pt(8)
    shade_paragraph(placeholder, CODE_FILL)
    set_run_font(
        placeholder.add_run(f"[скриншот: {alt or raw_path}] {reason}. Файл: {raw_path}"),
        name="Consolas", size=9, color=NAVY_DARK,
    )


def add_rule(doc: Document) -> None:
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(2)
    p.paragraph_format.space_after = Pt(4)
    add_bottom_border(p)


def add_code_block(doc: Document, lines: list[str]) -> None:
    p = doc.add_paragraph()
    p.paragraph_format.left_indent = Cm(0.4)
    p.paragraph_format.right_indent = Cm(0.4)
    p.paragraph_format.space_before = Pt(4)
    p.paragraph_format.space_after = Pt(8)
    p.paragraph_format.line_spacing = 1.0
    shade_paragraph(p, CODE_FILL)
    for i, line in enumerate(lines):
        if i:
            p.add_run().add_break()
        run = p.add_run(line if line else " ")
        set_run_font(run, name="Consolas", size=8.5, color=NAVY_DARK)


def add_table(doc: Document, rows: list[list[str]]) -> None:
    if not rows:
        return
    cols = max(len(row) for row in rows)
    normalized = [row + [""] * (cols - len(row)) for row in rows]
    table = doc.add_table(rows=len(normalized), cols=cols)
    table.style = "Table Grid"
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = False

    usable_width = Cm(17.0)
    col_width = usable_width / cols

    for r_idx, row in enumerate(normalized):
        row_obj = table.rows[r_idx]
        set_row_cant_split(row_obj)
        for c_idx, value in enumerate(row):
            cell = row_obj.cells[c_idx]
            cell.width = col_width
            cell.vertical_alignment = WD_ALIGN_VERTICAL.CENTER
            set_cell_margins(cell)

            p = cell.paragraphs[0]
            p.paragraph_format.space_before = Pt(1)
            p.paragraph_format.space_after = Pt(1)
            p.paragraph_format.line_spacing = 1.0
            add_inline(p, value)

            if r_idx == 0:
                set_cell_shading(cell, HEADER_FILL)
                for run in p.runs:
                    run.bold = True
                    run.font.color.rgb = WHITE
            elif r_idx % 2 == 0:
                set_cell_shading(cell, ALT_FILL)

    set_repeat_table_header(table.rows[0])
    spacer = doc.add_paragraph()
    spacer.paragraph_format.space_after = Pt(2)


def add_numbered_item(doc: Document, number: str, text: str) -> None:
    p = doc.add_paragraph()
    p.paragraph_format.left_indent = Cm(0.85)
    p.paragraph_format.first_line_indent = Cm(-0.55)
    p.paragraph_format.space_after = Pt(2)
    set_run_font(p.add_run(f"{number}. "), bold=True)
    add_inline(p, text)


def add_bullet(doc: Document, text: str) -> None:
    p = doc.add_paragraph(style="List Bullet")
    p.paragraph_format.left_indent = Cm(0.8)
    p.paragraph_format.first_line_indent = Cm(-0.4)
    p.paragraph_format.space_after = Pt(2)
    add_inline(p, text)


def add_check_item(doc: Document, checked: bool, text: str) -> None:
    p = doc.add_paragraph(style="List Bullet")
    p.paragraph_format.left_indent = Cm(0.8)
    p.paragraph_format.first_line_indent = Cm(-0.4)
    p.paragraph_format.space_after = Pt(2)
    set_run_font(p.add_run("☑ " if checked else "☐ "))
    add_inline(p, text)


def setup_document(doc: Document) -> None:
    section = doc.sections[0]
    section.page_width = Cm(21.0)
    section.page_height = Cm(29.7)
    section.top_margin = Cm(1.8)
    section.bottom_margin = Cm(1.7)
    section.left_margin = Cm(2.0)
    section.right_margin = Cm(2.0)
    section.header_distance = Cm(0.9)
    section.footer_distance = Cm(0.9)
    section.different_first_page_header_footer = True

    styles = doc.styles
    normal = styles["Normal"]
    normal.font.name = "Arial"
    normal.font.size = Pt(10.5)
    normal.font.color.rgb = INK
    normal.paragraph_format.line_spacing = 1.15
    normal.paragraph_format.space_after = Pt(4)
    rpr = normal.element.get_or_add_rPr()
    rfonts = rpr.get_or_add_rFonts()
    rfonts.set(qn("w:eastAsia"), "Arial")
    rfonts.set(qn("w:cs"), "Arial")
    lang = OxmlElement("w:lang")
    lang.set(qn("w:val"), "ru-RU")
    rpr.append(lang)

    for level, size in ((1, 16), (2, 13), (3, 11.5)):
        style = styles[f"Heading {level}"]
        style.font.name = "Arial"
        style.font.size = Pt(size)
        style.font.bold = True
        style.font.color.rgb = NAVY
        style.paragraph_format.space_before = Pt(14 if level == 1 else 10)
        style.paragraph_format.space_after = Pt(6)
        style.paragraph_format.keep_with_next = True
        style.paragraph_format.line_spacing = 1.05

    header = section.header
    hp = header.paragraphs[0]
    hp.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    hr = hp.add_run("Учебный проект • Лендинг семейного юриста")
    set_run_font(hr, size=8, color=MUTED)

    footer = section.footer
    fp = footer.paragraphs[0]
    fp.alignment = WD_ALIGN_PARAGRAPH.CENTER
    set_run_font(fp.add_run("Стр. "), size=8, color=MUTED)
    add_field(fp, "PAGE")
    set_run_font(fp.add_run(" из "), size=8, color=MUTED)
    add_field(fp, "NUMPAGES")


def add_title_page(doc: Document) -> None:
    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_before = Pt(95)
    r = p.add_run("КЕЙС-ДОКУМЕНТ")
    set_run_font(r, size=14, bold=True, color=GOLD)
    r.font.all_caps = True

    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_before = Pt(14)
    p.paragraph_format.space_after = Pt(4)
    r = p.add_run("Учебный лендинг\nсемейного юриста")
    set_run_font(r, size=28, bold=True, color=NAVY)
    r.font.name = "Arial"

    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_after = Pt(22)
    r = p.add_run("Александр Алексеевич Волков")
    set_run_font(r, size=15, color=MUTED)

    line = doc.add_paragraph()
    line.paragraph_format.space_before = Pt(4)
    line.paragraph_format.space_after = Pt(18)
    add_bottom_border(line, color="B08A5A", size=18)

    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_after = Pt(8)
    r = p.add_run("УЧЕБНЫЙ ПРОЕКТ")
    set_run_font(r, size=11, bold=True, color=NAVY)

    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_after = Pt(4)
    r = p.add_run("Все данные, кейсы, цены и контакты вымышлены")
    set_run_font(r, size=10, color=MUTED)
    r.italic = True

    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_before = Pt(40)
    r = p.add_run("20 ноября 2026 г.")
    set_run_font(r, size=10.5, color=INK)

    doc.add_page_break()


def add_toc(doc: Document, headings: list[str]) -> None:
    h = doc.add_paragraph(style="Heading 1")
    add_inline(h, "Содержание")
    for title in headings:
        clean = re.sub(r"\*\*|`", "", title).strip()
        p = doc.add_paragraph()
        p.paragraph_format.left_indent = Cm(0.9)
        p.paragraph_format.first_line_indent = Cm(-0.55)
        p.paragraph_format.space_after = Pt(3)
        set_run_font(p.add_run("• "), bold=True, color=GOLD)
        set_run_font(p.add_run(clean))
    doc.add_page_break()


def heading_text(line: str) -> str:
    return re.sub(r"^#{1,6}\s+", "", line).strip()


def is_table_separator(line: str) -> bool:
    cells = [c.strip() for c in line.strip().strip("|").split("|")]
    return bool(cells) and all(re.fullmatch(r":?-{3,}:?", c) for c in cells if c)


def convert(src: Path, out: Path) -> None:
    text = src.read_text(encoding="utf-8")
    lines = text.splitlines()

    # Collect section headings for a clean table of contents.
    section_headings = [
        heading_text(line)
        for line in lines
        if line.startswith("## ")
        and heading_text(line) not in {"Содержание"}
    ]

    doc = Document()
    setup_document(doc)
    doc.core_properties.title = "Кейс-документ: учебный лендинг семейного юриста"
    doc.core_properties.subject = "Учебный проект, лендинг семейного юриста"
    doc.core_properties.author = "Учебный проект"
    doc.core_properties.comments = "Все данные, кейсы, цены и контакты вымышлены."
    doc.core_properties.keywords = "лендинг, семейный юрист, HTML, CSS, JavaScript, Яндекс-Формы, 152-ФЗ"

    add_title_page(doc)
    add_toc(doc, section_headings)

    in_code = False
    code_lines: list[str] = []
    skip_toc = False
    i = 0

    while i < len(lines):
        line = lines[i]
        stripped = line.strip()

        # Skip the Markdown title and lead quote: they are on the title page.
        if i == 0 and stripped.startswith("# "):
            i += 1
            continue
        if stripped.startswith("> ") and i < 4:
            i += 1
            continue
        if stripped == "---" and i < 5:
            i += 1
            continue

        # Skip the original Markdown table of contents; the DOCX has its own.
        if stripped == "## Содержание":
            skip_toc = True
            i += 1
            continue
        if skip_toc:
            if stripped.startswith("## "):
                skip_toc = False
            else:
                i += 1
                continue

        if stripped.startswith("```"):
            if in_code:
                add_code_block(doc, code_lines)
                code_lines = []
                in_code = False
            else:
                in_code = True
            i += 1
            continue

        if in_code:
            code_lines.append(line)
            i += 1
            continue

        if not stripped:
            i += 1
            continue

        if stripped == "---":
            add_rule(doc)
            i += 1
            continue

        if stripped.startswith(">"):
            quote_lines = []
            while i < len(lines) and lines[i].strip().startswith(">"):
                quote_lines.append(lines[i].strip()[1:].strip())
                i += 1
            add_quote(doc, " ".join(quote_lines))
            continue

        # Tables: header row followed by a separator row.
        if stripped.startswith("|") and i + 1 < len(lines) and is_table_separator(lines[i + 1].strip()):
            table_rows: list[list[str]] = []
            while i < len(lines) and lines[i].strip().startswith("|"):
                row_line = lines[i].strip()
                if not is_table_separator(row_line):
                    cells = [c.strip() for c in row_line.strip("|").split("|")]
                    table_rows.append(cells)
                i += 1
            add_table(doc, table_rows)
            continue

        heading_match = re.match(r"^(#{2,6})\s+(.+)$", stripped)
        if heading_match:
            level = len(heading_match.group(1)) - 1
            title = heading_match.group(2).strip()
            if title.startswith("18. Приложения"):
                doc.add_page_break()
            p = doc.add_paragraph(style=f"Heading {level}")
            add_inline(p, title)
            i += 1
            continue

        # Numbered list items.
        num_match = re.match(r"^(\d+)\.\s+(.+)$", stripped)
        if num_match:
            add_numbered_item(doc, num_match.group(1), num_match.group(2))
            i += 1
            continue

        # Checkbox items.
        check_match = re.match(r"^-\s+\[([ xX])\]\s*(.+)$", stripped)
        if check_match:
            add_check_item(doc, check_match.group(1).lower() == "x", check_match.group(2))
            i += 1
            continue

        # Bullets.
        if stripped.startswith("- "):
            add_bullet(doc, stripped[2:].strip())
            i += 1
            continue

        # Screenshots: embed if present, otherwise keep a visible slot.
        image_match = IMAGE_RE.match(stripped)
        if image_match:
            add_image(doc, image_match.group(1), image_match.group(2), src.parent)
            i += 1
            continue

        # Regular paragraph.
        p = doc.add_paragraph()
        add_inline(p, stripped)
        i += 1

    if in_code and code_lines:
        add_code_block(doc, code_lines)

    doc.save(out)


def main() -> None:
    src = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("CASE-STUDY.md")
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else src.with_suffix(".docx")
    convert(src, out)
    print(f"written: {out}")


if __name__ == "__main__":
    main()
