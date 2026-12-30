"""Make p2p/src/p7_links_by_area_template.xlsx: the look of part 7's links_by_area.xlsx, with no data."""
import os
from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
REST = [('Latitude', 10), ('Longitude', 11), ('Population', 13), ('Links', 8), ('P2P links (GMF numbers)', 80), ('Study link numbers', 60)]
SHEETS = {'PEAs': [('PEA number', 12), ('PEA', 34)] + REST, 'Urban areas': [('Urban area number', 19), ('Urban area', 46)] + REST,
          'Census tracts': [('Census tract', 15), ('PEA number', 12), ('PEA', 34), ('Urban area number', 19), ('Urban area', 46)] + REST}
README = [('DRAFT//PRE-DECISIONAL. This file has GMF numbers, so keep it private.', ''),
          ('Links', "How many point-to-point links have a protection zone over the area. 0 means none."),
          ('P2P links (GMF numbers)', "Those links. Each one is A / B: the GMF number at each end. A semicolon separates the links. A link over several areas is in the row of each, so don't add up the Links column."),
          ('(2 links)', 'Two links have the same GMF numbers. They count as two in the Links column.'),
          ('Study link numbers', "The same links, by their number in the study's links workbook. Each number is one link."),
          ('Links in several areas', 'The top table counts the links over two or more PEAs, urban areas, or census tracts. The list below it has each of those links, with the numbers of all its areas. More than 2,500 census tracts go on in the last column.'),
          ('Area numbers', "The FCC's number for the PEA, and the Census Bureau's numbers for the urban area (without leading zeros) and the tract."),
          ('Latitude, Longitude', "In degrees. PEA and urban area: the centroid of the boundary, which can fall outside an area with an odd shape or several parts. Census tract: the Census Bureau's center point for the tract."),
          ('When a link counts', "Census tract: the zone covers the tract's center point. Urban area: the zone covers the center point of at least one of its tracts. PEA: the zone touches any part of the PEA."),
          ('Blank urban area', "The tract isn't in an urban area."),
          ('Clearing an area', "A few more links can have to move with these, because they share a GMF number with one of them. Part 7's full workbook lists them.")]
wb = Workbook(); wb.remove(wb.active)
head = dict(font=Font(bold=True, color='FFFFFF'), fill=PatternFill('solid', fgColor='1F3864'), alignment=Alignment(vertical='center'))
def put(c, v, **k):
    c.value = v
    for a, b in k.items(): setattr(c, a, b)
for name, cols in SHEETS.items():
    ws = wb.create_sheet(name); ws.freeze_panes = 'A2'
    for i, (h, w) in enumerate(cols, 1):
        put(ws.cell(1, i), h, **head); d = ws.column_dimensions[ws.cell(1, i).column_letter]; d.width = w
        if h == 'Population': d.number_format = '#,##0'
        if h in ('Latitude', 'Longitude'): d.number_format = '0.0000'
        if h in ('Links', 'PEA number', 'Urban area number'): d.alignment = Alignment(horizontal='center')
        if h in ('PEA number', 'Urban area number', 'Latitude', 'Longitude', 'Links', 'Population'): ws.cell(1, i).alignment = Alignment(horizontal='right' if h in ('Latitude', 'Longitude', 'Population') else 'center', vertical='center')
ws = wb.create_sheet('Links in several areas')
for row, names in ((1, ['Links over', 'At least one', 'Two or more', 'Most for one link']),
                   (6, ['Study link number', 'GMF numbers', 'PEAs', 'Urban areas', 'Census tracts', 'PEA numbers', 'Urban area numbers', 'Census tract numbers', None])):
    for i, h in enumerate(names, 1):                          # None: formatted, for MATLAB to fill if a list is long
        put(ws.cell(row, i), h, **head)
        if row == 1 and i > 1 or 2 < i < 6: ws.cell(row, i).alignment = Alignment(horizontal='center')
for i, w in enumerate([20, 30, 13, 18, 14, 40, 50, 60, 34], 1):
    d = ws.column_dimensions[ws.cell(1, i).column_letter]; d.width = w
    if 2 < i < 6: d.alignment = Alignment(horizontal='center'); d.number_format = '#,##0'
for r in (2, 3, 4): put(ws.cell(r, 2), None, alignment=Alignment(horizontal='center'), number_format='#,##0')
ws = wb.create_sheet('Read me'); ws.column_dimensions['A'].width = 28; ws.column_dimensions['B'].width = 95
for i, (a, b) in enumerate(README, 1):
    put(ws.cell(i, 1), a, font=Font(bold=True), alignment=Alignment(vertical='top')); put(ws.cell(i, 2), b or None, alignment=Alignment(wrap_text=True, vertical='top'))
wb.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'src', 'p7_links_by_area_template.xlsx'))
