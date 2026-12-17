`timescale 1ns/1ps

module arbiter_bus_top #(
  parameter NUM_PORTS  = 4,
  parameter DATA_WIDTH = 32
)(
  input  wire                            clk,
  input  wire                            rst_n,
  input  wire                            lock_i,
  input  wire [NUM_PORTS-1:0]            req_i,
  input  wire [NUM_PORTS*DATA_WIDTH-1:0] master_data_i, // Flattened bus for all N masters
  output wire [NUM_PORTS-1:0]            gnt_o,
  output wire                            bus_valid_o,
  output reg  [DATA_WIDTH-1:0]           bus_data_o
);

  integer i;

  // Instantiate Parameterized N-Port Round-Robin Arbiter
  round_robin_arbiter #(
    .NUM_PORTS(NUM_PORTS)
  ) u_rr_arbiter (
    .clk    (clk),
    .rst_n  (rst_n),
    .lock_i (lock_i),
    .req_i  (req_i),
    .gnt_o  (gnt_o)
  );

  assign bus_valid_o = |gnt_o;

  // One-Hot Multiplexer: Routes only the granted master's slice onto the shared bus
  always @(*) begin
    bus_data_o = {DATA_WIDTH{1'b0}};
    for (i = 0; i < NUM_PORTS; i = i + 1) begin
      if (gnt_o[i]) begin
        bus_data_o = master_data_i[i*DATA_WIDTH +: DATA_WIDTH];
      end
    end
  end

endmodule