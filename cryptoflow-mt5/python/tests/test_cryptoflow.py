import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from strategy import (
    Direction,
    IndicatorSnapshot,
    Regime,
    calculate_lot_size,
    evaluate_regime,
    generate_signal,
    score_confidence,
)
from backtester import Bar, simulate_trade


def make_bull_snapshot(**overrides) -> IndicatorSnapshot:
    base = dict(
        price_close=50200.0,
        ema9=50180.0,
        ema21=50100.0,
        ema50=49900.0,
        htf_ema50=49500.0,
        htf_close=50200.0,
        rsi14=56.0,
        atr14=1000.0,       # 1.99% of 50200 (within 1.5% - 12% filter)
        atr50_avg=1000.0,
        volume_current=1600.0,  # 1.6x SMA20 (passes 1.5x crossover)
        volume_sma20=1000.0,
        swing_high=50400.0,
        swing_low=49800.0,
    )
    base.update(overrides)
    return IndicatorSnapshot(**base)


def test_regime_detector_ranges():
    normal = evaluate_regime(make_bull_snapshot(atr14=200.0, atr50_avg=200.0, ema9=50000.0, ema50=49900.0))
    assert normal.regime == Regime.NORMAL
    assert normal.atr_multiplier == 4.5

    high_vol = evaluate_regime(make_bull_snapshot(atr14=320.0, atr50_avg=200.0))
    assert high_vol.regime == Regime.HIGH_VOL
    assert high_vol.atr_multiplier == 5.5
    assert high_vol.confidence_adj == 5.0

    low_vol = evaluate_regime(make_bull_snapshot(atr14=120.0, atr50_avg=200.0))
    assert low_vol.regime == Regime.LOW_VOL
    assert low_vol.atr_multiplier == 3.5


def test_confidence_scoring_high_conviction():
    snap = make_bull_snapshot()
    regime = evaluate_regime(snap)
    score, explanation = score_confidence(Direction.BUY, snap, regime, rr_tp2=2.0)
    assert score >= 85.0
    assert "Trend:25/25" in explanation


def test_signal_generation_buy_and_tp_levels():
    snap = make_bull_snapshot()
    sig = generate_signal("BTCUSDm", snap, min_confidence=75.0)
    assert sig is not None
    assert sig.direction == Direction.BUY
    assert sig.stop_loss < sig.entry_price < sig.tp1 < sig.tp2 < sig.tp3


def test_volatility_filter_rejects_dead_and_overheated():
    dead = make_bull_snapshot(atr14=200.0, atr50_avg=200.0)  # 0.4% < 1.5%
    assert generate_signal("BTCUSDm", dead) is None

    overheated = make_bull_snapshot(atr14=7000.0, atr50_avg=7000.0)  # 13.9% > 12%
    assert generate_signal("BTCUSDm", overheated) is None


def test_volume_filter_crossover_vs_retest():
    # Crossover (|ema9-ema21|/atr14 <= 0.35) requires 1.5x volume
    crossover_low_vol = make_bull_snapshot(ema9=50180.0, ema21=50100.0, atr14=1000.0, volume_current=1100.0)
    assert generate_signal("BTCUSDm", crossover_low_vol) is None

    # Retest (|ema9-ema21|/atr14 > 0.35) allows 0.8x volume
    retest_ok_vol = make_bull_snapshot(ema9=50500.0, ema21=50100.0, atr14=1000.0, volume_current=900.0)
    assert generate_signal("BTCUSDm", retest_ok_vol) is not None


def test_rsi_extreme_filter():
    oversold = make_bull_snapshot(rsi14=20.0)  # < 25 rejects LONG
    assert generate_signal("BTCUSDm", oversold) is None


def test_swing_htf_ema50_2pct_tolerance():
    # htf_ema50 = 50000; 2% below is 49000. htf_close = 49200 should pass SWING, fail SCALP
    snap = make_bull_snapshot(htf_ema50=50000.0, htf_close=49200.0)
    assert generate_signal("BTCUSDm", snap, strategy_name="SCALP") is None
    assert generate_signal("BTCUSDm", snap, strategy_name="SWING") is not None


def test_position_sizing_respects_lot_step():
    lots = calculate_lot_size(
        equity=10000.0,
        risk_pct=1.0,
        entry_price=50000.0,
        stop_loss=49000.0,
        tick_size=0.01,
        tick_value=0.01,
        vol_min=0.01,
        vol_max=100.0,
        vol_step=0.01,
    )
    assert lots == 0.10


def test_backtester_partial_tp_and_costs():
    snap = make_bull_snapshot()
    sig = generate_signal("BTCUSDm", snap, min_confidence=75.0)
    assert sig is not None
    bars = [
        Bar(high=sig.tp1 + 10, low=sig.entry_price - 10, close=sig.tp1),
        Bar(high=sig.tp2 + 10, low=sig.entry_price + 10, close=sig.tp2),
        Bar(high=sig.tp3 + 10, low=sig.tp2, close=sig.tp3),
    ]
    pnl = simulate_trade(sig, bars, lots=0.10, spread_cost=5.0, commission_per_lot=7.0, slippage=1.0)
    assert pnl > 0
