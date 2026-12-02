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
        atr14=200.0,
        atr50_avg=200.0,
        volume_current=1500.0,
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
    sig = generate_signal("BTCUSD", snap, min_confidence=75.0)
    assert sig is not None
    assert sig.direction == Direction.BUY
    assert sig.stop_loss < sig.entry_price < sig.tp1 < sig.tp2 < sig.tp3


def test_signal_filtered_when_htf_misaligned():
    snap = make_bull_snapshot(htf_close=49000.0, htf_ema50=49500.0)
    sig = generate_signal("BTCUSD", snap, min_confidence=75.0)
    assert sig is None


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
    # Risk = $100, SL = 1000 -> 0.10 lots
    assert lots == 0.10


def test_backtester_partial_tp_and_costs():
    snap = make_bull_snapshot()
    sig = generate_signal("BTCUSD", snap, min_confidence=75.0)
    assert sig is not None
    bars = [
        Bar(high=sig.tp1 + 10, low=sig.entry_price - 10, close=sig.tp1),
        Bar(high=sig.tp2 + 10, low=sig.entry_price + 10, close=sig.tp2),
        Bar(high=sig.tp3 + 10, low=sig.tp2, close=sig.tp3),
    ]
    pnl = simulate_trade(sig, bars, lots=0.10, spread_cost=5.0, commission_per_lot=7.0, slippage=1.0)
    assert pnl > 0
