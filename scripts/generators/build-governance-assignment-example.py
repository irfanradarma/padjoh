"""Build a complete five-objective example from the repository-owned COBIT source.
Every practice/activity is covered; no owner/time columns or implementation appendix.
"""
from pathlib import Path
from html import escape
import hashlib
import json
import re
import fitz
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, PageBreak, Image
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib import colors
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont

ROOT=Path(__file__).resolve().parents[2]
PORTAL=ROOT.parent/'Audit SI'
WORK=ROOT/'tmp/portal-assignments/pdf-full-practices'
OUT=PORTAL/'Externals/assignments/contoh-laporan-it-governance.pdf'
WORK.mkdir(parents=True,exist_ok=True)
OUT.parent.mkdir(parents=True,exist_ok=True)
source_path=PORTAL/'Externals/COBIT_2019_Framework_Governance.pdf'
html=(PORTAL/'Externals/cobit-2019-core-model-explorer.html').read_text(encoding='utf-8')
model=json.JSONDecoder().raw_decode(html.split('const COBIT=',1)[1])[0]
assert hashlib.sha256(source_path.read_bytes()).hexdigest()==model['sourceSha256']
codes=['EDM03','APO12','APO13','DSS04','DSS05']
objectives=[next(o for o in model['objectives'] if o['id']==code) for code in codes]
actions=json.loads(Path(__file__).with_name('governance-assignment-actions.json').read_text(encoding='utf-8'))
practices=[p for o in objectives for p in o['practices']]
assert set(actions)=={p['id'] for p in practices}
assert len(practices)==27 and sum(len(p['activities']) for p in practices)==161
for practice in practices:
    assert len(actions[practice['id']])==len(practice['activities']),practice['id']
    assert [a['number'] for a in practice['activities']]==list(range(1,len(practice['activities'])+1))
    assert all(len(row)==2 and all(row) for row in actions[practice['id']])

pdfmetrics.registerFont(TTFont('Body','C:/Windows/Fonts/calibri.ttf'))
pdfmetrics.registerFont(TTFont('BodyBold','C:/Windows/Fonts/calibrib.ttf'))
pdfmetrics.registerFontFamily('Body',normal='Body',bold='BodyBold',italic='Body',boldItalic='BodyBold')
styles=getSampleStyleSheet()
for name,font,size,leading,color in [('TitleX','BodyBold',26,30,'#243d35'),('H1X','BodyBold',19,23,'#243d35'),('H2X','BodyBold',12,16,'#243d35'),('BodyX','Body',10.4,15,'#243d35'),('SmallX','Body',8.5,11.5,'#5b6d65'),('CellX','Body',9.5,13,'#243d35')]:
    styles.add(ParagraphStyle(name=name,fontName=font,fontSize=size,leading=leading,textColor=colors.HexColor(color),spaceAfter=10 if name!='CellX' else 0))
story=[]
def paragraph(text,style='BodyX'):return Paragraph(text,styles[style])
def add(text,style='BodyX'):story.append(paragraph(text,style))
def table(headers,rows,widths):
    data=[[paragraph(escape(str(v)),'CellX') for v in row] for row in [headers]+rows]
    t=Table(data,colWidths=widths,repeatRows=1,hAlign='LEFT')
    t.setStyle(TableStyle([('BACKGROUND',(0,0),(-1,0),colors.HexColor('#e9eee9')),('VALIGN',(0,0),(-1,-1),'TOP'),('LINEBELOW',(0,0),(-1,0),.7,colors.HexColor('#59766b')),('LINEBELOW',(0,1),(-1,-1),.3,colors.HexColor('#d9dfd9')),('LEFTPADDING',(0,0),(-1,-1),7),('RIGHTPADDING',(0,0),(-1,-1),7),('TOPPADDING',(0,0),(-1,-1),8),('BOTTOMPADDING',(0,0),(-1,-1),8)]))
    story.extend([t,Spacer(1,12)])

scores=[90,85,80,75,70]
rationales={
 'EDM03':'Seluruh practice EDM03 mencakup penilaian, arahan dan pengawasan risiko. Delta membutuhkan ketiganya agar keputusan atas ketergantungan cloud, integritas transaksi dan penggunaan data mengikuti batas penerimaan risiko yang jelas.',
 'APO12':'Seluruh practice APO12 menghubungkan pengumpulan data, analisis, profil, komunikasi, portofolio tindakan dan respons risiko. Hubungan ini penting karena catatan kejadian Delta masih tersebar dan belum menjadi dasar keputusan yang konsisten.',
 'APO13':'Seluruh practice APO13 menghubungkan pembentukan ISMS, penanganan risiko keamanan/privasi, dan penelaahan efektivitasnya. Dengan demikian, perlindungan data identitas serta layanan mitra memiliki kerangka yang utuh, bukan kumpulan kontrol terpisah.',
 'DSS04':'Seluruh practice DSS04 menghubungkan kebijakan, ketahanan, respons, pengujian, pemeliharaan, pembelajaran, cadangan dan penelaahan pascapemulihan. Delta memerlukannya karena keberhasilan pencadangan saja belum membuktikan bahwa proses transaksi dapat dipulihkan.',
 'DSS05':'Seluruh practice DSS05 mencakup malware, jaringan, endpoint, identitas, akses fisik, dokumen sensitif dan pemantauan kerentanan/kejadian. Cakupan ini menutup jalur risiko yang berbeda pada layanan transaksi serta interaksi dengan mitra.'
}
add('CONTOH LAPORAN KELOMPOK','SmallX')
add('Designing to-do-list for<br/>IT Governance Improvement','TitleX')
add('<b>Kelompok:</b> 01 | <b>Kelas:</b> Kelas ilustrasi<br/><b>Anggota:</b> Mahasiswa Contoh A (0000000001), Mahasiswa Contoh B (0000000002)<br/><b>Organisasi:</b> PT Delta Transaksi (ilustrasi keenam)')
add('1. Lima objective prioritas','H1X')
table(['Peringkat','Objective COBIT 2019','Importance*'],[[i+1,o['id']+' - '+o['name'],scores[i]] for i,o in enumerate(objectives)],[53,371,87])
add('<b>*Angka importance hanya ilustrasi format.</b> Kelompok wajib memakai hasil toolkit sendiri dan mengunggah workbook Excel secara terpisah. Bukti toolkit tidak perlu dilampirkan dalam PDF. Importance bukan nilai maturity/capability.','SmallX')
add('Konteks organisasi ilustrasi','H2X')
add('PT Delta Transaksi melayani integrasi transaksi digital untuk mitra usaha dengan 180 pegawai. Layanan inti berjalan sepanjang hari dan bergantung pada aplikasi vendor serta cloud. Direksi mengutamakan integritas transaksi dan kesinambungan kontrak sambil menambah mitra secara bertahap. Catatan kejadian masih tersebar, batas penerimaan risiko belum disepakati, dan bukti pemulihan belum mencakup seluruh dependensi. Organisasi memproses data identitas mitra. Percobaan phishing meningkat, tetapi tidak ada kebocoran yang terkonfirmasi.')
add('Cakupan contoh: seluruh <b>27 practice dan 161 activities</b> dari lima objective di atas. Setiap activity dipetakan ke pekerjaan dalam konteks Delta dan output yang diharapkan. Nomor activity merujuk pada cuplikan COBIT.','SmallX')

source=fitz.open(source_path)
checks=[]
all_practices=[p for o in model['objectives'] for p in o['practices']]
def capture(practice,page_number):
    page=source[page_number-1]
    if page_number==practice['page']:
        hits=page.search_for(practice['id'])
        assert hits,(practice['id'],page_number)
        headers=[r.y0 for label in ['Governance Practice','Management Practice'] for r in page.search_for(label) if 0<hits[0].y0-r.y0<30]
        top=max(headers)-2 if headers else hits[0].y0-18
    else:
        top=page.search_for('A. Component: Process')[0].y0-3
    stops=[r.y0-3 for label in ['Related Guidance','B. Component:'] for r in page.search_for(label) if r.y0>top+25]
    for other in all_practices:
        if other['id']==practice['id'] or other['page']!=page_number:continue
        stops.extend(r.y0-22 for r in page.search_for(other['id']) if r.y0>top+25)
    body=[b[3] for b in page.get_text('blocks') if b[6]==0 and b[0]>=28 and b[1]>=top and b[3]<page.rect.height-20 and b[4].strip()!=str(page_number)]
    bottom=min(stops) if stops else max(body)+8
    clip=fitz.Rect(28,max(25,top),584,bottom)
    expected={a['number'] for a in practice['activities'] if a['page']==page_number}
    actual={int(n) for n in re.findall(r'(?m)^\s*(\d+)\.\s',page.get_text(clip=clip))}
    assert expected==actual,(practice['id'],page_number,expected,actual,tuple(clip),page.get_text(clip=clip)[:350])
    checks.append({'practice':practice['id'],'sourcePage':page_number,'expectedActivities':sorted(expected),'visibleActivityNumbers':sorted(actual)})
    image_path=WORK/f"{practice['id']}-{page_number}.png"
    page.get_pixmap(matrix=fitz.Matrix(2,2),clip=clip).save(image_path)
    width=511;height=clip.height*width/clip.width
    if height>450:width*=450/height;height=450
    return Image(str(image_path),width=width,height=height,hAlign='LEFT')

for i,objective in enumerate(objectives,1):
    for j,practice in enumerate(objective['practices'],1):
        story.append(PageBreak())
        add(f"2.{i} {objective['id']} - {escape(objective['name'])}",'H1X')
        if j==1:add(rationales[objective['id']])
        add(f"<b>{practice['id']} {escape(practice['name'])}</b>")
        add(f"Practice {j} dari {len(objective['practices'])} | {len(practice['activities'])} activities | Cakupan wajib seluruh practice pada objective ini",'SmallX')
        pages=sorted({practice['page']}|{a['page'] for a in practice['activities']})
        for page_number in pages:
            story.extend([capture(practice,page_number),Spacer(1,7)])
            add(f'Cuplikan asli COBIT 2019: halaman PDF {page_number}.','SmallX')
        story.append(PageBreak())
        add(f"To-do-list | {practice['id']}",'H1X')
        add(escape(practice['name']),'H2X')
        add('Seluruh activities pada practice ini dipetakan di bawah. Kalimat pekerjaan merupakan penerapan pada organisasi ilustrasi; output menunjukkan bentuk hasil pekerjaan yang diharapkan.','SmallX')
        table(['No. activity','Pekerjaan dalam konteks organisasi','Output / bukti selesai'],[[str(a['number']),*row] for a,row in zip(practice['activities'],actions[practice['id']])],[55,300,156])

story.append(PageBreak())
add('3. Mengapa kelima objective ini penting','H1X')
add('EDM03 memberi dasar tata kelola bagi keputusan risiko: evaluasi, arahan dan pengawasannya membantu Delta mempertimbangkan integritas transaksi, data identitas dan ketergantungan pemasok sebagai persoalan bisnis. Tanpa batas penerimaan yang jelas, keputusan menerima gangguan atau penggunaan akses vendor mudah bergantung pada pertimbangan individu. Seluruh practice EDM03 membuat hubungan antara kebutuhan bisnis dan cara mengawasi risiko dapat dijelaskan secara utuh.')
add('APO12 menyediakan pengelolaan risiko yang mendukung arahan tersebut. Data kejadian yang tersebar perlu dihimpun, dianalisis dan dikonsolidasikan menjadi profil yang dapat dikomunikasikan. Portofolio tindakan serta respons terhadap kejadian menghubungkan informasi risiko dengan pekerjaan perbaikan. Karena itu, kelima prioritas tidak cukup dijelaskan hanya dengan praktik mengumpulkan data atau memasang kontrol tanpa memahami dampaknya pada transaksi dan mitra.')
add('APO13 memberi kerangka bagi keamanan dan privasi: cakupan ISMS, penanganan risiko, serta pemantauan dan penelaahannya saling melengkapi. DSS05 menerjemahkan kebutuhan perlindungan tersebut ke layanan operasional yang lebih luas, mencakup perangkat, jaringan, identitas, fasilitas, dokumen dan kejadian keamanan. Semua practice dalam kedua objective dibutuhkan untuk menjelaskan perlindungan yang tidak hanya bergantung pada alat antimalware. Tidak adanya kebocoran yang terkonfirmasi tidak menghapus kebutuhan perlindungan, tetapi juga tidak boleh ditulis seolah-olah kebocoran sudah terbukti.')
add('DSS04 melengkapi perlindungan dengan kontinuitas proses. Keberhasilan cadangan belum menjawab apakah transaksi dan dependensi pemasok dapat dipulihkan dengan informasi yang utuh. Cakupan seluruh practice DSS04 menghubungkan kebijakan, pilihan ketahanan, respons, pengujian, pemeliharaan, kompetensi, cadangan dan pembelajaran setelah layanan kembali. Hal tersebut relevan dengan layanan Delta yang berjalan sepanjang hari dan memerlukan kepastian bagi mitra.')
add('Secara keseluruhan, hubungan kelima objective adalah dasar keputusan risiko, pengelolaan informasi risiko, kerangka keamanan, pengamanan operasional, dan kesinambungan layanan. Kelengkapannya tampak pada pemetaan seluruh practice dan activities, sedangkan relevansinya ditunjukkan oleh pekerjaan yang dikaitkan dengan fakta Delta. Angka importance contoh tidak membuktikan hasil perhitungan; kesesuaian prioritas kelompok tetap diperiksa melalui workbook Excel yang diunggah terpisah.')
add('Referensi','H2X')
add('ISACA. COBIT 2019 Framework: Governance and Management Objectives (2018), objective EDM03, APO12, APO13, DSS04 dan DSS05. Nomor halaman PDF dicantumkan pada setiap cuplikan. Hak cipta sumber COBIT tetap milik ISACA.','SmallX')

def footer(c,doc):
    c.saveState();c.setStrokeColor(colors.HexColor('#d9dfd9'));c.line(42,39,553,39)
    c.setFillColor(colors.HexColor('#5b6d65'));c.setFont('Body',8)
    c.drawString(42,26,'CONTOH FORMAT | Semua practice/activities | Angka importance ilustratif')
    c.drawRightString(553,26,str(doc.page));c.restoreState()
doc=SimpleDocTemplate(str(OUT),pagesize=(595.28,841.89),rightMargin=42,leftMargin=42,topMargin=42,bottomMargin=55,title='Contoh Laporan IT Governance Improvement - Seluruh Practice',author='Audit SI - PKN STAN')
doc.build(story,onFirstPage=footer,onLaterPages=footer)
result=fitz.open(OUT)
for i,page in enumerate(result):page.get_pixmap(matrix=fitz.Matrix(1.1,1.1)).save(WORK/f'page-{i+1:02}.png')
manifest={'objectives':codes,'practices':len(practices),'activities':sum(map(len,actions.values())),'pages':len(result),'sourceChecks':checks}
(WORK/'validation.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
assert OUT.stat().st_size<20*1024*1024
print(json.dumps({k:v for k,v in manifest.items() if k!='sourceChecks'}))
print(OUT)
