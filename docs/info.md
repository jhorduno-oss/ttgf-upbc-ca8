<!---
This file is used to generate your project datasheet. Please fill in the information below and delete any unused sections.
--->

## How it works

An **elementary cellular automaton** with **8 cells arranged in a ring** (the left neighbour of cell 7 is cell 0, and vice versa). The 8 cells are shown on `uo_out`, so 8 LEDs display the pattern as it evolves.

On every tick each cell looks at itself and its two neighbours (3 bits, 8 combinations) and takes the value that the **rule** assigns to that combination. The rule is an 8-bit number in Wolfram numbering: bit *n* of the rule is the new state for the neighbourhood whose value is *n* (`left self right`, so `111` = 7 down to `000` = 0).

Simple rules give surprising behaviour:

| Rule | Behaviour |
|---|---|
| 30 | Chaotic, used as a pseudo-random generator |
| 90 | Sierpinski triangle (on a wide enough row) |
| 110 | Complex, Turing complete on an infinite row |
| 45, 54, 150, 184, 22 | Other well-known rules |

With only 8 cells the pattern is periodic after a short time, which is easy to see and discuss in class.

### Inputs

| Pin | Function |
|---|---|
| `RULE[2:0]` (ui[2:0]) | Preset rule: 0=30, 1=90, 2=110, 3=45, 4=54, 5=150, 6=184, 7=22 |
| `RUN` (ui[3]) | 1 = evolve, 0 = pause |
| `SEED_RANDOM` (ui[4]) | 0 = a single cell in the centre (`0x10`), 1 = pseudo-random seed from an internal LFSR |
| `RESEED` (ui[5]) | A rising edge reloads the seed without resetting, even while paused |
| `SPEED[1:0]` (ui[7:6]) | A tick every 1, 16, 256 or 4096 clock cycles |
| `CUSTOM_RULE[7:0]` (uio) | Any rule from 1 to 255. If non-zero it overrides the preset; leave all low to use the preset |

## How to test

1. Reset the design (`rst_n` low, then high). The seed is loaded during reset.
2. Set `RUN = 1`, `RULE = 0` (Rule 30), `SPEED = 1` or `2` with a clock of a few kHz, and watch the 8 LEDs.
3. Change `RULE[2:0]` to see other presets. Set `RULE = 1` for Rule 90 from the single centre cell.
4. Put a byte on `CUSTOM_RULE` (for example `0x39` = 57) to try any of the 255 non-zero rules.
5. Use `SEED_RANDOM = 1` and pulse `RESEED` to start from a different pattern each time.

## External hardware

Eight LEDs (with resistors) on `uo_out`, and switches for the inputs. A logic analyser also works.
