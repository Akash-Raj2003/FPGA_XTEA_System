module rom_data (
    input  logic clk,
    input  logic reset,
    output logic [129:0] data1,
    output logic [129:0] data2,
    output logic req1,
    output logic req2
);

    typedef logic [127:0] payload_t;
    payload_t rom [0:3] = '{
        128'hDEADBEEF_DEADBEEF_DEADBEEF_DEADBEEF,
        128'hFEEDFACE_FEEDFACE_FEEDFACE_FEEDFACE,
        128'h12345678_90ABCDEF_12345678_90ABCDEF,
        128'hCAFEBABE_CAFEBABE_CAFEBABE_CAFEBABE
    };

    int index;
    logic [129:0] d1_next, d2_next;
    logic r1_next, r2_next;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            index <= 0;
            d1_next <= '0;
            d2_next <= '0;
            r1_next <= 0;
            r2_next <= 0;
        end else begin
            case (index)
                0: begin  // Both request
                    d1_next <= {2'b01, rom[0]};
                    d2_next <= {2'b10, rom[3]};
                    r1_next <= 1;
                    r2_next <= 0;
                end
                1: begin  // Only req1
                    d1_next <= {2'b10, rom[1]};
                    d2_next <= {2'b01, rom[2]};
                    r1_next <= 1;
                    r2_next <= 0;
                end
                2: begin  // Only req2
                    d1_next <= {2'b00, rom[2]};
                    d2_next <= {2'b11, rom[0]};
                    r1_next <= 0;
                    r2_next <= 1;
                end
                3: begin  // Neither requests
                    d1_next <= {2'b00, rom[3]};
                    d2_next <= {2'b00, rom[1]};
                    r1_next <= 0;
                    r2_next <= 0;
                end
                default: begin
                    r1_next <= 0;
                    r2_next <= 0;
                end
            endcase

            index <= index + 1;
        end
    end

    // Register outputs one cycle later
    always_ff @(posedge clk) begin
        data1 <= d1_next;
        data2 <= d2_next;
        req1  <= r1_next;
        req2  <= r2_next;
    end

endmodule


