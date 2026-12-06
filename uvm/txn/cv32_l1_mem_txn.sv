// =============================================================================
// cv32_l1_mem_txn.sv
// 64-bit AXI4 Full L2 Memory Transaction (Supports I$ ID=5'b10000 & D$ ID=5'b0xxxx)
// =============================================================================

class cv32_l1_mem_txn extends uvm_sequence_item;
  `uvm_object_utils(cv32_l1_mem_txn)

  int unsigned cycle;
  string       channel;
  logic [31:0] addr;
  logic [63:0] data;
  logic [7:0]  be;
  logic [4:0]  id;
  logic [7:0]  len;
  logic [2:0]  size;
  logic [1:0]  burst;
  logic [3:0]  cache;
  logic [2:0]  prot;
  logic [1:0]  resp;
  bit          last;
  bit          error;

  function new(string name = "cv32_l1_mem_txn");
    super.new(name);
  endfunction

  function string convert2string();
    return $sformatf(
      "cycle=%0d channel=%s id=0x%02x addr=0x%08x len=%0d data=0x%016x be=0x%02x last=%0b resp=%0d err=%0b",
      cycle, channel, id, addr, len, data, be, last, resp, error
    );
  endfunction
endclass : cv32_l1_mem_txn
