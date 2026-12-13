"""Build and render the public example PDF from the repository-owned COBIT PDF.
No student context or submission is read. Output uses a separate illustrative case.
"""
from pathlib import Path
from html import escape
import fitz
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, PageBreak, Image
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib import colors
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont

ROOT=Path(__file__).resolve().parents[2]
PORTAL=ROOT.parent/'Audit SI'
WORK=ROOT/'tmp/portal-assignments/pdf'
OUT=PORTAL/'Externals/assignments/contoh-laporan-it-governance.pdf'
WORK.mkdir(parents=True,exist_ok=True);OUT.parent.mkdir(parents=True,exist_ok=True)
pdfmetrics.registerFont(TTFont('Body','C:/Windows/Fonts/calibri.ttf'))
pdfmetrics.registerFont(TTFont('BodyBold','C:/Windows/Fonts/calibrib.ttf'))
pdfmetrics.registerFontFamily('Body',normal='Body',bold='BodyBold',italic='Body',boldItalic='BodyBold')
styles=getSampleStyleSheet()
styles.add(ParagraphStyle(name='TitleX',fontName='BodyBold',fontSize=27,leading=31,textColor=colors.HexColor('#243d35'),spaceAfter=16))
styles.add(ParagraphStyle(name='H1X',fontName='BodyBold',fontSize=19,leading=23,spaceAfter=12,textColor=colors.HexColor('#243d35')))
styles.add(ParagraphStyle(name='H2X',fontName='BodyBold',fontSize=12,leading=16,spaceBefore=12,spaceAfter=7))
styles.add(ParagraphStyle(name='BodyX',fontName='Body',fontSize=10.4,leading=15,spaceAfter=10))
styles.add(ParagraphStyle(name='SmallX',fontName='Body',fontSize=8.5,leading=11.5,spaceAfter=7))
styles.add(ParagraphStyle(name='CellX',fontName='Body',fontSize=8.5,leading=11.3))
story=[]
def p(text,style='BodyX'):return Paragraph(text,styles[style])
def add(text,style='BodyX'):story.append(p(text,style))
def table(headers,rows,widths):
    values=[[p(escape(str(v)),'CellX') for v in row] for row in [headers]+rows]
    t=Table(values,colWidths=widths,repeatRows=1,hAlign='LEFT')
    t.setStyle(TableStyle([('BACKGROUND',(0,0),(-1,0),colors.HexColor('#e9eee9')),('VALIGN',(0,0),(-1,-1),'TOP'),('LINEBELOW',(0,0),(-1,0),.7,colors.HexColor('#59766b')),('LINEBELOW',(0,1),(-1,-1),.3,colors.HexColor('#d9dfd9')),('LEFTPADDING',(0,0),(-1,-1),7),('RIGHTPADDING',(0,0),(-1,-1),7),('TOPPADDING',(0,0),(-1,-1),8),('BOTTOMPADDING',(0,0),(-1,-1),8)]))
    story.append(t);story.append(Spacer(1,12))

items=[
('EDM03','Ensured Risk Optimization',90,'EDM03.01','Evaluate risk management.',40,
 'Pimpinan perlu menentukan batas risiko yang dipakai bersama sebelum meminta TI memperbaiki banyak kontrol. Practice ini dipilih karena keputusan menerima risiko selama ini belum memiliki ambang yang disetujui dewan.',[
 ('1','Petakan ketergantungan layanan transaksi pada aplikasi, vendor, data identitas, dan tenaga kunci; diskusikan dampak bisnisnya.','Direktur operasional + kepala TI','Peta konteks dan risiko utama yang disetujui pemilik layanan','Minggu 1'),
 ('2','Lokakarya dewan untuk menetapkan risk appetite terkait integritas transaksi, data pelanggan, dan ketersediaan layanan; pisahkan target ideal dari batas penerimaan risiko.','Dewan/direksi','Pernyataan appetite dengan dasar sasaran layanan','Minggu 2'),
 ('3','Turunkan appetite menjadi toleransi dan aturan eskalasi; angka awal disusun sebagai usulan untuk dibahas, bukan dianggap sudah ditetapkan kasus.','Direksi + pemilik risiko','Matriks toleransi dan jalur persetujuan pengecualian','Minggu 2'),
 ('4','Bandingkan appetite dengan kapasitas keuangan, kewajiban kontrak, dan strategi risiko perusahaan; revisi bila perusahaan tidak mampu menanggung dampaknya.','Direksi + keuangan','Analisis keselarasan dan catatan keputusan','Minggu 3'),
 ('5','Wajibkan analisis risiko sebelum keputusan integrasi mitra dan perubahan layanan material; tetapkan kriteria kapan dewan harus menilai usulnya.','Direksi + komite investasi','Kriteria keputusan dan formulir evaluasi risiko','Minggu 3-4'),
 ('6','Tinjau apakah kegiatan pengelolaan risiko serta pengecualiannya selaras dengan kapasitas kerugian dan toleransi pimpinan.','Dewan/komite risiko','Notulen evaluasi dan arahan koreksi','Bulanan'),
 ('7','Tentukan kompetensi pengawasan risiko TI yang diperlukan; sediakan pelatihan dan dukungan spesialis bila tim internal belum memadai.','Direksi + SDM','Matriks kompetensi dan rencana pengembangan','Bulan 2')]),
('APO12','Managed Risk',85,'APO12.01','Collect data.',130,
 'Appetite tidak dapat diterapkan konsisten jika informasi kejadian tersebar. Practice pengumpulan data menjadi fondasi untuk analisis risiko dan pelaporan; practice APO12 lainnya tetap diperlukan pada tahap berikutnya, bukan dinyatakan sudah selesai oleh tabel ini.',[
 ('1','Tetapkan cara mencatat, mengelompokkan, dan menelaah kejadian transaksi, akses, dan gangguan dengan satu metode.','Manajer risiko + TI','Prosedur dan format repositori risiko','Minggu 1-2'),
 ('2','Kumpulkan fakta lingkungan internal dan eksternal: layanan kritis, kontrak, dependensi vendor, volume, serta perubahan bisnis.','Analis risiko + pemilik layanan','Daftar konteks dengan sumber dan tanggal validasi','Minggu 2'),
 ('3','Sepakati taksonomi kejadian dan kategori dampak/kemungkinan agar insiden yang sama tidak diberi arti berbeda antar unit.','Manajer risiko + operasional','Taksonomi beserta contoh klasifikasi','Minggu 2-3'),
 ('4','Gabungkan data gangguan dan hasil investigasi dalam repositori; tandai dampak nyata, perkiraan, dan data yang belum tersedia.','Service desk + risiko','Register kejadian dengan bukti pendukung','Minggu 3-4'),
 ('5','Telaah informasi kerugian dan ancaman dari sumber industri yang kredibel; beri penilaian kesesuaian sebelum menggunakannya sebagai pembanding.','Analis risiko','Daftar sumber eksternal dan analisis relevansi','Bulanan'),
 ('6','Kelompokkan kejadian sejenis dan identifikasi faktor yang berulang, misalnya perubahan terburu-buru atau akses vendor.','Risiko + pemilik proses','Analisis faktor penyebab lintas kejadian','Bulan 2'),
 ('7','Uji kondisi yang ada atau tidak ada saat kejadian; bedakan korelasi dari dugaan sebab yang belum dibuktikan.','Risiko + problem manager','Lembar analisis kondisi dan bukti verifikasi','Bulan 2'),
 ('8','Jadwalkan analisis tren kejadian serta faktor baru; gunakan hasilnya untuk memperbarui daftar risiko dan kebutuhan kajian lanjutan.','Manajer risiko','Laporan tren dan isu risiko yang dieskalasi','Bulanan')]),
('APO13','Managed Security',80,'APO13.01','Establish and maintain an information security management system (ISMS).',138,
 'Kontrol akses dan perlindungan informasi membutuhkan kerangka tanggung jawab lintas fungsi, bukan hanya pemasangan perangkat. Cakupan awal ISMS diarahkan pada layanan transaksi dan data pendukung yang paling kritis.',[
 ('1','Tentukan batas ISMS yang mencakup aplikasi transaksi, data identitas, integrasi, vendor, dan lokasi pendukung; beri alasan bila ada pengecualian.','Manajer keamanan + pemilik layanan','Pernyataan ruang lingkup dan justifikasi pengecualian','Minggu 2-3'),
 ('2','Rancang ISMS berdasarkan kebijakan perusahaan, tujuan layanan, kewajiban kontrak, dan profil risiko yang mulai dihimpun.','Manajer keamanan','Rancangan kerangka ISMS yang sesuai konteks','Minggu 3-4'),
 ('3','Selaraskan ISMS dengan tata kelola risiko dan keamanan perusahaan agar tidak muncul dua jalur persetujuan yang bertentangan.','Keamanan + risiko + operasional','Pemetaan integrasi proses dan keputusan','Minggu 4'),
 ('4','Ajukan pengesahan pelaksanaan, pendanaan, serta mekanisme perubahan ISMS kepada manajemen berwenang.','Direksi','Dokumen otorisasi dan komitmen sumber daya','Bulan 2'),
 ('5','Susun dan pelihara statement of applicability dengan cakupan serta dasar penerapan pengendalian; rujuk penilaian risiko, bukan daftar centang semata.','Manajer keamanan','Statement of applicability terkendali versinya','Bulan 2'),
 ('6','Tetapkan dan komunikasikan peran keamanan, termasuk pemilik akses vendor, penanganan kejadian, dan persetujuan pengecualian.','Direksi + keamanan + SDM','Matriks tanggung jawab dan bukti sosialisasi','Bulan 2'),
 ('7','Komunikasikan cara kerja ISMS kepada staf dan mitra relevan; periksa apakah mereka memahami jalur pelaporan dan kewajibannya.','Keamanan + komunikasi internal','Materi, daftar peserta, dan pemeriksaan pemahaman','Bulan 2-3')]),
('DSS04','Managed Continuity',75,'DSS04.01','Define the business continuity policy, objectives and scope.',249,
 'Cadangan sukses belum membuktikan proses bisnis dapat pulih. Practice penetapan kebijakan dan cakupan dipilih sebagai langkah awal agar kebutuhan bisnis menjadi dasar rencana dan uji pemulihan berikutnya.',[
 ('1','Identifikasi proses transaksi, dukungan, dan layanan vendor yang kritis atau wajib tersedia karena kontrak/kewajiban yang berlaku.','Operasional + pemilik layanan','Daftar proses kritis dan dasar penetapannya','Minggu 1-2'),
 ('2','Tetapkan siapa yang menyepakati cakupan dan kebijakan kontinuitas, termasuk mitra operasional dan pejabat pemberi keputusan.','Direktur operasional','Daftar stakeholder dan peran pengambilan keputusan','Minggu 2'),
 ('3','Dokumentasikan tujuan minimum serta cakupan ketahanan bisnis yang disepakati; gunakan usulan ambang sebagai bahan keputusan, bukan mengarang target resmi.','Pimpinan + pemilik proses','Kebijakan kontinuitas dan tujuan yang disetujui','Minggu 3-4'),
 ('4','Petakan proses pendukung, data, SDM, dan layanan TI yang dibutuhkan oleh tiap proses kritis agar tidak hanya memulihkan satu basis data.','TI + operasional + vendor','Peta dependensi dan daftar layanan pendukung','Bulan 2')]),
('DSS05','Managed Security Services',70,'DSS05.01','Protect against malicious software.',256,
 'Percobaan phishing dan perangkat kerja yang belum terkelola memerlukan tindakan operasional sambil tata kelola keamanan dibenahi. Practice ini menangani malware; pengelolaan identitas dan akses adalah cakupan practice lain yang perlu dievaluasi, bukan otomatis tercakup di sini.',[
 ('1','Inventarisasi fasilitas pemrosesan dan aktifkan proteksi malware dengan pembaruan definisi; catat perangkat yang belum terjangkau beserta tindakan sementara.','Tim endpoint + vendor','Daftar cakupan dan dashboard pembaruan proteksi','Minggu 1-2'),
 ('2','Konfigurasikan penyaringan email dan unduhan untuk layanan yang relevan, uji dengan skenario aman, dan catat dampak pada pekerjaan sah.','Tim keamanan + penyedia email','Konfigurasi, hasil uji, dan daftar pengecualian','Minggu 2-3'),
 ('3','Sampaikan prosedur pencegahan dan pelaporan email/perangkat lunak mencurigakan; lakukan latihan berkala tanpa mempermalukan staf.','Keamanan + SDM','Materi, hasil latihan, dan tindak lanjut perbaikan','Bulan 1-2'),
 ('4','Pusatkan distribusi versi dan patch perangkat proteksi melalui pengelolaan konfigurasi serta perubahan agar pembaruan dapat ditelusuri.','TI operasi + change manager','Catatan versi, approval, dan bukti distribusi','Bulan 2'),
 ('5','Tinjau advisori pemasok dan ancaman baru secara berkala; dokumentasikan penilaian dampak serta keputusan tindakan pada lingkungan perusahaan.','Analis keamanan','Register advisori, asesmen relevansi, dan tindak lanjut','Mingguan')])
]

add('CONTOH LAPORAN INDIVIDU','SmallX')
add('Designing to-do-list for<br/>IT Governance Improvement','TitleX')
add('<b>Nama:</b> Mahasiswa Contoh &nbsp; | &nbsp; <b>NPM:</b> 0000000000<br/><b>Kelas:</b> Kelas ilustrasi &nbsp; | &nbsp; <b>Organisasi:</b> PT Delta Transaksi (ilustrasi keenam)')
add('1. Lima objective prioritas','H1X')
table(['Peringkat','Objective COBIT 2019','Importance*'],[[i+1,code+' - '+name,score] for i,(code,name,score,*_) in enumerate(items)],[53,371,87])
add('<b>*Seluruh angka importance dalam contoh ini merupakan ilustrasi format, bukan keluaran Excel yang sudah dihitung.</b> Pada laporan Anda, gunakan lima hasil akhir toolkit sendiri, lampirkan screenshot asli hasilnya, dan jelaskan bila ada nilai seri. Importance menunjukkan prioritas relatif, bukan nilai maturity/capability.','SmallX')
add('Konteks organisasi ilustrasi','H2X')
add('PT Delta Transaksi melayani integrasi transaksi digital untuk mitra usaha dengan 180 pegawai. Layanan inti berjalan sepanjang hari dan bergantung pada aplikasi vendor serta cloud. Direksi mengutamakan transaksi yang dapat dipercaya dan kesinambungan kontrak, sambil menambah mitra secara bertahap. Catatan kejadian masih tersebar, batas penerimaan risiko belum disepakati dewan, dan bukti pemulihan layanan belum mencakup seluruh dependensi. Data identitas mitra diproses organisasi. Percobaan phishing meningkat, tetapi tidak ada kebocoran yang telah terkonfirmasi. Perbaikan harus berjalan tanpa mengganti seluruh sistem dan dengan tim internal terbatas.')
add('Kelima objective di atas dipakai sebagai contoh cara menulis laporan. Pemetaan perlu dibuktikan melalui input dan perhitungan toolkit; narasi singkat ini tidak membuktikan angka importance tertentu. Kasus ini tidak menggantikan varian organisasi yang dibagikan melalui akun portal Anda.','SmallX')
story.append(PageBreak())
add('2. Dasar penilaian dan bukti toolkit','H1X')
add('Ringkasan berikut menunjukkan cara membedakan fakta dan asumsi. Dalam laporan sebenarnya, tambahkan nilai/skala input Excel Anda untuk tiap faktor agar hubungan dengan hasil dapat diperiksa.')
factors=[('DF1 Strategi','Kepercayaan layanan dan kesinambungan kontrak; ekspansi bertahap.','Pertumbuhan tidak otomatis diberi bobot tertinggi.'),('DF2 Sasaran','Integritas transaksi, kepastian layanan dan manfaat investasi.','Urutan sasaran dibahas dengan pemilik layanan.'),('DF3 Profil risiko','Dependensi vendor/cloud dan ketidakjelasan batas risiko.','Penilaian likelihood/impact adalah asumsi kerja yang dijelaskan.'),('DF4 Isu TI','Data kejadian tersebar, bukti pemulihan belum menyeluruh.','Tidak menyimpulkan seluruh kontrol gagal.'),('DF5 Ancaman','Percobaan phishing meningkat.','Tidak menganggap serangan canggih/kebocoran sudah terjadi.'),('DF6 Kepatuhan','Data identitas serta kewajiban kontrak relevan.','Daftar kewajiban rinci perlu divalidasi dengan fungsi hukum.'),('DF7 Peran TI','Layanan inti bergantung pada TI sepanjang hari.','Peran operasional kritis dibedakan dari inovasi produk.'),('DF8 Sourcing','Internal + aplikasi vendor + cloud.','Pembagian proporsi mengikuti definisi workbook.'),('DF9 Implementasi','Metode pengembangan tidak dijelaskan.','Asumsikan pola campuran; tandai untuk klarifikasi.'),('DF10 Adopsi teknologi','Tidak ada kebutuhan menjadi pelopor.','Asumsikan pengadopsi teknologi matang dan berdukungan.'),('DF11 Ukuran','180 pegawai.','Gunakan petunjuk size adjustment pada toolkit.')]
table(['Faktor','Fakta / dasar konteks','Asumsi dan batas penilaian'],factors,[90,215,206])
add('Bukti output akhir yang harus ada pada submission Anda','H2X')
add('Tempel screenshot asli worksheet ringkasan akhir/refinement atau dashboard toolkit yang menunjukkan ranking dan importance. Pastikan judul, kode objective, angka, dan hasil lima besar terbaca. Contoh ini tidak menampilkan screenshot Excel buatan karena belum menjalankan penilaian faktual untuk varian mahasiswa. Tabel di halaman 1 hanya memperlihatkan bentuk pelaporannya.','SmallX')
add('Jika lima besar memuat nilai seri, catat kandidat yang seri, pilih sesuai kebutuhan organisasi, dan jelaskan alasan. Jangan merekayasa input agar sesuai dengan objective pada contoh.','SmallX')

source=fitz.open(PORTAL/'Externals/COBIT_2019_Framework_Governance.pdf')
for index,(code,name,score,practice,practice_name,page_no,rationale,rows) in enumerate(items,1):
    story.append(PageBreak())
    add(f'3.{index} {code} - {name}','H1X')
    add(f'<b>Practice yang dipilih:</b> {practice} {escape(practice_name)}')
    add(rationale)
    page=source[page_no]
    hits=page.search_for(practice)
    assert hits, practice
    top=hits[0].y0-22
    following=[r.y0 for r in page.search_for('Related Guidance') if r.y0>hits[0].y0]
    bottom=min(following)-3 if following else max(r.y1 for r in page.search_for('Communicate the ISMS approach.'))+10
    clip=fitz.Rect(28,max(20,top),page.rect.width-28,bottom)
    screenshot=WORK/(practice+'.png')
    page.get_pixmap(matrix=fitz.Matrix(2,2),clip=clip).save(screenshot)
    width=511;height=clip.height*(width/clip.width)
    if height>465:width*=465/height;height=465
    story.append(Image(str(screenshot),width=width,height=height,hAlign='LEFT'))
    story.append(Spacer(1,8))
    add(f'Cuplikan sumber: ISACA, COBIT 2019 Framework: Governance and Management Objectives, halaman PDF {page_no+1}. Screenshot memuat practice dan seluruh activities yang digunakan. Hak cipta sumber tetap milik ISACA.','SmallX')
    story.append(PageBreak())
    add(f'To-do-list | {practice}','H1X')
    add('Nomor activity merujuk pada cuplikan sumber di halaman sebelumnya. Seluruh activities practice terpilih dipetakan, sedangkan kalimat pekerjaan berikut merupakan penerapan pada organisasi ilustrasi.','SmallX')
    table(['No.','Pekerjaan kontekstual','Penanggung jawab','Output / bukti selesai','Waktu'],rows,[39,194,86,127,65])
    add('Batas cakupan: memilih satu practice per objective menunjukkan prioritas awal, bukan menyatakan objective tersebut sudah terpenuhi seluruhnya. Pada implementasi, kebutuhan practice lain dan ketergantungannya tetap perlu ditinjau.','SmallX')

story.append(PageBreak())
add('4. Mengapa prioritas ini diperlukan','H1X')
add('Kelima objective membentuk rangkaian keputusan dan tindakan yang saling mendukung. EDM03 menempatkan pembahasan risiko pada tingkat pimpinan: organisasi perlu menyepakati dampak apa yang dapat diterima, batas toleransi, dan kapan keputusan harus dieskalasi. Hal ini penting karena ketergantungan layanan transaksi pada vendor dan cloud membuat keputusan menerima gangguan atau akses eksternal tidak layak diserahkan sepenuhnya kepada tim teknis. Arahan pimpinan menjadi dasar penilaian, bukan daftar masalah tanpa ambang keputusan.')
add('APO12 kemudian menyediakan bahan untuk menjalankan arahan tersebut. Catatan kejadian yang tersebar perlu dihimpun menggunakan definisi konsisten agar pimpinan dapat membedakan pola nyata, informasi yang belum lengkap, dan dugaan sebab. Practice pengumpulan data tidak serta-merta menyelesaikan analisis maupun respons risiko; ia membuat tahap-tahap tersebut dapat dilakukan dengan bukti yang lebih baik. Temuan baru dari pengumpulan data juga dapat mengubah penilaian awal yang digunakan pada toolkit.')
add('APO13 menghubungkan kebutuhan perlindungan data dengan cara kerja organisasi. Kerangka ISMS memberi cakupan, otorisasi dan tanggung jawab sehingga kontrol tidak bergantung pada inisiatif individu. DSS05.01 menangani kebutuhan operasional yang lebih segera: memastikan proteksi malware, penyaringan, pelatihan, dan pembaruan benar-benar menjangkau fasilitas pemrosesan. Pemasangan alat saja tidak menggantikan pengelolaan keamanan, sedangkan pengesahan kebijakan saja belum membuktikan perangkat terlindungi. Kedua lapisan itu perlu berjalan bersama.')
add('DSS04.01 melengkapi rangkaian tersebut dengan menyepakati proses serta dependensi yang harus tetap dapat dilayani ketika gangguan terjadi. Keberhasilan pencadangan tidak sama dengan keberhasilan pemulihan proses transaksi. Setelah cakupan dan tujuan minimum disetujui, organisasi perlu melanjutkan ke analisis dampak, pemilihan strategi, perencanaan dan pengujian sesuai practice DSS04 lainnya. Contoh to-do ini tidak mengklaim bahwa satu practice sudah mencakup seluruh rencana pemulihan.')
story.append(PageBreak())
add('Rencana implementasi dan evaluasi','H1X')
add('Urutan enam bulan dan trade-off','H2X')
add('Pada bulan pertama, pemetaan konteks, pengumpulan data risiko, identifikasi proses kritis, serta pengendalian malware dasar dapat berjalan paralel dengan pemilik yang jelas. Minggu kedua sampai keempat dipakai untuk mengesahkan appetite, toleransi, serta cakupan ketahanan. Bulan kedua dan ketiga memfokuskan otorisasi ISMS, pembagian tanggung jawab, perbaikan distribusi proteksi, dan analisis kejadian. Bulan keempat sampai keenam dipakai untuk memperluas practice yang masih diperlukan, menguji hasil perbaikan, serta meninjau ulang prioritas berdasarkan bukti. Jadwal adalah usulan kerja; setiap kegiatan harus disesuaikan dengan kapasitas tim dan jadwal layanan vendor.')
add('Fitur promosi mitra dan analitik lanjutan yang tidak mendesak ditunda sampai bukti integritas dan ketahanan layanan lebih kuat. Konsekuensinya adalah penundaan potensi pertumbuhan tertentu. Keputusan tersebut perlu disetujui pemilik bisnis dan ditinjau ulang, bukan dianggap bahwa inovasi selalu kurang penting. Mengganti seluruh vendor juga tidak menjadi langkah awal karena biaya, transisi, dan ketergantungan yang belum dipetakan dapat menambah risiko.')
add('Indikator keberhasilan dan validasi','H2X')
add('Gunakan indikator yang menguji hasil: keputusan strategis material dilengkapi evaluasi risiko; register kejadian memiliki pemilik dan bukti yang dapat ditelusuri; fasilitas pemrosesan tercakup proteksi atau memiliki pengecualian berpersetujuan; peran keamanan dipahami pihak terkait; dan daftar proses kritis telah disepakati bersama kebutuhan layanan pendukung. Untuk uji pemulihan berikutnya, ukur pencapaian target yang benar-benar disahkan bisnis. Target persentase dan batas waktu terperinci ditetapkan setelah baseline diperoleh, sehingga angka contoh tidak diperlakukan sebagai fakta organisasi.')
add('Referensi','H2X')
add('ISACA. COBIT 2019 Framework: Governance and Management Objectives (2018), halaman PDF 41, 131, 139, 250 dan 257. Sumber cuplikan: PDF yang dibagikan pada portal kuliah. COBIT 2019 Design Toolkit: gunakan workbook resmi yang dibagikan dosen untuk perhitungan Anda.','SmallX')

def footer(c,doc):
    c.saveState();c.setStrokeColor(colors.HexColor('#d9dfd9'));c.line(42,39,553,39);c.setFillColor(colors.HexColor('#5b6d65'));c.setFont('Body',8)
    c.drawString(42,26,'CONTOH FORMAT | Angka importance ilustratif | COBIT 2019')
    c.drawRightString(553,26,str(doc.page));c.restoreState()
doc=SimpleDocTemplate(str(OUT),pagesize=(595.28,841.89),rightMargin=42,leftMargin=42,topMargin=42,bottomMargin=55,title='Contoh Laporan IT Governance Improvement',author='Audit SI - PKN STAN')
doc.build(story,onFirstPage=footer,onLaterPages=footer)
result=fitz.open(OUT)
for i,page in enumerate(result):page.get_pixmap(matrix=fitz.Matrix(1.1,1.1)).save(WORK/f'page-{i+1:02}.png')
assert len(result)>=12
print(f'Created {len(result)} pages: {OUT}')
