package domino_pkg;
    parameter int ADDR_WIDTH       = 32; // Matches CONF_HPDCACHE_PA_WIDTH (32-bit physical address)
    parameter int INDEX_WIDTH      = 10; // MHT has 1024 entries (2^10)
    parameter int TAG_WIDTH        = 16; // Tag bits stored per MHT entry (MHT1: 16b tag, MHT2: {8b tag2, 8b tag1})
    parameter int MAX_EXTRA_DEGREE = 3;  // Up to +3 extra MHT-2 prefetches per trigger (total degree <= 4)

    // Cấu trúc gói tin đẩy ra cho HPDcache
    typedef struct packed {
        logic                  valid;
        logic [ADDR_WIDTH-1:0] pref_addr;
    } domino_pref_req_t;

    // Hàm tạo Tag 16-bit cho MHT-1 từ địa chỉ cacheline (bỏ 6 bit byte-offset [5:0])
    function automatic logic [TAG_WIDTH-1:0] domino_tag_mht1(
        input logic [ADDR_WIDTH-1:0] addr
    );
        return addr[21:6] ^ addr[31:16];
    endfunction

    // Hàm tạo Tag kép {Tag_Pre2Miss[7:0], Tag_PreMiss[7:0]} cho MHT-2 (theo Fig. 4 IEEE CAL 2017)
    function automatic logic [TAG_WIDTH-1:0] domino_tag_mht2(
        input logic [ADDR_WIDTH-1:0] addr_older,
        input logic [ADDR_WIDTH-1:0] addr_newer
    );
        logic [7:0] tag_older;
        logic [7:0] tag_newer;
        tag_older = addr_older[13:6] ^ addr_older[21:14] ^ addr_older[29:22];
        tag_newer = addr_newer[13:6] ^ addr_newer[21:14] ^ addr_newer[29:22];
        return {tag_older, tag_newer};
    endfunction
endpackage
