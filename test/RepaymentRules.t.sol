// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity 0.8.28;

import {RepaymentHarness} from "../certora/harnesses/RepaymentHarness.sol";

/// @title  Fuzz tests of the loan and repayment rules
/// @notice Same preconditions and assertions as certora/specs/LoanSafety.spec and
///         certora/specs/RepaymentRatio.spec. A fuzz test samples inputs: it can find a
///         counterexample, but unlike the Certora run it does not prove the rule.
contract RepaymentRulesTest {
    uint private constant SCALE = 1e18 * 10_000;
    RepaymentHarness private harness = new RepaymentHarness();

    /// @dev Maps x into [lo, hi], and spreads the samples over all magnitudes.
    function _in(uint x, uint lo, uint hi) private pure returns (uint) {
        uint shifted = x >> ((x & 0xff) % 256);
        return lo + shifted % (hi - lo + 1);
    }

    function _loan(uint a, uint p, uint g) private pure returns (uint amount, uint price, uint ltv) {
        amount = _in(a, 1, type(uint128).max);
        price = _in(p, 1, type(uint72).max);
        ltv = _in(g, 1, 10_000);
    }

    // ---------------------------------------------------------------- LoanSafety.spec

    /// Rule floorDivisionBound
    function testFuzz_floorDivisionBound(uint a, uint p, uint g) external view {
        (uint amount, uint price, uint ltv) = _loan(a, p, g);
        uint lhs = amount * SCALE;
        uint rhs = harness.computeRequiredTokens(amount, price, ltv) * price * ltv;
        assert(rhs <= lhs);
        assert(lhs - rhs < price * ltv);
    }

    /// Rule loanRequiresTokens
    function testFuzz_loanRequiresTokens(uint a, uint p, uint g) external view {
        (uint amount, uint price, uint ltv) = _loan(a, p, g);
        if (amount * SCALE < ltv * price) return;
        assert(harness.computeRequiredTokens(amount, price, ltv) > 0);
    }

    /// Rule moreDebtRequiresMoreTokens
    function testFuzz_moreDebtRequiresMoreTokens(uint a, uint b, uint p, uint g) external view {
        (uint amount1, uint price, uint ltv) = _loan(a, p, g);
        if (amount1 == type(uint128).max) return;
        uint amount2 = _in(b, amount1 + 1, type(uint128).max);
        assert(
            harness.computeRequiredTokens(amount2, price, ltv)
                >= harness.computeRequiredTokens(amount1, price, ltv)
        );
    }

    /// Item 2 in the header of LoanSafety.spec, which has no CVL rule: the borrowing power of the
    /// locked tokens covers the debt up to rounding. The lock is rounded down, so the borrowing
    /// power can be lower than the debt, by at most ceil(price * ltv / SCALE) reserve units.
    function testFuzz_borrowingPowerCoversDebtWithinRounding(uint a, uint p, uint g) external view {
        (uint amount, uint price, uint ltv) = _loan(a, p, g);
        uint tokens = harness.computeRequiredTokens(amount, price, ltv);
        if (tokens == 0) return;
        uint power = harness.computeBorrowingPower(tokens, price, ltv);
        assert(power <= amount);
        assert(amount - power <= (price * ltv + SCALE - 1) / SCALE);
    }

    // ------------------------------------------------------------ RepaymentRatio.spec

    function _repay(uint l, uint d, uint r)
        private
        view
        returns (uint locked, uint debt, uint paid, uint unlocked, uint newDebt, uint newLocked)
    {
        locked = _in(l, 1, type(uint128).max - 1);
        debt = _in(d, 2, type(uint128).max - 1);
        paid = _in(r, 1, debt - 1);
        (unlocked, newDebt, newLocked) = harness.partialRepayment(locked, debt, paid);
    }

    /// Rule repaymentRatioPreserved
    function testFuzz_repaymentRatioPreserved(uint l, uint d, uint r) external view {
        (uint locked, uint debt,,, uint newDebt, uint newLocked) = _repay(l, d, r);
        assert(newDebt * locked <= debt * newLocked);
    }

    /// Rule unlockDoesNotExceedLocked
    function testFuzz_unlockDoesNotExceedLocked(uint l, uint d, uint r) external view {
        (uint locked,,, uint unlocked,,) = _repay(l, d, r);
        assert(unlocked <= locked);
    }

    /// Rule noUnderflowOnRepayment
    function testFuzz_noUnderflowOnRepayment(uint l, uint d, uint r) external view {
        (uint locked, uint debt, uint paid, uint unlocked, uint newDebt, uint newLocked) = _repay(l, d, r);
        assert(newDebt == debt - paid);
        assert(newLocked == locked - unlocked);
    }
}
