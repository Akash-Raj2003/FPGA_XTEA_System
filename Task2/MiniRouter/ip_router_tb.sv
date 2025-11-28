`timescale 1ns/1ps

module tb_router;
  // Parameters
  parameter PAYLOAD_WIDTH  = 128;
  parameter PRIORITY_WIDTH = 2;
  localparam PACKET_WIDTH  = PAYLOAD_WIDTH + PRIORITY_WIDTH;

  // Clock & reset
  logic i_clk;
  logic i_rst_n;

  // DUT signals
  // Input packets include priority in MSBs
  logic [PACKET_WIDTH-1:0] i_pkt_a, i_pkt_b;
  logic                    i_req_a, i_req_b;
  // Output payload and control
  logic [PAYLOAD_WIDTH-1:0] o_data;
  logic                     o_valid;
  logic                     o_grant_a, o_grant_b;

  // Instantiate VHDL wrapper entity
  // Entity name: mini_router_wrapper
  mini_router_wrapper dut (
    .clk      (i_clk),
    .reset    (i_rst_n),
    .data1    (i_pkt_a),
    .req1     (i_req_a),
    .grant1   (o_grant_a),
    .data2    (i_pkt_b),
    .req2     (i_req_b),
    .grant2   (o_grant_b),
    .data_out (o_data),
    .valid    (o_valid)
  );

  // Clock generation
  initial begin
    i_clk = 0;
    forever #5 i_clk = ~i_clk;
  end

  // Reset generation
  initial begin
    i_rst_n = 0;
    #20 i_rst_n = 1;
  end

  // Stimulus
  initial begin
    // Initialize inputs
    i_pkt_a = '0;
    i_pkt_b = '0;
    i_req_a = 1'b0;
    i_req_b = 1'b0;
    @(posedge i_rst_n);
    // Apply test vectors
    #10;
    // Packet A: priority 0, payload pattern
    i_pkt_a = {2'b00, 128'hDEADBEEF_F00DBEEF_DEADBEEF_F00DBEEF};
    i_req_a = 1'b1;
    #10;
    // Packet B: priority 3, payload pattern
    i_pkt_b = {2'b11, 128'hBAADF00D_C0FFEE00_BAADF00D_C0FFEE00};
    i_req_b = 1'b1;
    #30;
    // Deassert requests
    i_req_a = 1'b0;
    i_req_b = 1'b0;
    #50;
    $finish;
  end

  // Monitor output
  initial begin
    $display("time\tgrant_a grant_b valid data_out");
    $monitor("%0t\t%b       %b      %b   %h", $time, o_grant_a, o_grant_b, o_valid, o_data);
  end

endmodule
