import domino_pkg::*;
module domino_mht_ram #(
    parameter int unsigned TAG_W = TAG_WIDTH
) (
    input  logic                   clk_i,
    input  logic                   rst_ni,
    
    // Cổng Đọc (Tra cứu dự đoán kèm đối chiếu Tag)
    input  logic                   read_en_i,
    input  logic [INDEX_WIDTH-1:0] read_idx_i,
    input  logic [TAG_W-1:0]       read_tag_i,
    output logic                   read_valid_o,
    output logic [ADDR_WIDTH-1:0]  read_data_o,
    
    // Cổng Ghi (Cập nhật lịch sử mới kèm Tag)
    input  logic                   write_en_i,
    input  logic [INDEX_WIDTH-1:0] write_idx_i,
    input  logic [TAG_W-1:0]       write_tag_i,
    input  logic [ADDR_WIDTH-1:0]  write_data_i
);
    // Bảng MHT gồm cờ Valid, Tag và Địa chỉ dự đoán (theo Fig. 4 bài báo Domino IEEE CAL 2017)
    logic                  valid_array [0:(1<<INDEX_WIDTH)-1];
    logic [TAG_W-1:0]      tag_array   [0:(1<<INDEX_WIDTH)-1];
    logic [ADDR_WIDTH-1:0] data_array  [0:(1<<INDEX_WIDTH)-1];
    
    // Xử lý Ghi
    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            for (int i = 0; i < (1<<INDEX_WIDTH); i++) begin
                valid_array[i] <= 1'b0;
                tag_array[i]   <= '0;
            end
        end else if (write_en_i) begin
            valid_array[write_idx_i] <= 1'b1;
            tag_array[write_idx_i]   <= write_tag_i;
            data_array[write_idx_i]  <= write_data_i;
        end
    end
    
    // Xử lý Đọc (Bypass nếu ghi và đọc trùng index + khớp tag)
    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            read_valid_o <= 1'b0;
            read_data_o  <= '0;
        end else if (read_en_i) begin
            if (write_en_i && (write_idx_i == read_idx_i)) begin
                read_valid_o <= (write_tag_i == read_tag_i);
                read_data_o  <= write_data_i;
            end else begin
                read_valid_o <= valid_array[read_idx_i] && (tag_array[read_idx_i] == read_tag_i);
                read_data_o  <= data_array[read_idx_i];
            end
        end else begin
            read_valid_o <= 1'b0;
        end
    end
endmodule
