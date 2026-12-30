"""Make p2p/src/p7_links_by_area_template.xlsx: the look of part 7's links_by_area.xlsx, with no data."""
import os
from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
PLACE = [('Latitude', 10), ('Longitude', 11), ('Population', 13)]
SHARE = [('Land encumbered', 17), ('People encumbered', 19)]
LINKS = [('Links', 8), ('P2P links (GMF numbers)', 80), ('Study link numbers', 60)]
SHEETS = {'PEAs': [('PEA number', 12), ('PEA', 34)] + PLACE + SHARE + LINKS, 'Urban areas': [('Urban area number', 19), ('Urban area', 46)] + PLACE + SHARE + LINKS,
          'Census tracts': [('Census tract', 15), ('PEA number', 12), ('PEA', 34), ('Urban area number', 19), ('Urban area', 46)] + PLACE + SHARE[:1] + LINKS}
ENDS = [('Study link number', 20), ('GMF number, end A', 19), ('GMF number, end B', 19), ('End A listens at (MHz)', 23), ('End B listens at (MHz)', 23), ('Zone at end A', 30),
        ('Zone at end B', 30), ('PEAs', 8), ('Urban areas', 13), ('Census tracts', 14)]
wb = Workbook(); wb.remove(wb.active)
head = dict(font=Font(bold=True, color='FFFFFF'), fill=PatternFill('solid', fgColor='1F3864'), alignment=Alignment(vertical='center'))
def put(c, v, **k):
    c.value = v
    for a, b in k.items(): setattr(c, a, b)
ws = wb.create_sheet('Read me'); ws.column_dimensions['A'].width = 28; ws.column_dimensions['B'].width = 95
for i in range(1, 22):                                        # the text comes from MATLAB (p7_simple_links_rev1)
    put(ws.cell(i, 1), None, font=Font(bold=True), alignment=Alignment(vertical='top')); put(ws.cell(i, 2), None, alignment=Alignment(wrap_text=True, vertical='top'))
for name, cols in SHEETS.items():
    ws = wb.create_sheet(name); ws.freeze_panes = 'A2'
    for i, (h, w) in enumerate(cols, 1):
        put(ws.cell(1, i), h, **head); d = ws.column_dimensions[ws.cell(1, i).column_letter]; d.width = w
        if h == 'Population': d.number_format = '#,##0'
        if h in ('Latitude', 'Longitude'): d.number_format = '0.0000'
        if h.endswith('encumbered'): d.number_format = '0.0%'
        if h in ('Links', 'PEA number', 'Urban area number') or h.endswith('encumbered'): d.alignment = Alignment(horizontal='center')
        if h in ('PEA number', 'Urban area number', 'Latitude', 'Longitude', 'Links', 'Population') or h.endswith('encumbered'): ws.cell(1, i).alignment = Alignment(horizontal='right' if h in ('Latitude', 'Longitude', 'Population') else 'center', vertical='center')
ws = wb.create_sheet('Links in several areas'); ws.freeze_panes = 'A7'
for row, names in ((1, ['Links over', 'At least one', 'Two or more', 'Most for one link']),
                   (6, ['Study link number', 'GMF numbers', 'PEAs', 'Urban areas', 'Census tracts', 'PEA numbers', 'Urban area numbers', 'Census tract numbers', None])):
    for i, h in enumerate(names, 1):                          # None: formatted, for MATLAB to fill if a list is long
        put(ws.cell(row, i), h, **head)
        if row == 1 and i > 1 or 2 < i < 6: ws.cell(row, i).alignment = Alignment(horizontal='center')
for i, w in enumerate([20, 30, 13, 18, 14, 40, 50, 60, 34], 1):
    d = ws.column_dimensions[ws.cell(1, i).column_letter]; d.width = w
    if 2 < i < 6: d.alignment = Alignment(horizontal='center'); d.number_format = '#,##0'
for r in (2, 3, 4): put(ws.cell(r, 2), None, alignment=Alignment(horizontal='center'), number_format='#,##0')
ws = wb.create_sheet('Links, both ends'); ws.freeze_panes = 'A2'
for i, (h, w) in enumerate(ENDS, 1):
    put(ws.cell(1, i), h, **head); d = ws.column_dimensions[ws.cell(1, i).column_letter]; d.width = w
    if h in ('PEAs', 'Urban areas', 'Census tracts'): d.alignment = Alignment(horizontal='center'); d.number_format = '#,##0'; ws.cell(1, i).alignment = Alignment(horizontal='center')
wb.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'src', 'p7_links_by_area_template.xlsx'))
