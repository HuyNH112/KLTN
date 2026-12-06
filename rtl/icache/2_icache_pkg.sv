package icache_pkg;

  // ========== TYPES ==========
  
  // Address decomposition
  typedef struct packed {
    logic [19:0] tag;           // [31:12] - TAG field
    logic [5:0]  index;         // [11:6]  - INDEX field
    logic [5:0]  offset;        // [5:0]   - OFFSET field
  } addr_t;
  
  // Cache line entry
  typedef struct packed {
    logic [511:0]  data;        // 512 bits = 64 bytes
    logic [19:0]   tag;         // 20-bit tag
    logic          valid;       // 1-bit valid
  } cache_line_t;
  
  // Cache set (2 ways)
  typedef struct packed {
    cache_line_t [1:0] line;    // 2 ways
    logic              plru;    // 1-bit PLRU (0=way0 LRU, 1=way1 LRU)
  } cache_set_t;
  
  // Request/Response
  typedef struct packed {
    logic        valid;
    logic [31:0] addr;
  } icache_req_t;
  
  typedef struct packed {
    logic        valid;
    logic [31:0] data;          // 32-bit instruction
    logic        hit;
  } icache_rsp_t;

  // ========== FUNCTIONS ==========
  
  function automatic addr_t decode_addr(input logic [31:0] addr);
    decode_addr.tag    = addr[31:12];
    decode_addr.index  = addr[11:6];
    decode_addr.offset = addr[5:0];
  endfunction
  
  function automatic logic [5:0] get_line_offset(input logic [5:0] byte_offset);
    // Extract which word (32-bit) within 64-byte line
    return byte_offset[5:2];  // Divide by 4 to get word index
  endfunction
  
  function automatic logic [31:0] extract_instr(
    input logic [511:0] line_data,
    input logic [5:0]   byte_offset
  );
    logic [5:0] word_offset;
    word_offset = byte_offset[5:2];  // Chia 4 để được word index (0-15)
    return line_data[word_offset * 32 +: 32];  // Trích xuất 32 bits
  endfunction

endpackage
