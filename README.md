# Debt-Aware Discrete Bonding Curves (DABC)

Paper and formal verification artifacts for *Debt-Aware Discrete Bonding Curves*.

## Paper

- **[dabc-2026.pdf](https://eprint.iacr.org/2026/483)** — full manuscript

## Formal Verification Artifacts

The `certora/` directory contains the Certora CVL specifications, Solidity harnesses, and configuration files used to formally verify the mechanism's core properties.

### Specifications (`certora/specs/`)

| Spec | Properties | Rules |
|------|-----------|-------|
| **FloorMonotonicity** | Floor price can only increase or stay the same | 3 |
| **ReserveSolvency** | Reserve function is monotonic in supply; mulDivUp monotonicity lemma | 5 (+1 envfree) |
| **BuySellSafety** | No overspend, no free tokens, no round-trip profit, price consistency | 8 (+1 envfree) |
| **LoanSafety** | Floor-anchored LTV bounds, debt requires tokens, more debt requires more tokens | 3 |
| **RepaymentRatio** | Repayment ratio preserved, unlock does not exceed locked, no underflow | 3 |
| **SegmentValidity** | Segment encoding round-trips, invalid configurations rejected | 5 |

**Total: 6 property groups, 27 rules — all verified.**

### Harnesses (`certora/harnesses/`)

Solidity contracts that expose internal library functions to the Certora prover:

- `DiscreteCurveMathHarness.sol` — reserve computation, segment arithmetic, mulDivUp pair
- `PackedSegmentHarness.sol` — packed segment encoding/decoding
- `RepaymentHarness.sol` — repayment ratio arithmetic

### Configuration (`certora/conf/`)

Certora run configurations for each spec, specifying harness contracts, loop iteration bounds, and SMT solver timeouts.

## Reproduce

| What | Needs | Rules |
|------|-------|-------|
| `forge test` in this repository | [Foundry](https://getfoundry.sh) and `npm ci` | The 6 rules of LoanSafety and RepaymentRatio, as fuzz tests |
| `certoraRun certora/conf/LoanSafety.conf`, `RepaymentRatio.conf` | A Certora key, `solc` 0.8.28, and `@oz` mapped to OpenZeppelin Contracts 5 | The same 6 rules, as proofs |
| The other four configurations | Also the protocol source (`@iss/...`), which is not in this repository | The other 21 rules |

The fuzz tests in `test/` use the same harness, preconditions and assertions as the CVL specs. They sample 20,000 inputs per rule. They can find a counterexample but do not prove a rule. One more test bounds the rounding of the borrowing power, which the header of `LoanSafety.spec` describes but no CVL rule covers.

## License

The formal verification artifacts (specs, harnesses, configs) are provided for review and reproducibility. The underlying smart contract source code is licensed separately under BUSL-1.1.
