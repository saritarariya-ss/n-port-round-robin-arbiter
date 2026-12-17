`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12.12.2026 17:59:22
// Design Name: 
// Module Name: fixed_priority_arbiter
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


`timescale 1ns/1ps

module fixed_priority_arbiter #(
  parameter NUM_PORTS = 4
)(
  input  wire [NUM_PORTS-1:0] req_i,
  output wire [NUM_PORTS-1:0] gnt_o
);

  // Port 0 always has the highest priority
  assign gnt_o[0] = req_i[0];

  // Each subsequent port wins only if no lower-indexed port is requesting
  genvar i;
  generate
    for (i = 1; i < NUM_PORTS; i = i + 1) begin : gen_priority_chain
      assign gnt_o[i] = req_i[i] & ~(|gnt_o[i-1:0]);
    end
  endgenerate

endmodule
