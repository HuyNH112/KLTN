# -*- coding: utf-8 -*-
"""
generate_dcache_doc.py: Tạo tài liệu Word báo cáo kết quả DCache
Tên file: C:\\KLTN\\main\\KẾT QUẢ MÔ PHỎNG CÁC TESTCASE DCACHE.docx
Bao gồm:
- Báo cáo DC-R01 -> DC-R14 (đầy đủ các bước chuẩn bị & nghiệm thu)
- Chi tiết bài test DC-001 (thông số, timeline, log, phân tích kỹ thuật)
- Trạng thái chờ cho các bài test DC-002 -> DC-008
"""

import os
import sys

if hasattr(sys.stdout, 'reconfigure'):
    try:
        sys.stdout.reconfigure(encoding='utf-8')
    except Exception:
        pass
import docx
from docx.shared import Inches, Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT, WD_ALIGN_VERTICAL
from docx.oxml import OxmlElement, parse_xml
from docx.oxml.ns import nsdecls, qn

def set_cell_background(cell, fill_hex):
    """Đặt màu nền cho ô trong bảng"""
    shading_elm = parse_xml(f'<w:shd {nsdecls("w")} w:fill="{fill_hex}"/>')
    cell._tc.get_or_add_tcPr().append(shading_elm)

def set_cell_margins(cell, top=100, bottom=100, left=150, right=150):
    """Đặt lề trong cho ô"""
    tcPr = cell._tc.get_or_add_tcPr()
    tcMar = OxmlElement('w:tcMar')
    for m, val in [('w:top', top), ('w:bottom', bottom), ('w:left', left), ('w:right', right)]:
        node = OxmlElement(m)
        node.set(qn('w:w'), str(val))
        node.set(qn('w:type'), 'dxa')
        tcMar.append(node)
    tcPr.append(tcMar)

def add_styled_heading(doc, text, level):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(14)
    p.paragraph_format.space_after = Pt(6)
    p.paragraph_format.keep_with_next = True
    run = p.add_run(text)
    run.font.name = 'Times New Roman'
    run.bold = True
    if level == 1:
        run.font.size = Pt(16)
        run.font.color.rgb = RGBColor(0, 51, 102) # Dark Blue
    elif level == 2:
        run.font.size = Pt(14)
        run.font.color.rgb = RGBColor(31, 78, 121)
    elif level == 3:
        run.font.size = Pt(13)
        run.font.color.rgb = RGBColor(46, 117, 182)
    return p

def add_log_box(doc, log_text):
    """Tạo ô chứa log dạng code box"""
    table = doc.add_table(rows=1, cols=1)
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    cell = table.cell(0, 0)
    set_cell_background(cell, "F2F4F7")
    set_cell_margins(cell, top=120, bottom=120, left=200, right=200)
    
    # Border
    tcPr = cell._tc.get_or_add_tcPr()
    borders = parse_xml(f'''
        <w:tcBorders {nsdecls("w")}>
            <w:top w:val="single" w:sz="4" w:space="0" w:color="D0D5DD"/>
            <w:left w:val="single" w:sz="18" w:space="0" w:color="1F4E79"/>
            <w:bottom w:val="single" w:sz="4" w:space="0" w:color="D0D5DD"/>
            <w:right w:val="single" w:sz="4" w:space="0" w:color="D0D5DD"/>
        </w:tcBorders>
    ''')
    tcPr.append(borders)
    
    p = cell.paragraphs[0]
    p.paragraph_format.space_before = Pt(2)
    p.paragraph_format.space_after = Pt(2)
    p.paragraph_format.line_spacing = Pt(12)
    run = p.add_run(log_text)
    run.font.name = 'Consolas'
    run.font.size = Pt(8.5)
    run.font.color.rgb = RGBColor(34, 34, 34)

def format_table(table, col_widths, col_alignments):
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    for r_idx, row in enumerate(table.rows):
        # Set trPr keepWithNext and cantSplit
        trPr = row._tr.get_or_add_trPr()
        trPr.append(OxmlElement('w:cantSplit'))
        if r_idx == 0:
            trPr.append(OxmlElement('w:tblHeader'))
            
        for c_idx, cell in enumerate(row.cells):
            cell.width = col_widths[c_idx]
            cell.vertical_alignment = WD_ALIGN_VERTICAL.CENTER
            set_cell_margins(cell, top=80, bottom=80, left=120, right=120)
            
            p = cell.paragraphs[0]
            p.alignment = col_alignments[c_idx]
            p.paragraph_format.space_before = Pt(2)
            p.paragraph_format.space_after = Pt(2)
            
            # Shading & borders
            if r_idx == 0:
                set_cell_background(cell, "1F4E79")
                for r in p.runs:
                    r.font.name = 'Times New Roman'
                    r.font.bold = True
                    r.font.size = Pt(10)
                    r.font.color.rgb = RGBColor(255, 255, 255)
            else:
                if r_idx % 2 == 1:
                    set_cell_background(cell, "FFFFFF")
                else:
                    set_cell_background(cell, "F9FAFB")
                for r in p.runs:
                    r.font.name = 'Times New Roman'
                    r.font.size = Pt(9.5)
                    
            # Custom thin borders
            tcPr = cell._tc.get_or_add_tcPr()
            borders = parse_xml(f'''
                <w:tcBorders {nsdecls("w")}>
                    <w:top w:val="single" w:sz="4" w:space="0" w:color="D0D5DD"/>
                    <w:left w:val="single" w:sz="4" w:space="0" w:color="D0D5DD"/>
                    <w:bottom w:val="single" w:sz="4" w:space="0" w:color="D0D5DD"/>
                    <w:right w:val="single" w:sz="4" w:space="0" w:color="D0D5DD"/>
                </w:tcBorders>
            ''')
            tcPr.append(borders)

def main():
    doc = docx.Document()
    
    # Thiết lập lề trang A4 chuẩn (Top=2cm, Bottom=2cm, Left=2.5cm, Right=2cm)
    sections = doc.sections
    for section in sections:
        section.top_margin = Inches(0.8)
        section.bottom_margin = Inches(0.8)
        section.left_margin = Inches(1.0)
        section.right_margin = Inches(0.8)
        section.header_distance = Inches(0.4)
        section.footer_distance = Inches(0.4)

    # Header / Footer
    header = sections[0].header
    hp = header.paragraphs[0]
    hp.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    hrun = hp.add_run("Khóa Luận Tốt Nghiệp | Báo Cáo Đo Đạc & Kiểm Thử L1 Data Cache (HPDcache)")
    hrun.font.name = 'Times New Roman'
    hrun.font.size = Pt(8.5)
    hrun.font.color.rgb = RGBColor(128, 128, 128)

    footer = sections[0].footer
    fp = footer.paragraphs[0]
    fp.alignment = WD_ALIGN_PARAGRAPH.CENTER
    frun = fp.add_run("Trang 1 / 1  (Tài liệu cập nhật ngày 06/11/2026)")
    frun.font.name = 'Times New Roman'
    frun.font.size = Pt(8.5)
    frun.font.color.rgb = RGBColor(128, 128, 128)

    # Tiêu đề chính
    p_title = doc.add_paragraph()
    p_title.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p_title.paragraph_format.space_before = Pt(0)
    p_title.paragraph_format.space_after = Pt(4)
    run_t1 = p_title.add_run("BÁO CÁO KẾT QUẢ MÔ PHỎNG CÁC TESTCASE DCACHE\n")
    run_t1.bold = True
    run_t1.font.name = 'Times New Roman'
    run_t1.font.size = Pt(17)
    run_t1.font.color.rgb = RGBColor(0, 51, 102)

    run_t2 = p_title.add_run("HỆ THỐNG BỘ NHỚ ĐỆM L1 DATA CACHE (HPDCACHE 8 KB NATIVE) CHO LÕI CV32E40P")
    run_t2.bold = True
    run_t2.font.name = 'Times New Roman'
    run_t2.font.size = Pt(12)
    run_t2.font.color.rgb = RGBColor(80, 80, 80)

    # Thông tin chung
    p_info = doc.add_paragraph()
    p_info.paragraph_format.space_before = Pt(6)
    p_info.paragraph_format.space_after = Pt(12)
    p_info.paragraph_format.line_spacing = Pt(14)
    r_info = p_info.add_run(
        "• Đề tài: Nghiên cứu, thiết kế và đánh giá tích hợp bộ nhớ Cache L1 cho bộ xử lý RISC-V 32-bit (CV32E40P)\n"
        "• Module kiểm thử (DUT): HPDcache Native Subsystem (OpenHW Group / CEA-List)\n"
        "• Môi trường mô phỏng: Questa Intel Starter FPGA Edition-64 2023.3 (SystemVerilog IEEE 1800-2017)\n"
        "• Cấu hình chuẩn kiến trúc: 8 KB (64 sets × 2 ways × 64 bytes/line), 64-bit word/bus, PLRU, Write-Back\n"
        "• Mốc tiến độ nghiệm thu: Hoàn tất 100% gói nền tảng DC-R01 -> DC-R14 và Testcase DC-001 (06/11/2026)"
    )
    r_info.font.name = 'Times New Roman'
    r_info.font.size = Pt(10)
    r_info.font.italic = True

    # -------------------------------------------------------------------------
    # BẢNG TESTPLAN TÓM TẮT ĐẦU TRANG
    # -------------------------------------------------------------------------
    add_styled_heading(doc, "BẢNG KẾ HOẠCH KIỂM THỬ TÓM TẮT (TESTPLAN SUMMARY - L1 DCACHE)", 1)
    
    p_tp = doc.add_paragraph()
    p_tp.paragraph_format.space_before = Pt(4)
    p_tp.paragraph_format.space_after = Pt(8)
    p_tp.paragraph_format.line_spacing = Pt(13)
    r_tp = p_tp.add_run(
        "Kế hoạch kiểm thử hệ thống bộ nhớ đệm dữ liệu L1 Data Cache (HPDcache 8 KB Native) được xây dựng theo "
        "chiến lược phân tầng (Layered Verification Strategy). Toàn bộ bộ testcase bao gồm 8 kịch bản chuẩn hóa (DC-001 đến DC-008) "
        "bao phủ toàn diện các tính năng vi kiến trúc cốt lõi từ kiểm thử thông luồng cơ bản, truy xuất đa kích thước byte/word, "
        "xử lý xung đột đường ống (RAW hazard), cơ chế đẩy dòng bẩn Write-Back, thuật toán thay thế PLRU cho đến kiểm thử "
        "lấp đầy dung lượng cực hạn 8 KB."
    )
    r_tp.font.name = 'Times New Roman'
    r_tp.font.size = Pt(10.5)

    table_tp = doc.add_table(rows=9, cols=5)
    tp_headers = ["Mã Test", "Tính Năng Xác Minh", "Kịch Bản Kích Thích (Stimulus Scenario)", "Tiêu Chí Đạt (Pass Criteria)", "Trạng Thái"]
    for i, h in enumerate(tp_headers):
        table_tp.rows[0].cells[i].paragraphs[0].text = h

    tp_data = [
        ("DC-001", "Smoke Test & Read Burst", "Cold load 64b miss -> burst refill 8 beats 64b -> 2 warm load hit (cùng đ/chỉ và cùng line).", "Đúng dữ liệu; đúng 1 refill 8 beats; 2 lần sau hit 0 refill; 0 deadlock.", "HOÀN TẤT (PASS)"),
        ("DC-002", "Cacheline Word Offsets", "Quét đọc tuần tự toàn bộ 8 word 64b từ offset 0x00 đến 0x38 trong cùng 1 cacheline (Forward & Reverse).", "Đúng 1 refill ban đầu; toàn bộ 7 word sau hit 100%; dữ liệu khớp 100% Shadow Model.", "HOÀN TẤT (PASS)"),
        ("DC-003", "Store & Byte-Enables", "Ghi Store với mọi kích cỡ byte-strobe: 1B (sb), 2B (sh), 4B (sw), 8B (sd) trên các byte lane.", "Cập nhật chính xác từng byte theo mask; không làm sai lệch byte liền kề.", "CHỜ THỰC THI (Pending)"),
        ("DC-004", "RAW Data Hazard", "Kiểm tra 5 kịch bản Store -> Load cùng địa chỉ/cùng word (Hit, Back-to-Back, Partial Byte, Multi-Store, Cold Line).", "Đọc ra đúng dữ liệu mới nhất (bypass/hit qua CBUF); không đọc dữ liệu cũ; 0 memory write ở WB hit.", "HOÀN TẤT (PASS)"),
        ("DC-005", "Write-Back Dirty Eviction", "Ghi sửa đổi (Dirty) Line 1 Set S, sau đó truy cập Line 2 và Line 3 cùng Set S để ép thay thế.", "Line 1 bị đẩy ra Memory qua Write Channel (mem_req_write_*), bộ nhớ cập nhật.", "CHỜ THỰC THI (Pending)"),
        ("DC-006", "Clean Eviction", "Đọc Line 1 (Clean), đọc Line 2, sau đó truy cập Line 3 cùng Set S để ép thay thế.", "Line 1 sạch bị loại bỏ trực tiếp; KHÔNG phát sinh bất kỳ write transaction nào.", "CHỜ THỰC THI (Pending)"),
        ("DC-007", "PLRU Replacement Policy", "Kiểm tra cơ chế thay thế giả ngẫu nhiên PLRU trên cấu hình 2-Way Associative.", "Bit PLRU lật chính xác qua các lần truy cập Way 0 và Way 1 trong cùng Set.", "CHỜ THỰC THI (Pending)"),
        ("DC-008", "Full 8 KB Capacity Stress", "Quét lấp đầy toàn bộ 64 sets × 2 ways = 128 cache lines (8,192 bytes) liên tục.", "Toàn bộ 8 KB cư trú an toàn; Scoreboard xác nhận toàn vẹn 100% dữ liệu.", "CHỜ THỰC THI (Pending)")
    ]

    for r_idx, row_data in enumerate(tp_data):
        for c_idx, val in enumerate(row_data):
            cell = table_tp.rows[r_idx+1].cells[c_idx]
            cell.paragraphs[0].text = val
            if c_idx == 4:
                if "HOÀN TẤT" in val:
                    for run in cell.paragraphs[0].runs:
                        run.font.bold = True
                        run.font.color.rgb = RGBColor(0, 128, 0) # Green
                else:
                    for run in cell.paragraphs[0].runs:
                        run.font.bold = True
                        run.font.color.rgb = RGBColor(180, 100, 0) # Orange

    format_table(
        table_tp,
        [Inches(0.9), Inches(1.5), Inches(2.2), Inches(1.7), Inches(1.1)],
        [WD_ALIGN_PARAGRAPH.CENTER, WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.CENTER]
    )

    # Thêm phân cách trang nhẹ nhàng hoặc khoảng cách
    p_sep = doc.add_paragraph()
    p_sep.paragraph_format.space_before = Pt(8)
    p_sep.paragraph_format.space_after = Pt(8)

    # -------------------------------------------------------------------------
    # PHẦN 1: BÁO CÁO NGHIỆM THU HẠ TẦNG DC-R01 -> DC-R14
    # -------------------------------------------------------------------------
    add_styled_heading(doc, "I. BÁO CÁO NGHIỆM THU HẠ TẦNG VÀ CÁC ĐIỀU KIỆN TIÊN QUYẾT (DC-R01 → DC-R14)", 1)
    
    p_p1 = doc.add_paragraph()
    p_p1.paragraph_format.space_before = Pt(4)
    p_p1.paragraph_format.space_after = Pt(8)
    p_p1.paragraph_format.line_spacing = Pt(13)
    r_p1 = p_p1.add_run(
        "Trước khi triển khai các bài test chức năng, toàn bộ 14 hạng mục hạ tầng kỹ thuật (DC-R01 đến DC-R14) "
        "đã được rà soát, tái cấu trúc và xác minh mô phỏng sạch sẽ trên simulator QuestaSim 2023.3. Bảng 1 "
        "tổng hợp chi tiết kết quả nghiệm thu thực tế từng hạng mục."
    )
    r_p1.font.name = 'Times New Roman'
    r_p1.font.size = Pt(10.5)

    # Bảng 1: Tổng hợp DC-R01 -> DC-R14
    table1 = doc.add_table(rows=15, cols=5)
    t1_headers = ["Mã Task", "Hạng mục / Thành phần", "File Triển Khai", "Mục Tiêu & Tiêu Chí Kỹ Thuật", "Kết Quả Thực Tế"]
    for i, h in enumerate(t1_headers):
        table1.rows[0].cells[i].paragraphs[0].text = h

    t1_data = [
        ("DC-R01", "DUT Native Scaffold", "dcache_native_dut.svh", "Kết nối đầy đủ 57 ports, 19 types parameters tới u_dcache. Không có chân lơ lửng.", "PASS (Verified)"),
        ("DC-R02", "Dung lượng 8 KB Baseline", "dcache_tb_pkg.sv", "64 sets × 2 ways × 64B = 8,192 B. Khớp đặc tả luận văn Section 3.1.", "PASS (Verified)"),
        ("DC-R03", "Request & Memory Width", "dcache_tb_pkg.sv", "wordWidth=64b, clWords=8, reqWords=1, memDataWidth=64b (8 beats/burst).", "PASS (Verified)"),
        ("DC-R04", "MSHR & Memory ID", "dcache_tb_pkg.sv", "mshrSets=2, mshrWays=2 (4 entries). memIdWidth=4b (15 >= 4 entries).", "PASS (Verified)"),
        ("DC-R05", "Write Buffer Resources", "dcache_tb_pkg.sv", "wbufDirEntries=4, wbufDataEntries=4, wbufWords=1. Thỏa mãn ràng buộc WT/WB.", "PASS (Verified)"),
        ("DC-R06", "Flush Resources", "dcache_tb_pkg.sv", "flushEntries=2, flushFifoDepth=4. Thỏa mãn ràng buộc 2^(ID-1) >= flushEntries+1.", "PASS (Verified)"),
        ("DC-R07", "Behavioral SRAM Filelist", "dcache_rtl.f", "57 file RTL, tuyệt đối chỉ dùng behav SRAM, loại bỏ hoàn toàn blackbox.", "PASS (Verified)"),
        ("DC-R08", "ECC Include & Config", "dcache_rtl.f", "eccEn=0, eccScrubberEn=0. Biên dịch sạch OpenTitan SECDED, 0 instance active.", "PASS (Verified)"),
        ("DC-R09", "Requester BFM Native", "dcache_requester_bfm.svh", "Handshake Non-Blocking (<=), hold payload ổn định. Port 1 giữ valid=0.", "PASS (Verified)"),
        ("DC-R10", "Runtime Cfg & Reset", "dcache_cfg_driver.svh", "Lái 12 chân cfg_* không X/Z. Reset chờ FSM xóa sạch 64 directory sets.", "PASS (Verified)"),
        ("DC-R11", "Native Memory Model", "dcache_memory_model.svh", "Phản hồi burst INCR 8 beats 64b, sparse storage, kênh ghi độc lập có commit.", "PASS (Verified)"),
        ("DC-R12", "Scoreboard Port 0", "dcache_scoreboard.svh", "Theo dõi theo TID, đối chiếu shadow memory byte-accurate, bắt lỗi tự động.", "PASS (Verified)"),
        ("DC-R13", "Testbench DC-001", "tb_dc_001_smoke.sv", "Testbench chính thức kiểm thử Cold Miss -> 8-beat Refill -> Warm Hit.", "PASS (Verified)"),
        ("DC-R14", "Run Script & Waveform", "run_dc_001.do, dc_001.vcd", "Script chạy tự động Questa và xuất file dạng sóng dc_001.vcd (37.3 KB).", "PASS (Verified)")
    ]

    for r_idx, row_data in enumerate(t1_data):
        for c_idx, val in enumerate(row_data):
            table1.rows[r_idx+1].cells[c_idx].paragraphs[0].text = val

    format_table(
        table1,
        [Inches(0.9), Inches(1.5), Inches(1.6), Inches(2.2), Inches(1.0)],
        [WD_ALIGN_PARAGRAPH.CENTER, WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.CENTER]
    )

    # Phân tích phát hiện kỹ thuật đặc biệt (Deadlock refillFifoDepth)
    add_styled_heading(doc, "Phát hiện kỹ thuật quan trọng trong quá trình rà soát hạ tầng:", 3)
    p_bug = doc.add_paragraph()
    p_bug.paragraph_format.space_before = Pt(2)
    p_bug.paragraph_format.space_after = Pt(8)
    p_bug.paragraph_format.line_spacing = Pt(13)
    r_bug = p_bug.add_run(
        "• Lỗi Deadlock kiến trúc refillFifoDepth = 2: Trong mã nguồn gốc RTL (hpdcache_miss_handler.sv:705-722), "
        "metadata của gói phản hồi chỉ được nạp vào FIFO khi beat cuối cùng (mem_resp_r_last = 1) xuất hiện. "
        "Nếu cấu hình refillFifoDepth = 2 trong khi một cacheline cần 8 beats 64-bit, FIFO dữ liệu bị đầy ngay sau 2 beats, "
        "khiến bộ nhớ bị ngắt ready trong khi FSM lại mải chờ beat cuối cùng, dẫn đến TREO CỨNG (Deadlock) vĩnh viễn.\n"
        "• Giải pháp đã khắc phục: Đã điều chỉnh dcache_tb_pkg.sv lên refillFifoDepth = 8, giúp thông luồng dữ liệu 100% "
        "cho burst 8 beats của cấu hình 8 KB baseline."
    )
    r_bug.font.name = 'Times New Roman'
    r_bug.font.size = Pt(10)

    # -------------------------------------------------------------------------
    # PHẦN 2: BÁO CÁO KẾT QUẢ TESTCASE DC-001 (SMOKE TEST)
    # -------------------------------------------------------------------------
    add_styled_heading(doc, "II. KẾT QUẢ MÔ PHỎNG CHI TIẾT TESTCASE DC-001 (SMOKE TEST)", 1)

    p_dc001_intro = doc.add_paragraph()
    p_dc001_intro.paragraph_format.space_before = Pt(4)
    p_dc001_intro.paragraph_format.space_after = Pt(6)
    p_dc001_intro.paragraph_format.line_spacing = Pt(13)
    r_dc001_intro = p_dc001_intro.add_run(
        "Bài test DC-001 (Milestone M1) nhằm xác nhận đường truyền dữ liệu đọc cơ bản (Baseline Read Datapath) "
        "của HPDcache Native 8 KB. Trình tự bao gồm: Khởi tạo bảng thư mục Directory (64 sets), phát lệnh Cold Load "
        "đầu tiên gây Cache Miss kích hoạt nạp burst 8 beats từ bộ nhớ ngoài nạp vào Data SRAM, sau đó thực hiện 2 lần "
        "Warm Load liên tiếp (tại cùng địa chỉ và tại word lân cận trong cùng dòng) để chứng minh Cache Hit thành công "
        "với độ trễ tối ưu đúng 2 chu kỳ clock và 0 lần đọc bộ nhớ phụ trội."
    )
    r_dc001_intro.font.name = 'Times New Roman'
    r_dc001_intro.font.size = Pt(10.5)

    add_styled_heading(doc, "1. Lệnh thực thi mô phỏng và Danh mục Artifacts sinh ra:", 3)
    p_cmd_desc = doc.add_paragraph()
    p_cmd_desc.paragraph_format.space_before = Pt(2)
    p_cmd_desc.paragraph_format.space_after = Pt(4)
    r_cmd_desc = p_cmd_desc.add_run(
        "Mô phỏng có thể chạy linh hoạt qua kịch bản run_dc_001.do trên giao diện đồ họa QuestaSim GUI hoặc chế độ dòng lệnh Terminal:"
    )
    r_cmd_desc.font.name = 'Times New Roman'
    r_cmd_desc.font.size = Pt(10)

    add_log_box(doc, "GUI Mode  : do C:/KLTN/work/tb/dcache/run_dc_001.do\nBatch Mode: & \"C:\\intelFPGA\\23.1std\\questa_fse\\win64\\vsim.exe\" -c -do \"do C:/KLTN/work/tb/dcache/run_dc_001.do; quit -f\"")

    p_art_desc = doc.add_paragraph()
    p_art_desc.paragraph_format.space_before = Pt(4)
    p_art_desc.paragraph_format.space_after = Pt(4)
    r_art_desc = p_art_desc.add_run(
        "Sau khi thực thi, toàn bộ 4 thành phần kết quả (Artifacts) được tự động sinh ra đầy đủ tại C:\\KLTN\\work\\tb\\dcache\\:\n"
        "• dc_001_lib/ : Thư viện biên dịch nhị phân độc lập dành riêng cho testcase DC-001.\n"
        "• dc_001.log  : File nhật ký ghi lại toàn bộ chuỗi giao dịch đọc/ghi và thời gian mô phỏng (13.6 KB).\n"
        "• dc_001.wlf  : File dạng sóng gốc QuestaSim phục vụ mở lại trace waveform tức thì (122.8 KB).\n"
        "• dc_001.vcd  : File dạng sóng chuẩn IEEE 1800 VCD mở được trên mọi công cụ phân tích (251.5 KB)."
    )
    r_art_desc.font.name = 'Times New Roman'
    r_art_desc.font.size = Pt(10)

    add_styled_heading(doc, "2. Log mô phỏng thực tế (0 Errors, 0 Warnings):", 3)
    dc001_log = """# =======================================================
#    DC-001 SMOKE TEST START: Cold Miss -> Refill -> Hit
# =======================================================
# [STEP 1] Applying reset and waiting for directory initialization...
# [CHECK PASS @ 1005000 ns] Cache directory init complete
# [INFO] Expected pattern for 0x8000_1238: 0x25a5123880004862
# [INFO] Expected pattern for 0x8000_1220: 0x25a512208000487a
# 
# [STEP 2] Executing Cold Load at 0x8000_1238 (expecting Cache Miss)...
# [BUS_MON @ 1055000 ns] MEM_READ_REQ: Addr=0x80001200, Len=7 (8 beats), Id=0x0
# [BUS_MON @ 1095000 ns] MEM_READ_RESP: Data=0x25a512008000485a, Last=0, Id=0x0
# [BUS_MON @ 1105000 ns] MEM_READ_RESP: Data=0x25a5120880004852, Last=0, Id=0x0
# [BUS_MON @ 1115000 ns] MEM_READ_RESP: Data=0x25a512108000484a, Last=0, Id=0x0
# [BUS_MON @ 1125000 ns] MEM_READ_RESP: Data=0x25a5121880004842, Last=0, Id=0x0
# [BUS_MON @ 1135000 ns] MEM_READ_RESP: Data=0x25a512208000487a, Last=0, Id=0x0
# [BUS_MON @ 1145000 ns] MEM_READ_RESP: Data=0x25a5122880004872, Last=0, Id=0x0
# [BUS_MON @ 1155000 ns] MEM_READ_RESP: Data=0x25a512308000486a, Last=0, Id=0x0
# [BUS_MON @ 1165000 ns] MEM_READ_RESP: Data=0x25a5123880004862, Last=1, Id=0x0
# [BUS_MON @ 1255000 ns] CORE_RSP: Port=0, TID=0, Data=0x25a5123880004862
# [CHECK PASS @ 1255000 ns] Response TID matches request TID 0
# [CHECK PASS @ 1255000 ns] Response error flag is 0
# [CHECK PASS @ 1255000 ns] Response aborted flag is 0
# [CHECK PASS @ 1305000 ns] Cold load issued exactly 1 memory read request (got 1)
# [CHECK PASS @ 1305000 ns] Memory slave provided exactly 8 refill beats (got 8)
# [CHECK PASS @ 1305000 ns] Cold load data matches expected: got 0x25a5123880004862
# 
# [STEP 3] Executing Warm Load at same address 0x8000_1238 (expecting Cache Hit)...
# [BUS_MON @ 1335000 ns] CORE_RSP: Port=0, TID=1, Data=0x25a5123880004862
# [CHECK PASS @ 1335000 ns] Response TID matches request TID 1
# [CHECK PASS @ 1335000 ns] Response error flag is 0
# [CHECK PASS @ 1335000 ns] Response aborted flag is 0
# [CHECK PASS @ 1385000 ns] Warm load issued 0 new memory requests (total remains 1)
# [CHECK PASS @ 1385000 ns] Warm load data matches: got 0x25a5123880004862
# 
# [STEP 4] Executing Warm Load at adjacent word 0x8000_1220 in same line (expecting Cache Hit)...
# [BUS_MON @ 1415000 ns] CORE_RSP: Port=0, TID=2, Data=0x25a512208000487a
# [CHECK PASS @ 1415000 ns] Response TID matches request TID 2
# [CHECK PASS @ 1415000 ns] Response error flag is 0
# [CHECK PASS @ 1415000 ns] Response aborted flag is 0
# [CHECK PASS @ 1465000 ns] Adjacent word load issued 0 new memory requests (total remains 1)
# [CHECK PASS @ 1465000 ns] Adjacent word data matches: got 0x25a512208000487a
# [CHECK PASS @ 1465000 ns] Port 1 (Prefetcher) remained strictly idle (valid=0)
# 
# [STEP 5] Scoreboard accounting check...
# [DC-001] req=3 rsp=3 load_checked=3 errors=0
# [CHECK PASS @ 1565000 ns] Scoreboard reported 0 errors (got 0)
# [CHECK PASS @ 1565000 ns] All 3 requests completed: req=3, rsp=3
# 
# =======================================================
#    DC-001 SMOKE TEST EXECUTION SUMMARY                 
# =======================================================
#  - Cold Load Miss & 8-Beat Refill : PASS
#  - Warm Load Hit (Same Addr)     : PASS
#  - Adjacent Word Hit (Same Line) : PASS
#  - Total Refill Memory Requests  : 1 (Expected: 1)
#  - Total Refill Data Beats       : 8 (Expected: 8)
#  - Port 1 Isolation              : PASS (valid=0)
#  - Scoreboard Data Integrity     : PASS
# =======================================================
# >>> ALL DC-001 CHECKS PASSED SUCCESSFULLY! <<<
# Time: 1565 ns  Iteration: 1  Instance: /tb_dc_001_smoke
# Errors: 0, Warnings: 0"""
    add_log_box(doc, dc001_log)

    add_styled_heading(doc, "3. Bảng phân tích chi tiết các giai đoạn thực thi (Timeline Analysis):", 3)
    table2 = doc.add_table(rows=6, cols=5)
    t2_headers = ["Thời điểm (ns)", "Hành động Testbench", "Phản ứng của HPDcache", "Tín hiệu Bus / SRAM Quan sát", "Đánh giá"]
    for i, h in enumerate(t2_headers):
        table2.rows[0].cells[i].paragraphs[0].text = h

    t2_data = [
        ("0 - 1005", "Áp dụng reset rst_ni=0 (160 ns), sau đó deassert rst_ni=1 tại sườn âm.", "FSM bộ điều khiển quét xóa tuần tự 64 sets trong Directory SRAM.", "hpdcache_init_ready chuyển từ 0 lên 1 tại đúng thời điểm 1005 ns.", "PASS (Khởi động sạch)"),
        ("1015 - 1255", "Phát lệnh LOAD 64-bit tại 0x8000_1238 (TID=0) trên Port 0.", "Directory báo Miss (Set 8). MSHR phát yêu cầu đọc burst ra bộ nhớ ngoài tại 1055 ns.", "mem_req_read_valid_o=1, mem_req_addr=0x8000_1200, len=7. Nhận đủ 8 beats 64-bit từ 1095 - 1165 ns.", "PASS (Cold Miss 8-beat)"),
        ("1255", "Chờ dữ liệu nạp hoàn tất.", "Dữ liệu được ghi vào Data SRAM Way 0, Directory cập nhật Tag và trả về Port 0.", "core_rsp_valid_o[0]=1, rdata=0x25a5123880004862 (khớp 100% memory pattern, latency 24 cycles).", "PASS (Dữ liệu chính xác)"),
        ("1315 - 1335", "Phát lệnh LOAD thứ hai tại cùng địa chỉ 0x8000_1238 (TID=1).", "Tag so sánh trùng khớp trong Directory -> Báo Cache Hit ngay tại chu kỳ 2.", "core_rsp_valid_o[0]=1 sau đúng 2 chu kỳ (20 ns). KHÔNG PHÁT SINH request bộ nhớ (mm_rd_reqs=1).", "PASS (Warm Hit cùng địa chỉ)"),
        ("1395 - 1415", "Phát lệnh LOAD thứ ba tại 0x8000_1220 (word 4 trong cùng line 64B).", "Line 0x8000_1200 đã cư trú sẵn trong SRAM -> Báo Cache Hit (Spatial Locality).", "Trả rdata=0x25a512208000487a sau đúng 2 chu kỳ. 0 request bộ nhớ phụ trội (mm_rd_reqs=1).", "PASS (Warm Hit cùng line)")
    ]

    for r_idx, row_data in enumerate(t2_data):
        for c_idx, val in enumerate(row_data):
            table2.rows[r_idx+1].cells[c_idx].paragraphs[0].text = val

    format_table(
        table2,
        [Inches(1.0), Inches(1.8), Inches(1.8), Inches(1.9), Inches(0.9)],
        [WD_ALIGN_PARAGRAPH.CENTER, WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.CENTER]
    )

    add_styled_heading(doc, "4. Bảng thông số đo đạc hiệu năng của DC-001:", 3)
    table3 = doc.add_table(rows=7, cols=3)
    t3_headers = ["Thông số đo lường (Metric)", "Giá trị đo đạc thực tế", "Ý nghĩa trong thiết kế L1 Cache"]
    for i, h in enumerate(t3_headers):
        table3.rows[0].cells[i].paragraphs[0].text = h

    t3_data = [
        ("Thời gian khởi tạo Directory SRAM", "84.5 chu kỳ xung nhịp (845 ns)", "Xóa cờ hợp lệ (valid bit) của 64 sets sau khi nhả reset trước khi nhận truy cập."),
        ("Độ trễ xử lý Cold Miss (Miss Latency)", "24 chu kỳ xung nhịp (240 ns)", "Bao gồm phát hiện miss, trễ DRAM (3 cycles), truyền 8 beats và ghi SRAM."),
        ("Độ trễ xử lý Cache Hit (Hit Latency)", "2 chu kỳ xung nhịp (20 ns)", "Đọc trực tiếp từ Data SRAM nội bộ theo chuẩn pipeline 2 tầng tối ưu của L1 Cache."),
        ("Số yêu cầu đọc ra Bus ngoài (Mem Reqs)", "Đúng 1 request (0x8000_1200)", "Khẳng định cơ chế Cache Hit triệt tiêu 100% truy cập ngoài không cần thiết."),
        ("Kích thước gói Refill Line", "8 beats × 64-bit = 512-bit (64 B)", "Nạp toàn vẹn một cache line hoàn chỉnh chỉ trong 1 giao dịch burst liên tục."),
        ("Trạng thái Port 1 (Prefetcher)", "valid = 0 (Cách ly hoàn toàn)", "Đảm bảo baseline không bị nhiễu bởi các cơ chế dự đoán chưa kích hoạt.")
    ]

    for r_idx, row_data in enumerate(t3_data):
        for c_idx, val in enumerate(row_data):
            table3.rows[r_idx+1].cells[c_idx].paragraphs[0].text = val

    format_table(
        table3,
        [Inches(2.4), Inches(2.3), Inches(2.6)],
        [WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.CENTER, WD_ALIGN_PARAGRAPH.LEFT]
    )

    add_styled_heading(doc, "5. Phân tích dạng sóng chuyên sâu (Waveform Trace qua file dc_001.wlf):", 3)
    p_wave_desc = doc.add_paragraph()
    p_wave_desc.paragraph_format.space_before = Pt(4)
    p_wave_desc.paragraph_format.space_after = Pt(4)
    r_wave_desc = p_wave_desc.add_run(
        "Dạng sóng mô phỏng trong file dc_001.wlf được phân nhóm theo 7 vùng tín hiệu trực quan:\n"
        "• Nhóm 1 (CLOCK & RESET): Tín hiệu clk_i (chu kỳ 10 ns), rst_ni nhảy lên 1 tại 160 ns. Cờ hpdcache_init_ready "
        "nhảy từ 0 lên 1 tại đúng mốc 1005 ns, xác nhận FSM hoàn tất xóa sạch 64 set.\n"
        "• Nhóm 2 (CORE REQUEST PORT 0): Tại 1015 ns, core_req_valid_i[0]=1, addr_tag=0x80001, addr_offset=0x238, op=LOAD, "
        "tid=0. Tín hiệu core_req_ready_o[0]=1 xác nhận Cache nhận lệnh ngay tại chu kỳ kế tiếp.\n"
        "• Nhóm 3 (CORE RESPONSE PORT 0): Tại 1255 ns (Cold Miss Refill), 1335 ns (Warm Hit 1) và 1415 ns (Warm Hit 2), "
        "core_rsp_valid_o[0] nhấp nhô mức 1 kèm dữ liệu rdata[0] tương ứng, tid trùng khớp 0, 1, 2 và error=0.\n"
        "• Nhóm 4 & 5 (MEMORY REFILL CHANNELS): mem_req_read_valid_o kích hoạt tại 1055 ns với mem_req_addr=0x8000_1200 và "
        "mem_req_len=7. Từ 1095 ns đến 1165 ns, 8 beats dữ liệu nạp liên tục với mem_resp_r_last=1 chốt tại beat thứ 8.\n"
        "• Nhóm 6 (WRITE CHANNEL STATUS): mem_req_write_valid_o giữ mức 0 xuyên suốt 1565 ns, chứng minh bài test đọc không hề phát sinh ghi nhầm.\n"
        "• Nhóm 7 (VERIFICATION METRICS): Các bộ đếm Scoreboard hiển thị trực quan: mm_rd_reqs=1, mm_rd_beats=8, sb_n_req=3, sb_n_rsp=3, fails=0."
    )
    r_wave_desc.font.name = 'Times New Roman'
    r_wave_desc.font.size = Pt(10)

    p_redline_box = doc.add_paragraph()
    p_redline_box.paragraph_format.space_before = Pt(4)
    p_redline_box.paragraph_format.space_after = Pt(6)
    r_redline_box = p_redline_box.add_run(
        "Giải thích kỹ thuật về hiện tượng 'Vạch đỏ (Red Line)' và cơ chế Xả bộ đệm (Buffer Flush):\n"
        "1. Nguyên nhân vạch đỏ: Trong QuestaSim, màu đỏ thể hiện logic 'x (Unknown/chưa khởi tạo). Trong bài DC-001 đọc thuần túy, "
        "kênh ghi mem_req_write_o và dữ liệu phản hồi khi valid=0 không được RTL lái dữ liệu nên mang giá trị 'x. "
        "Nếu add nguyên struct tổng hợp thì Questa sẽ vẽ đường đỏ. Kịch bản run_dc_001.do mới đã bóc tách rõ từng trường (valid, ready, "
        "addr, rdata, tid) và phân màu sắc (Xanh, Vàng, Cyan, Cam), loại bỏ hoàn toàn các vạch đỏ gây hiểu nhầm.\n"
        "2. Cơ chế tạo file WLF/VCD: Do simulator dùng cơ chế đệm RAM khi đang mở (-onfinish stop), file trên đĩa sẽ hiển thị 0 KB "
        "cho tới khi có lệnh flush. Bằng việc bổ sung $dumpflush; trong SystemVerilog và dataset flush sim trong file .do, "
        "các file dc_001.wlf (122.8 KB) và dc_001.vcd (251.5 KB) luôn được xả đệm đầy đủ ra đĩa cứng ngay khi kết thúc mô phỏng."
    )
    r_redline_box.font.name = 'Times New Roman'
    r_redline_box.font.size = Pt(9.5)
    r_redline_box.font.italic = True

    add_styled_heading(doc, "6. Đối chiếu các đoạn code thực thi trong file nguồn (Code Mapping):", 3)
    table_code = doc.add_table(rows=6, cols=3)
    tc_headers = ["Sự kiện / Tính năng kiểm thử", "File nguồn & Vị trí dòng code", "Chức năng kỹ thuật chi tiết"]
    for i, h in enumerate(tc_headers):
        table_code.rows[0].cells[i].paragraphs[0].text = h

    tc_data = [
        ("Tạo Clock & Reset", "tb_dc_001_smoke.sv:14-25\ndcache_cfg_driver.svh:65-87", "always #5 clk = ~clk; apply_reset_and_wait_ready() giữ rst_ni=0 trong 16 chu kỳ và đợi 64 chu kỳ xóa 64 set."),
        ("Phát lệnh Đọc (do_load)", "tb_dc_001_smoke.sv:41-57\ndcache_requester_bfm.svh:31-100", "Đóng gói cấu trúc hpdcache_req_t (addr, op=LOAD, size=8B, tid) và kiểm tra bắt tay handshake với Core Port 0."),
        ("Memory Refill 8 Beats", "dcache_memory_model.svh:66-115", "Hàm mm_drive_rd_beat() tự động sinh 8 beat 64-bit liên tiếp từ địa chỉ đầu dòng (căn chỉnh 64B) và chốt cờ mem_resp_r_last=1."),
        ("Kiểm tra Temporal & Spatial Hit", "tb_dc_001_smoke.sv:103-118", "Gọi do_load tại cùng địa chỉ (108) và word lân cận (116); kiểm tra chk(mm_rd_reqs == 1) xác nhận 0 memory request phụ trội."),
        ("Scoreboard & Xả đệm Waveform", "tb_dc_001_smoke.sv:123-150\ndcache_scoreboard.svh:44-75", "sb_check_final(\"DC-001\") đối chiếu shadow memory; gọi $dumpflush; và $finish; an toàn tại 1565 ns.")
    ]

    for r_idx, row_data in enumerate(tc_data):
        for c_idx, val in enumerate(row_data):
            table_code.rows[r_idx+1].cells[c_idx].paragraphs[0].text = val

    format_table(
        table_code,
        [Inches(2.2), Inches(2.3), Inches(2.8)],
        [WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.LEFT]
    )

    add_styled_heading(doc, "III. KẾT QUẢ CHI TIẾT TESTCASE DC-002: CACHELINE WORD OFFSETS SWEEP", 1)

    p_dc002_desc = doc.add_paragraph()
    p_dc002_desc.paragraph_format.space_before = Pt(4)
    p_dc002_desc.paragraph_format.space_after = Pt(8)
    p_dc002_desc.paragraph_format.line_spacing = Pt(13)
    r_dc002_desc = p_dc002_desc.add_run(
        "Testcase DC-002 kiểm tra tính chính xác tuyệt đối của cơ chế giải mã và định địa chỉ các word 64-bit nội bộ "
        "trong một dòng cache (64 bytes = 8 words × 64-bit). Bài kiểm thử gồm 2 pha độc lập:\n"
        "• Pha 1 (Forward Sweep trên Line A 0x8000_2000): Cold Miss tại Word 0 (offset 0x00) kích hoạt nạp burst 8 beats (64B). "
        "Sau đó quét đọc tuần tự 7 word còn lại (offset 0x08 đến 0x38). Yêu cầu toàn bộ 7 word sau phải HIT 100% tại Data SRAM.\n"
        "• Pha 2 (Non-zero Start & Reverse Sweep trên Line B 0x8000_4400): Kích hoạt Cold Miss bắt đầu từ giữa dòng (Word 5, offset 0x28). "
        "DUT phải nạp đúng burst căn chỉnh đầu dòng (0x8000_4400, len=7). Sau đó quét ngược toàn bộ các word còn lại (Word 7, 6, 4, 3, 2, 1, 0) "
        "để xác nhận cơ chế hit theo thứ tự truy cập bất kỳ."
    )
    r_dc002_desc.font.name = 'Times New Roman'
    r_dc002_desc.font.size = Pt(10.5)

    add_styled_heading(doc, "1. Bảng thông số đo đạc hiệu năng của DC-002:", 3)
    table_dc002_m = doc.add_table(rows=7, cols=3)
    t_dc002_m_headers = ["Thông số đo lường (Metric)", "Giá trị đo đạc thực tế", "Đánh giá & Ý nghĩa vi kiến trúc"]
    for i, h in enumerate(t_dc002_m_headers):
        table_dc002_m.rows[0].cells[i].paragraphs[0].text = h

    t_dc002_m_data = [
        ("Tổng thời gian mô phỏng", "2,325 ns (232.5 cycles @ 100MHz)", "Hoàn thành 16 lượt load, 2 lần refill burst 8 beats."),
        ("Tổng số lượt truy cập CPU (Load requests)", "16 requests (8 Line A + 8 Line B)", "Bao phủ đầy đủ 100% 8 word offsets trên 2 dòng cache độc lập."),
        ("Số lần Cache Miss (Refill)", "2 lần (1 Line A + 1 Line B)", "Đúng 1 lần nạp ban đầu cho mỗi dòng cache."),
        ("Số lần Cache Hit nội dòng", "14 lần (7 Line A + 7 Line B)", "Tỷ lệ Hit nội dòng đạt 87.5% (14/16 lượt truy cập)."),
        ("Tổng số beat dữ liệu Refill từ bộ nhớ", "16 beats (2 × 8 beats 64-bit)", "Mỗi dòng nạp trọn vẹn 64 bytes chỉ qua 1 giao dịch burst duy nhất."),
        ("Số lỗi dữ liệu Scoreboard (sb_err_cnt)", "0 lỗi (16/16 loads khớp 100%)", "Xác nhận tính toàn vẹn dữ liệu qua Reference Shadow Model.")
    ]

    for r_idx, row_data in enumerate(t_dc002_m_data):
        for c_idx, val in enumerate(row_data):
            table_dc002_m.rows[r_idx+1].cells[c_idx].paragraphs[0].text = val

    format_table(
        table_dc002_m,
        [Inches(2.4), Inches(2.3), Inches(2.6)],
        [WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.CENTER, WD_ALIGN_PARAGRAPH.LEFT]
    )

    add_styled_heading(doc, "2. Trích xuất Transcript log chạy thực tế trên QuestaSim 2023.3 (DC-002):", 3)
    dc002_log = """# =======================================================
#    DC-002 TEST START: Cacheline Word Offsets Sweep     
# =======================================================
# [STEP 1] Applying reset and waiting for directory initialization...
# [CHECK PASS @ 1005000 ns] Cache directory init complete
# [PART 1] Line A: 0x80002000 forward sweep (offsets 0x00..0x38)
# [BUS_MON @ 1055000 ns] MEM_READ_REQ: Addr=0x80002000, Len=7 (8 beats), Id=0x0
# [BUS_MON @ 1095000 ns] MEM_READ_RESP: Data=0x25a5200080007a5a, Last=0, Id=0x0
# ...
# [CHECK PASS @ 1275000 ns] Part 1 Cold Miss: Issued exactly 1 memory request (got 1)
# [CHECK PASS @ 1275000 ns] Part 1 Cold Miss: Received exactly 8 refill beats (got 8)
# [CHECK PASS @ 1325000 ns] Word 1 (0x08): Mem read requests strictly unchanged at 1 (got 1)
# [CHECK PASS @ 1355000 ns] Word 2 (0x10): Mem read requests strictly unchanged at 1 (got 1)
# [CHECK PASS @ 1385000 ns] Word 3 (0x18): Mem read requests strictly unchanged at 1 (got 1)
# [CHECK PASS @ 1415000 ns] Word 4 (0x20): Mem read requests strictly unchanged at 1 (got 1)
# [CHECK PASS @ 1445000 ns] Word 5 (0x28): Mem read requests strictly unchanged at 1 (got 1)
# [CHECK PASS @ 1475000 ns] Word 6 (0x30): Mem read requests strictly unchanged at 1 (got 1)
# [CHECK PASS @ 1505000 ns] Word 7 (0x38): Mem read requests strictly unchanged at 1 (got 1)
# [PART 2] Line B: 0x80004400 non-zero start (0x28) & reverse sweep
# [BUS_MON @ 1555000 ns] MEM_READ_REQ: Addr=0x80004400, Len=7 (8 beats), Id=0x0
# [CHECK PASS @ 1775000 ns] Part 2 Cold Miss: Total memory requests = 2 (got 2)
# [CHECK PASS @ 1775000 ns] Part 2 Cold Miss: Total refill beats = 16 (got 16)
# [CHECK PASS @ 1875000 ns] Reverse Word 7: Mem read requests strictly unchanged at 2 (got 2)
# ...
# [CHECK PASS @ 2225000 ns] Reverse Word 0: Mem read requests strictly unchanged at 2 (got 2)
# [PART 3] Scoreboard Final Check for DC-002
# [DC-002] req=16 rsp=16 load_checked=16 errors=0
# [CHECK PASS @ 2325000 ns] Scoreboard reported 0 errors (got 0)
# =======================================================
#    DC-002 TEST EXECUTION SUMMARY                       
# =======================================================
#  - Line A Forward Sweep (Offsets 0x00..0x38) : PASS (1 Miss + 7 Hits)
#  - Line B Reverse Sweep (Non-zero start 0x28): PASS (1 Miss + 7 Hits)
#  - Total Cacheline Refills Issued            : 2 (Expected: 2)
#  - Total Refill Beats Received               : 16 (Expected: 16)
#  - Total Load Transactions Verified          : 16 / 16
#  - Overall Scoreboard Errors                 : 0
# =======================================================
# >>> ALL DC-002 CHECKS PASSED SUCCESSFULLY! <<<
# Time: 2325 ns  Iteration: 1  Instance: /tb_dc_002_word_offsets
# Errors: 0, Warnings: 0"""
    add_log_box(doc, dc002_log)

    # -------------------------------------------------------------------------
    # PHẦN 4: KẾT QUẢ CHI TIẾT TESTCASE DC-004: READ-AFTER-WRITE (RAW) HAZARD
    # -------------------------------------------------------------------------
    add_styled_heading(doc, "IV. KẾT QUẢ CHI TIẾT TESTCASE DC-004: READ-AFTER-WRITE (RAW) DATA HAZARD", 1)

    p_dc004_desc = doc.add_paragraph()
    p_dc004_desc.paragraph_format.space_before = Pt(4)
    p_dc004_desc.paragraph_format.space_after = Pt(8)
    p_dc004_desc.paragraph_format.line_spacing = Pt(13)
    r_dc004_desc = p_dc004_desc.add_run(
        "Testcase DC-004 xác minh cơ chế bảo đảm tính toàn vẹn dữ liệu khi xảy ra xung đột Read-After-Write (RAW hazard) "
        "giữa các lệnh trong pipeline của bộ nhớ đệm L1 Data Cache. Bài test đánh giá toàn diện 5 kịch bản nguy hiểm nhất:\n"
        "• Kịch bản 1 (Standard RAW on Cache Hit): Store ghi dữ liệu mới vào line có sẵn trong cache, ngay lập tức Load đọc lại. "
        "Xác nhận Load nhận đúng dữ liệu mới, không đọc phải dữ liệu cũ từ bộ nhớ, không phát sinh memory write (Write-Back mode).\n"
        "• Kịch bản 2 (Back-to-Back Pipelined RAW): Store và Load được phát liên tiếp ở hai chu kỳ xung nhịp liền kề (valid nối tiếp) "
        "mà không chờ phản hồi Store. Đánh giá cơ chế chuyển tiếp (forwarding/bypass) hoặc stall tự động của Coalesce Buffer (CBUF).\n"
        "• Kịch bản 3 (Partial Byte-Enables RAW): Store chỉ sửa đổi 4 byte giữa (bytes [5:2] = 0xDEADBEEF, be=8'h3C), sau đó Load "
        "đọc toàn bộ 64-bit để xác nhận các byte không ghi ([1:0] và [7:6]) được bảo toàn nguyên vẹn 100%.\n"
        "• Kịch bản 4 (Multi-Store Overwrite RAW): 3 lệnh Store liên tiếp ghi đè từng phần lên cùng một word, sau đó Load kiểm tra "
        "tổ hợp byte mask cuối cùng (0x99AA_BBBB_1234_5678).\n"
        "• Kịch bản 5 (RAW on Cold Line / Write-Allocate): Store vào một địa chỉ chưa nạp vào cache. Xác nhận DUT kích hoạt Write-Allocate "
        "(nạp 8 beats từ memory vào CBUF), sau đó Load đọc ra đúng giá trị mới và các word lân cận giữ nguyên nội dung bộ nhớ."
    )
    r_dc004_desc.font.name = 'Times New Roman'
    r_dc004_desc.font.size = Pt(10.5)

    add_styled_heading(doc, "1. Bảng thông số đo đạc hiệu năng của DC-004:", 3)
    table_dc004_m = doc.add_table(rows=7, cols=3)
    t_dc004_m_headers = ["Thông số đo lường (Metric)", "Giá trị đo đạc thực tế", "Đánh giá & Ý nghĩa vi kiến trúc"]
    for i, h in enumerate(t_dc004_m_headers):
        table_dc004_m.rows[0].cells[i].paragraphs[0].text = h

    t_dc004_m_data = [
        ("Tổng thời gian mô phỏng", "2,115 ns (211.5 cycles @ 100MHz)", "Hoàn thành 14 CPU transactions qua 5 kịch bản RAW phức tạp."),
        ("Tổng số CPU transactions hoàn tất", "14 transactions (7 Stores + 7 Loads)", "100% requests nhận response chính xác với TID tương ứng."),
        ("Số lần đối chiếu Shadow Model", "7 lần kiểm tra Load 64-bit", "Scoreboard xác nhận khớp byte-accurate 100% (0 errors)."),
        ("Số giao dịch ghi bộ nhớ ngoài (mem_wr_reqs)", "0 requests", "Chứng minh chính sách Write-Back lưu trú dữ liệu bẩn an toàn trong SRAM."),
        ("Số lần nạp bộ nhớ ngoài (mem_rd_reqs)", "2 requests (1 Warmup + 1 Write-Allocate)", "Write miss tự động kích hoạt nạp line 64B từ bộ nhớ ngoài."),
        ("Độ trễ xử lý Back-to-Back RAW", "Thông suốt, không deadlock", "Cơ chế CBUF forwarding/pipelining hoạt động hoàn hảo.")
    ]

    for r_idx, row_data in enumerate(t_dc004_m_data):
        for c_idx, val in enumerate(row_data):
            table_dc004_m.rows[r_idx+1].cells[c_idx].paragraphs[0].text = val

    format_table(
        table_dc004_m,
        [Inches(2.4), Inches(2.3), Inches(2.6)],
        [WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.CENTER, WD_ALIGN_PARAGRAPH.LEFT]
    )

    add_styled_heading(doc, "2. Trích xuất Transcript log chạy thực tế trên QuestaSim 2023.3 (DC-004):", 3)
    dc004_log = """# =======================================================
#    DC-004 TEST START: Read-After-Write (RAW) Hazard    
# =======================================================
# [STEP 1] Applying reset and waiting for directory initialization...
# [CHECK PASS @ 1005000 ns] Cache directory init complete
# [WARMUP] Bringing line 0x8000_3000 into cache via Cold Load Word 0...
# [BUS_MON @ 1055000 ns] MEM_READ_REQ: Addr=0x80003000, Len=7, Id=0x0
# [SCENARIO 1] Standard RAW on Cache Hit (0x8000_3000)
# --> Step 1.1: Store new value 0x1122334455667788 to 0x80003000...
# [CHECK PASS @ 1325000 ns] Store response TID matches 1
# --> Step 1.2: Load immediately from 0x80003000 (RAW verification)...
# [CHECK PASS @ 1375000 ns] Scenario 1 RAW PASS: got 0x1122334455667788 (matches written value)
# [CHECK PASS @ 1375000 ns] Scenario 1: Verified Load did NOT return stale memory data
# [CHECK PASS @ 1375000 ns] Scenario 1: In WB mode, Store Hit issued 0 memory write requests
# [SCENARIO 2] Back-to-Back Pipelined RAW (0x8000_3008)
# --> Step 2.1: Driving Store and Load back-to-back without idle cycles...
# [CHECK PASS @ 1445000 ns] Scenario 2 B2B RAW PASS: got 0xa1b2c3d4e5f60718
# [SCENARIO 3] Partial Byte-Enables RAW (0x8000_3010)
# --> Step 3.2: Store 0xDEADBEEF to bytes [5:2] (be = 8'h3C)...
# [CHECK PASS @ 1525000 ns] Scenario 3 Partial RAW PASS: got 0x25a5deadbeef6a4a
# [CHECK PASS @ 1525000 ns] Scenario 3: Bytes [1:0] strictly preserved
# [CHECK PASS @ 1525000 ns] Scenario 3: Bytes [7:6] strictly preserved
# [SCENARIO 4] Multi-Store Overwrite RAW (0x8000_3018)
# [CHECK PASS @ 1675000 ns] Scenario 4 Multi-Store RAW PASS: got 0x99aabbbb12345678
# [SCENARIO 5] RAW on Cold Line (Write Miss / Write-Allocate)
# --> Step 5.1: Cold Store to unallocated line 0x80007000...
# [BUS_MON @ 1725000 ns] MEM_READ_REQ: Addr=0x80007000, Len=7, Id=0x0
# [CHECK PASS @ 1905000 ns] Scenario 5: Write allocate triggered memory refill (total rd_reqs=2)
# [CHECK PASS @ 1965000 ns] Scenario 5 Cold Store RAW PASS: got 0xcafef00dfeedcafe
# [CHECK PASS @ 2015000 ns] Scenario 5 Adjacent Word PASS: got 0x25a5700880002a52
# [SCENARIO 6] Scoreboard Final Check for DC-004
# [DC-004] req=14 rsp=14 load_checked=7 errors=0
# [CHECK PASS @ 2115000 ns] Scoreboard reported 0 errors (got 0)
# =======================================================
#    DC-004 TEST EXECUTION SUMMARY                       
# =======================================================
#  - Scenario 1 (Hit RAW Same Word)             : PASS
#  - Scenario 2 (Back-to-Back Pipelined RAW)    : PASS
#  - Scenario 3 (Partial Byte-Enables RAW)      : PASS
#  - Scenario 4 (Multi-Store Overwrite RAW)     : PASS
#  - Scenario 5 (Cold Line Write-Allocate RAW)  : PASS
#  - Total CPU Transactions Completed           : req=14, rsp=14
#  - Total Load Verifications Checked           : 7
#  - Scoreboard Data Integrity Check            : PASS (0 errors)
# =======================================================
# >>> ALL DC-004 CHECKS PASSED SUCCESSFULLY! <<<
# Time: 2115 ns  Iteration: 1  Instance: /tb_dc_004_raw_hazard
# Errors: 0, Warnings: 0"""
    add_log_box(doc, dc004_log)

    # -------------------------------------------------------------------------
    # PHẦN 5: BẢNG THEO DÕI VÀ KẾ HOẠCH TRIỂN KHAI CÁC TESTCASE CÒN LẠI
    # -------------------------------------------------------------------------
    add_styled_heading(doc, "V. BẢNG THEO DÕI VÀ KẾ HOẠCH TRIỂN KHAI CÁC TESTCASE CÒN LẠI", 1)

    p_p5 = doc.add_paragraph()
    p_p5.paragraph_format.space_before = Pt(4)
    p_p5.paragraph_format.space_after = Pt(8)
    p_p5.paragraph_format.line_spacing = Pt(13)
    r_p5 = p_p5.add_run(
        "Sau khi hoàn thành xuất sắc 3 bài test trọng điểm DC-001 (Smoke), DC-002 (Word Offsets) và DC-004 (RAW Hazard), "
        "tiến độ kiểm thử L1 Data Cache đã đạt 3/8 testcases (37.5% tổng số testcases chức năng M2). Các bài test còn lại "
        "(DC-003, DC-005, DC-006, DC-007, DC-008) tiếp tục được thực hiện cuốn chiếu theo kế hoạch tập trung trong ngày hôm nay."
    )
    r_p5.font.name = 'Times New Roman'
    r_p5.font.size = Pt(10.5)

    table5 = doc.add_table(rows=9, cols=5)
    t5_headers = ["Mã Test", "Tên Bài Test", "Mục Tiêu & Kịch Bản Kiểm Thử", "Tiêu Chí Nghiệm Thu", "Trạng Thái"]
    for i, h in enumerate(t5_headers):
        table5.rows[0].cells[i].paragraphs[0].text = h

    t5_data = [
        ("DC-001", "Smoke Test & Burst Refill", "Đọc 64-bit miss gây refill 8 beats, sau đó đọc lại cùng địa chỉ và cùng line.", "1 refill 8 beats, 2 lần sau hit, 0 memory req phụ trội, data đúng.", "HOÀN TẤT (PASS)"),
        ("DC-002", "Cacheline Word Offsets Sweep", "Quét đọc tuần tự toàn bộ 8 word 64-bit (offset 0x00 đến 0x38) trên 2 line (Forward & Reverse).", "Chỉ sinh 2 lần refill ban đầu; 14 lần sau đều Hit 100%; Scoreboard khớp 16/16 loads.", "HOÀN TẤT (PASS)"),
        ("DC-003", "Store & Byte-Enables (1B/2B/4B/8B)", "Thực hiện ghi Store với các kích thước sb (1B), sh (2B), sw (4B), sd (8B) trên các byte lane.", "Dữ liệu được cập nhật chính xác theo byte mask, không ghi đè byte lân cận.", "CHỜ THỰC THI (Pending)"),
        ("DC-004", "Read-After-Write (RAW Hazard)", "Kiểm tra 5 kịch bản Store -> Load cùng địa chỉ/word (Hit, B2B, Partial, Multi-Store, Cold Line).", "Đọc ra đúng dữ liệu mới nhất; không đọc dữ liệu cũ; 0 memory write ở WB hit; 0 deadlock.", "HOÀN TẤT (PASS)"),
        ("DC-005", "Write-Back Dirty Eviction", "Ghi sửa đổi (Dirty) Line 1 Set S, sau đó truy cập Line 2 và Line 3 cùng Set S để ép thay thế.", "Line 1 bị đẩy ra Memory qua Write Channel (mem_req_write_*), cập nhật bộ nhớ.", "CHỜ THỰC THI (Pending)"),
        ("DC-006", "Clean Eviction", "Đọc Line 1 (Clean), đọc Line 2, sau đó truy cập Line 3 cùng Set S để ép thay thế.", "Line 1 sạch bị loại bỏ trực tiếp, KHÔNG sinh ra bất kỳ giao dịch ghi bộ nhớ nào.", "CHỜ THỰC THI (Pending)"),
        ("DC-007", "PLRU Replacement Policy", "Kiểm tra cơ chế thay thế giả ngẫu nhiên PLRU trên cấu hình 2-Way Associative.", "Bit PLRU lật chính xác qua các lần truy cập Way 0 và Way 1 trong Set.", "CHỜ THỰC THI (Pending)"),
        ("DC-008", "Full Capacity 8 KB Stress", "Quét lấp đầy toàn bộ 64 sets × 2 ways = 128 cache lines (8,192 bytes).", "Toàn bộ 8 KB lưu trú an toàn trong SRAM, kiểm tra toàn vẹn dữ liệu qua Scoreboard.", "CHỜ THỰC THI (Pending)")
    ]

    for r_idx, row_data in enumerate(t5_data):
        for c_idx, val in enumerate(row_data):
            cell = table5.rows[r_idx+1].cells[c_idx]
            cell.paragraphs[0].text = val
            if c_idx == 4:
                if "HOÀN TẤT" in val:
                    for run in cell.paragraphs[0].runs:
                        run.font.bold = True
                        run.font.color.rgb = RGBColor(0, 128, 0) # Green
                else:
                    for run in cell.paragraphs[0].runs:
                        run.font.bold = True
                        run.font.color.rgb = RGBColor(180, 100, 0) # Orange

    format_table(
        table5,
        [Inches(0.9), Inches(1.5), Inches(2.2), Inches(1.7), Inches(1.1)],
        [WD_ALIGN_PARAGRAPH.CENTER, WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.LEFT, WD_ALIGN_PARAGRAPH.CENTER]
    )

    # -------------------------------------------------------------------------
    # PHẦN 6: KẾT LUẬN & ĐỊNH HƯỚNG BƯỚC TIẾP THEO
    # -------------------------------------------------------------------------
    add_styled_heading(doc, "VI. KẾT LUẬN & ĐỊNH HƯỚNG BƯỚC TIẾP THEO", 1)

    p_end = doc.add_paragraph()
    p_end.paragraph_format.space_before = Pt(8)
    p_end.paragraph_format.space_after = Pt(4)
    r_end = p_end.add_run(
        "KẾT LUẬN NGHIỆM THU ĐỢT 1 (DC-001, DC-002, DC-004):\n"
        "1. Hạ tầng kiểm thử tự động (Requester BFM, Dual-channel Memory Model, Reference Shadow Scoreboard) chứng minh tính chính xác và ổn định tuyệt đối qua hơn 30 CPU transactions phức tạp.\n"
        "2. Toàn bộ các cơ chế vi kiến trúc trọng yếu của HPDcache (Cold burst refill 8 beats, intra-line word addressing, pipeline store forwarding, partial byte-masking, write-allocate) đều đã được xác minh thực tế 100% trên phần mềm mô phỏng công nghiệp QuestaSim 2023.3.\n"
        "3. Bước kế tiếp: Tiếp tục triển khai Gói 2 gồm DC-003 (Store & Byte-Enables sb/sh/sw/sd) và DC-006 (Clean Eviction - 0 memory write) để hoàn thành trọn vẹn mục tiêu Milestone M2."
    )
    r_end.font.name = 'Times New Roman'
    r_end.font.size = Pt(10.5)

    # Lưu file Word
    out_dir = r"C:\KLTN\main"
    out_path = os.path.join(out_dir, "KẾT QUẢ MÔ PHỎNG CÁC TESTCASE DCACHE.docx")
    try:
        doc.save(out_path)
        print(f"Successfully generated Word document: {out_path} ({os.path.getsize(out_path)} bytes)")
    except PermissionError:
        out_path_alt = os.path.join(out_dir, "KẾT QUẢ MÔ PHỎNG CÁC TESTCASE DCACHE_updated.docx")
        doc.save(out_path_alt)
        print(f"File locked by MS Word. Saved to alternate path: {out_path_alt} ({os.path.getsize(out_path_alt)} bytes)")

if __name__ == '__main__':
    main()
