#!/usr/bin/env python3
"""Génère le dossier juridique DulyAgrivia (Word + PDF) à partir de src/legal/legaldocs.json.
Usage : python3 scripts/build_legal_docs.py [dossier_de_sortie]
La même source JSON alimente les pages juridiques du site (src/legal.tsx) : un seul texte à relire.
"""
import json, os, subprocess, sys
from docx import Document
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_BREAK
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Pt, Cm, RGBColor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'docs', 'juridique')
os.makedirs(OUT, exist_ok=True)
data = json.load(open(os.path.join(ROOT, 'src', 'legal', 'legaldocs.json'), encoding='utf-8'))
GREEN = RGBColor(0x15, 0x80, 0x3D)

doc = Document()
sec = doc.sections[0]
sec.page_width, sec.page_height = Cm(21), Cm(29.7)
sec.left_margin = sec.right_margin = Cm(2.2)
sec.top_margin = sec.bottom_margin = Cm(2.2)
st = doc.styles['Normal']
st.font.name = 'Calibri'
st.font.size = Pt(11)
st.element.rPr.rFonts.set(qn('w:eastAsia'), 'Calibri')
for name, size in (('Heading 1', 18), ('Heading 2', 13), ('Heading 3', 11.5)):
    h = doc.styles[name]
    h.font.name = 'Calibri'
    h.font.size = Pt(size)
    h.font.bold = True
    h.font.color.rgb = GREEN
    h.element.rPr.rFonts.set(qn('w:eastAsia'), 'Calibri')


def page_number_footer():
    p = sec.footer.paragraphs[0]
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r = p.add_run('DulyAgrivia — dossier juridique — projet pour validation — page ')
    r.font.size = Pt(9)
    for tag, txt in (('begin', None), (None, 'PAGE'), ('end', None)):
        run = p.add_run()
        run.font.size = Pt(9)
        if tag:
            f = OxmlElement('w:fldChar')
            f.set(qn('w:fldCharType'), tag)
            run._r.append(f)
        else:
            it = OxmlElement('w:instrText')
            it.set(qn('xml:space'), 'preserve')
            it.text = txt
            run._r.append(it)


def para(text, bold=False, italic=False, size=None, color=None, align=None, space_after=6):
    p = doc.add_paragraph()
    r = p.add_run(text)
    r.bold = bold
    r.italic = italic
    if size:
        r.font.size = Pt(size)
    if color:
        r.font.color.rgb = color
    if align:
        p.alignment = align
    p.paragraph_format.space_after = Pt(space_after)
    return p


def body(text):
    if text.startswith('- '):
        p = doc.add_paragraph(style='List Bullet')
        p.add_run(text[2:])
        p.paragraph_format.space_after = Pt(3)
    else:
        p = doc.add_paragraph(text)
        p.paragraph_format.space_after = Pt(6)
    return p


def page_break():
    doc.add_paragraph().add_run().add_break(WD_BREAK.PAGE)


page_number_footer()

# ---------- Couverture ----------
for _ in range(5):
    doc.add_paragraph()
para('DulyAgrivia', bold=True, size=34, color=GREEN, align=WD_ALIGN_PARAGRAPH.CENTER)
para('Dossier juridique', bold=True, size=24, align=WD_ALIGN_PARAGRAPH.CENTER)
para('Textes à valider avant l\'ouverture publique', size=14, align=WD_ALIGN_PARAGRAPH.CENTER, space_after=30)
para('Version : ' + data['version'], size=11, align=WD_ALIGN_PARAGRAPH.CENTER)
para(data['status'], italic=True, size=11, color=RGBColor(0xB4, 0x23, 0x18), align=WD_ALIGN_PARAGRAPH.CENTER, space_after=20)
para(data['placeholders'], size=10, align=WD_ALIGN_PARAGRAPH.CENTER)
page_break()

# ---------- Sommaire ----------
doc.add_heading('Sommaire', level=1)
ln = data['lawyer_note']
toc = [ln['title']] + [d['title'] for d in data['docs']] + ['Annexe — liste des points à décider et des champs à compléter']
for i, t in enumerate(toc, 1):
    para(f'{i}. {t}', space_after=3)
page_break()

# ---------- Note au juriste ----------
doc.add_heading(ln['title'], level=1)
for t in ln['intro']:
    body(t)
doc.add_heading('Ce que fait la plateforme', level=2)
for t in ln['activites']:
    body('- ' + t)
doc.add_heading('Les trois circuits d\'argent', level=2)
for t in ln['flux']:
    body('- ' + t)
doc.add_heading('Points à valider', level=2)
for pt in ln['points']:
    doc.add_heading(pt['t'], level=3)
    body(pt['q'])
    para('Avis du juriste : ______________________________________________', size=10, color=RGBColor(0x66, 0x66, 0x66))
    para('______________________________________________________________', size=10, color=RGBColor(0x66, 0x66, 0x66))
doc.add_heading('Références relevées', level=2)
for t in ln['sources']:
    body('- ' + t)
page_break()

# ---------- Textes ----------
todo = []
for d in data['docs']:
    doc.add_heading(d['title'], level=1)
    para('Version ' + data['version'] + ' — projet', italic=True, size=9, color=RGBColor(0x66, 0x66, 0x66))
    for s in d['sections']:
        doc.add_heading(s['h'], level=2)
        for t in s['p']:
            body(t)
            if '[À DÉCIDER' in t or '[ÀCOMPLÉTER' in t:
                todo.append((d['title'], s['h'], t))
    page_break()

# ---------- Annexe ----------
doc.add_heading('Annexe — liste des points à décider et des champs à compléter', level=1)
para('Extraits des textes ci-dessus contenant [À DÉCIDER] ou [ÀCOMPLÉTER]. Pour chaque ligne : décision ou valeur retenue.', italic=True)
table = doc.add_table(rows=1, cols=3)
table.style = 'Table Grid'
hdr = table.rows[0].cells
for c, t in zip(hdr, ('Document / article', 'Point (extrait)', 'Décision / valeur')):
    c.text = t
    for r in c.paragraphs[0].runs:
        r.bold = True
for title, h, t in todo:
    row = table.add_row().cells
    row[0].text = f'{title} — {h}'
    import re
    marks = re.findall(r'\[(?:À DÉCIDER|ÀCOMPLÉTER)[^\]]*\]', t)
    row[1].text = ' / '.join(marks) if marks else t[:160]
    row[2].text = ''
for row in table.rows:
    row.cells[0].width = Cm(5.2)
    row.cells[1].width = Cm(7.2)
    row.cells[2].width = Cm(4.2)
    for c in row.cells:
        for p in c.paragraphs:
            for r in p.runs:
                r.font.size = Pt(9)

docx_path = os.path.join(OUT, 'DulyAgrivia_dossier_juridique_pour_validation.docx')
doc.save(docx_path)
print('Word :', docx_path, '— points à décider/compléter :', len(todo))
subprocess.run(['soffice', '--headless', '--convert-to', 'pdf', '--outdir', OUT, docx_path], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
print('PDF  :', os.path.join(OUT, 'DulyAgrivia_dossier_juridique_pour_validation.pdf'))
