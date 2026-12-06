module icache_comparator (
  input  logic [19:0]  tag_in,
  input  logic [19:0]  tag_way0,
  input  logic         valid_way0,
  input  logic [19:0]  tag_way1,
  input  logic         valid_way1,
  
  output logic         hit_way0,
  output logic         hit_way1,
  output logic         hit           // Any way hit
);

  // 2-way parallel comparison
  assign hit_way0 = (tag_in == tag_way0) && valid_way0;
  assign hit_way1 = (tag_in == tag_way1) && valid_way1;
  assign hit      = hit_way0 || hit_way1;

endmodule