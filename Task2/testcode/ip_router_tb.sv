module top_tb;

    // Clock and reset
    logic clk;
    logic reset;

    // Signals between ROM and mini_router_wrapper
    logic [129:0] data1;
    logic [129:0] data2;
    logic req1;
    logic req2;
    logic grant1;
    logic grant2;
    logic [127:0] data_out;
    logic valid;

    // Clock generation: 10ns period
    always #5 clk = ~clk;

    // DUT instance (VHDL wrapper, Verilog-style instantiation)
    mini_router_wrapper dut (
        .clk(clk),
        .reset(reset),
        .data1(data1),
        .req1(req1),
        .grant1(grant1),
        .data2(data2),
        .req2(req2),
        .grant2(grant2),
        .data_out(data_out),
        .valid(valid)
    );

    // ROM that provides fixed 128-bit payloads with priorities
    rom_data rom_inst (
        .clk(clk),
        .reset(reset),
        .data1(data1),
        .data2(data2),
        .req1(req1),
        .req2(req2)
    );

    // Simulation control
    initial begin
        clk = 0;
        reset = 1;
        #15;
        reset = 0;     // Assert reset
        #15;
        reset = 1;     // Deassert reset

        // Run long enough to observe transactions
        #200;

        $display("Simulation completed.");
        $finish;
    end

    // Optional: Monitor outputs
    always_ff @(posedge clk) begin
        if (valid) begin
            $display("At time %t: VALID DATA_OUT = %h (grant1=%b, grant2=%b)",
                      $time, data_out, grant1, grant2);
        end
    end

endmodule


