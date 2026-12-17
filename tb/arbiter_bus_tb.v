`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12.12.2026 18:03:20
// Design Name: 
// Module Name: arbiter_bus_tb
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

module arbiter_bus_tb;

  parameter NUM_PORTS  = 4;
  parameter DATA_WIDTH = 32;

  reg                             clk;
  reg                             rst_n;
  reg                             lock_i;
  reg  [NUM_PORTS-1:0]            req_i;
  reg  [NUM_PORTS*DATA_WIDTH-1:0] master_data_i;
  wire [NUM_PORTS-1:0]            gnt_o;
  wire                            bus_valid_o;
  wire [DATA_WIDTH-1:0]           bus_data_o;

  integer m;
  integer cycle;
  integer err_cnt = 0;
  integer seed    = 1;

  // Instantiate Top-Level Bus Arbiter System
  arbiter_bus_top #(
    .NUM_PORTS  (NUM_PORTS),
    .DATA_WIDTH (DATA_WIDTH)
  ) dut (
    .clk           (clk),
    .rst_n         (rst_n),
    .lock_i        (lock_i),
    .req_i         (req_i),
    .master_data_i (master_data_i),
    .gnt_o         (gnt_o),
    .bus_valid_o   (bus_valid_o),
    .bus_data_o    (bus_data_o)
  );

  // 100 MHz Clock Generation
  initial clk = 0;
  always #5 clk = ~clk;

  // Continuous Self-Checking Monitor
  always @(posedge clk) begin
    if (rst_n) begin
      // 1. Verify strict one-hot invariant: (gnt & (gnt - 1)) == 0
      if ((gnt_o & (gnt_o - 1'b1)) != {NUM_PORTS{1'b0}}) begin
        $display("[%0t ns] ERROR: Grant is NOT one-hot! gnt_o=%b", $time, gnt_o);
        err_cnt = err_cnt + 1;
      end
      // 2. Verify grant is only given to an active requester
      if ((gnt_o & ~req_i) != {NUM_PORTS{1'b0}}) begin
        $display("[%0t ns] ERROR: Unrequested grant! req=%b gnt=%b", $time, req_i, gnt_o);
        err_cnt = err_cnt + 1;
      end
      // 3. Verify bus multiplexer routes exact granted master's data slice
      for (m = 0; m < NUM_PORTS; m = m + 1) begin
        if (gnt_o[m] && (bus_data_o !== master_data_i[m*DATA_WIDTH +: DATA_WIDTH])) begin
          $display("[%0t ns] ERROR: Bus data mismatch for Master %0d!", $time, m);
          err_cnt = err_cnt + 1;
        end
      end
    end
  end

  initial begin
    rst_n  = 0;
    lock_i = 0;
    req_i  = {NUM_PORTS{1'b0}};

    // Assign distinct recognizable data patterns to each master
    for (m = 0; m < NUM_PORTS; m = m + 1) begin
      master_data_i[m*DATA_WIDTH +: DATA_WIDTH] = 32'hA000_0000 + m;
    end

    // Release Reset
    repeat (2) @(posedge clk);
    rst_n = 1;

    // TEST 1: Full Contention (All N ports request continuously -> cyclic rotation)
    $display("\n--- TEST 1: Full Contention Cyclic Rotation ---");
    req_i = {NUM_PORTS{1'b1}};
    for (cycle = 0; cycle < NUM_PORTS * 2; cycle = cycle + 1) begin
      @(posedge clk);
      #1 $display("[\%0t ns] req=\%b \vert{} gnt=\%b \vert{} bus_data=0x\%08h", $time, req_i, gnt_o, bus_data_o);
    end

    // TEST 2: Multi-Cycle Locked Burst (Master holds bus while lock_i == 1)
    $display("\n--- TEST 2: Locked Multi-Cycle Burst ---");
    lock_i = 1;
    for (cycle = 0; cycle < 3; cycle = cycle + 1) begin
      @(posedge clk);
      #1 $display("[\%0t ns] LOCKED \vert{} gnt=\%b \vert{} bus_data=0x\%08h", $time, gnt_o, bus_data_o);
    end
    lock_i = 0;

    // TEST 3: Randomized Traffic Stress Test
    $display("\n--- TEST 3: 20 Randomized Contention Cycles ---");
    for (cycle = 0; cycle < 20; cycle = cycle + 1) begin
      req_i = $random(seed);
      @(posedge clk);
      #1 $display("[%0t ns] req=%b | gnt=%b | valid=%b | bus_data=0x%08h",
                  $time, req_i, gnt_o, bus_valid_o, bus_data_o);
    end

    // TEST 4: Idle Bus Check
    req_i = {NUM_PORTS{1'b0}};
    @(posedge clk);
    #1 if (gnt_o !== {NUM_PORTS{1'b0}} || bus_valid_o !== 1'b0) begin
      $display("ERROR: Bus did not return to idle!");
      err_cnt = err_cnt + 1;
    end

    $display("\n====================================================");
    if (err_cnt == 0)
      $display("RESULT: PASS - All %0d-Port Arbiter & Bus checks succeeded!", NUM_PORTS);
    else
      $display("RESULT: FAIL - %0d errors detected!", err_cnt);
    $display("====================================================\n");

    $finish;
  end

endmodule