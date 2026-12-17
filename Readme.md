# N-Port Work-Conserving Variable Time-Slice Round-Robin Arbiter

A synthesizable, parameterized Verilog-2001 RTL implementation of an **N-Port Round-Robin Arbiter** with **zero-cycle wrap-around**, **work-conserving arbitration**, and **dynamic burst-locking (`lock_i`)**, integrated with a shared one-hot data bus multiplexer.

Built using the industry-standard **Double-Vector Masked/Unmasked** architecture rather than a fixed-cycle FSM, this design minimizes sequential state to just **`2N` flip-flops** while achieving single-cycle arbitration latency.

---

## Key Features

- **Parameterized Widths:** Configurable `NUM_PORTS` (default `4`) and `DATA_WIDTH` (default `32`).
- **True Round-Robin Fairness:** Prevents starvation by tracking unserved requesters via a rotating priority mask (`mask_q`).
- **Work-Conserving & Zero-Cycle Wrap-Around:** Parallel unmasked arbitration (`u_unmasked_arb`) ensures idle masters are skipped instantly with no wasted clock cycles between rounds.
- **Variable Time-Slice / Burst Lock (`lock_i`):** Allows the active master to retain the bus across unlimited consecutive cycles for multi-beat bursts. Includes an automatic safety release if the locked master de-asserts its request (`req_i`).
- **Minimal Sequential Footprint:** Contains only two `N`-bit registers (`mask_q` and `gnt_q`) across the entire design.
- **Integrated Shared Bus Wrapper:** Top-level module provides a one-hot data multiplexer (`bus_data_o`) and a valid flag (`bus_valid_o`).

---

## Architecture Overview

Instead of cycling through ports with a fixed counter or FSM, the arbiter runs **two identical fixed-priority arbiters in parallel**:

1. **`u_masked_arb` (Current-Round Arbiter):** Evaluates `mask_req = req_i & mask_q` to grant the lowest-indexed active master that has **not** yet been served in the current round.
2. **`u_unmasked_arb` (Wrap-Around Arbiter):** Evaluates raw `req_i` starting from Port 0 to provide an instant backup winner when no remaining masked masters are requesting.

```text
                req_i ───────────────────────┐
                  │                          ▼
                  ├──► (&) mask_req ──► [u_masked_arb] ──► mask_gnt ──┐
                  │      ▲                                            ▼
                  │    mask_q                                    (2:1 MUX) ──► comb_gnt ──┐
                  │                                                   ▲                   ▼
                  └───────────────────► [u_unmasked_arb] ─► raw_gnt ──┘              (2:1 MUX) ──► gnt_o
                                                                                          ▲
                                         gnt_q ───────────────────────────────────────────┘
                                         (via hold_grant = lock_i && |(gnt_q & req_i))