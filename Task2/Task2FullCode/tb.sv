`timescale 1ns/1ps

module tb;
  // ----------------------------------------------------------------
  // Clock & reset
  logic clk    = 0;
  logic reset  = 1;

  // ----------------------------------------------------------------
  // Inputs to Top (driven by this TB)
  logic [129:0] data1, data2;
  logic         req1, req2;

  // ----------------------------------------------------------------
  // Instantiate your VHDL top-level
  Top top (
    .clk   (clk),
    .reset (reset),
    .data1 (data1),
    .data2 (data2),
    .req1  (req1),
    .req2  (req2)
  );

  // ----------------------------------------------------------------
  // Internal DUT signals (need +acc)
  wire [31:0]   data_word_out   = top.xtea_inst.data_word_out;
  wire          data_ready      = top.xtea_inst.data_ready;
  wire          decrypt_done    = top.xtea_inst.decrypt_done;
  wire [127:0]  encrypted_data  = top.encrypted_buf;
  wire [127:0]  decrypted_data  = top.decrypted_data;
  wire [127:0]  router_data_out = top.data_out;
  wire          router_valid    = top.valid;

  // ----------------------------------------------------------------
  // Test-vector definitions (10 entries each)
  logic [1:0] prio1_words [0:9] = '{2'd0,2'd1,2'd2,2'd3,2'd0,2'd1,2'd2,2'd3,2'd0,2'd1};
  logic [1:0] prio2_words [0:9] = '{2'd1,2'd2,2'd3,2'd0,2'd1,2'd2,2'd3,2'd0,2'd1,2'd2};

    logic [127:0] payload1_words [0:9] = '{
    128'h3AEF1C4D7890B2E34F1A9C0D56B7E8F2,
    128'hF4D2A113C7B8E9D012AB45F678C9D0AB,
    128'h9B0CDE1234F6789ABCDE0123456789AB,
    128'h7F6E5D4C3B2A1908FEDCBA9876543210,
    128'hAA55CC331199EE774455DD332233FF11,
    128'h10F0E0D0C0B0A0908070605040302010,
    128'hDEAD1234BEEF5678FACE9ABC01234567,
    128'hCAF00D421337BEEFFEEDBABA87654321,
    128'h0F1E2D3C4B5A697889ABCDEF01234567,
    128'h55AA55AAAAFF00FF33CC33CC77DD77DD
  };


    // 10 totally random 128-bit values for payload2
  logic [127:0] payload2_words [0:9] = '{
    128'hA1B2C3D4E5F60718293A4B5C6D7E8F90,
    128'h0123456789ABCDEFFEDCBA9876543210,
    128'h0F0E0D0C0B0A09080706050403020100,
    128'h1234567890ABCDEF0011223344556677,
    128'h89ABCDEF012345670123456789ABCDEF,
    128'hFFFF0000FFFF0000CCCC3333CCCC3333,
    128'hDEADBEEFFEEDFEEDCAFEBABE8BADF00D,
    128'h13579BDF2468ACE02468ACE13579BDF0,
    128'hABCDEF0123456789ABCDEF0123456789,
    128'hF1E2D3C4B5A697889ABCDEF01234567
  };


  // ----------------------------------------------------------------
  // Initialize & dump
  initial begin
    $dumpfile("wave.vcd");
    $dumpvars(0, tb);
  end

  // ----------------------------------------------------------------
  // Clock generator (20 ns period)
  always #10 clk = ~clk;

  // ----------------------------------------------------------------
  // Main stimulus: send 10 packets, each 900 ns apart
  integer i;
  initial begin
    // apply reset
    #1   reset = 1;
    #20  reset = 0;
    $display("[%0t] Reset released", $time);

    for (i = 0; i < 10; i = i + 1) begin
      #900;  // WAIT 900 ns before each send

      // 1) Drive XTEA inputs
      data1 = { prio1_words[i], payload1_words[i] };
      data2 = { prio2_words[i], payload2_words[i] };
      $display("[%0t] Send %0d : data1=%h data2=%h",
               $time, i, data1, data2);

      // 2) Pulse req1/req2 for one clock
      @(posedge clk) req1 = 1; req2 = 1;
      @(posedge clk) req1 = 0; req2 = 0;

      // 3) (optional) monitor encryption/decryption/router
      @(posedge data_ready)   $display("[%0t]  Word0 = %08h", $time, data_word_out);
      @(posedge decrypt_done) $display("[%0t]  Decrypt done → %032h", $time, decrypted_data);
      data1 = { data1[129:128], decrypted_data };
      data2 = 130'd0;
      @(posedge clk) req1 = 1; @(posedge clk) req1 = 0;
      @(posedge router_valid) $display("[%0t]  Routed = %032h", $time, router_data_out);
    end

    #1000;
    $finish;
  end

endmodule
