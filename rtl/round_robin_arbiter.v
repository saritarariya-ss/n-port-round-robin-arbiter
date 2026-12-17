`timescale 1ns/1ps

module round_robin_arbiter #(
  parameter NUM_PORTS = 4
)(
  input  wire                 clk,
  input  wire                 rst_n,    // Active-low asynchronous reset
  input  wire                 lock_i,   // High = hold current grant for multi-cycle burst
  input  wire [NUM_PORTS-1:0] req_i,    // Multi-hot request vector from N masters
  output wire [NUM_PORTS-1:0] gnt_o     // Strictly one-hot grant vector
);

  reg  [NUM_PORTS-1:0] mask_q;
  reg  [NUM_PORTS-1:0] nxt_mask;
  reg  [NUM_PORTS-1:0] gnt_q;

  wire [NUM_PORTS-1:0] mask_req;
  wire [NUM_PORTS-1:0] mask_gnt;
  wire [NUM_PORTS-1:0] raw_gnt;
  wire [NUM_PORTS-1:0] comb_gnt;
  wire                 hold_grant;

  // Hold previous grant if lock_i is asserted AND the current owner is still requesting
  assign hold_grant = lock_i && (|(gnt_q & req_i));

  // Apply current round-robin priority mask
  assign mask_req = req_i & mask_q;

  // Two parallel N-port fixed-priority arbiters (masked vs. unmasked wrap-around)
  fixed_priority_arbiter #(
    .NUM_PORTS(NUM_PORTS)
  ) u_masked_arb (
    .req_i (mask_req),
    .gnt_o (mask_gnt)
  );

  fixed_priority_arbiter #(
    .NUM_PORTS(NUM_PORTS)
  ) u_unmasked_arb (
    .req_i (req_i),
    .gnt_o (raw_gnt)
  );

  // Select masked winner if available; otherwise wrap around to unmasked winner
  assign comb_gnt = (|mask_req) ? mask_gnt : raw_gnt;

  // Final grant output (either locked owner or newly arbitrated winner)
  assign gnt_o = hold_grant ? gnt_q : comb_gnt;

  // Compute next priority mask: clear granted bit and all lower-index bits
  always @(*) begin
    if (hold_grant)
      nxt_mask = mask_q; // Freeze priority rotation during a locked burst
    else if (|gnt_o)
      nxt_mask = ~((gnt_o - 1'b1) | gnt_o);
    else
      nxt_mask = mask_q; // Preserve state during idle cycles
  end

  // Sequential state update
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      mask_q <= {NUM_PORTS{1'b1}}; // Port 0 starts as highest priority
      gnt_q  <= {NUM_PORTS{1'b0}};
    end else begin
      mask_q <= nxt_mask;
      gnt_q  <= gnt_o;
    end
  end

endmodule