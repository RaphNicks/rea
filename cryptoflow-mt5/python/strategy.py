"""
Python mirror of the CryptoFlow-MT5 strategy, regime detector,
8-factor confidence scorer, signal generator, and risk/position sizing engine.
"""

from dataclasses import dataclass
from enum import Enum
from typing import Optional, Tuple


class Direction(Enum):
    NONE = 0
    BUY = 1
    SELL = -1


class Regime(Enum):
    LOW_VOL = 0
    NORMAL = 1
    HIGH_VOL = 2
    TRENDING = 3


@dataclass
class IndicatorSnapshot:
    price_close: float
    ema9: float
    ema21: float
    ema50: float
    htf_ema50: float
    htf_close: float
    rsi14: float
    atr14: float
    atr50_avg: float
    volume_current: float
    volume_sma20: float
    swing_high: float
    swing_low: float


@dataclass
class RegimeState:
    regime: Regime
    atr_multiplier: float
    confidence_adj: float
    description: str


@dataclass
class SignalRecord:
    symbol: str
    direction: Direction
    entry_price: float
    stop_loss: float
    tp1: float
    tp2: float
    tp3: float
    confidence: float
    strategy_name: str
    explanation: str


def evaluate_regime(snap: IndicatorSnapshot) -> RegimeState:
    if snap.atr50_avg <= 0 or snap.price_close <= 0:
        return RegimeState(Regime.NORMAL, 4.2, 0.0, "Normal")

    vol_ratio = snap.atr14 / snap.atr50_avg
    ema_spread_pct = abs(snap.ema9 - snap.ema50) / snap.price_close * 100.0

    if vol_ratio >= 1.45:
        return RegimeState(Regime.HIGH_VOL, 5.5, 5.0, f"High Volatility ({vol_ratio:.2f})")
    if vol_ratio <= 0.70:
        return RegimeState(Regime.LOW_VOL, 3.5, 2.0, f"Low Volatility ({vol_ratio:.2f})")
    if ema_spread_pct >= 0.60:
        return RegimeState(Regime.TRENDING, 4.0, 0.0, f"Trending ({ema_spread_pct:.2f}%)")
    return RegimeState(Regime.NORMAL, 4.5, 0.0, f"Normal ({vol_ratio:.2f})")


def score_confidence(
    direction: Direction,
    snap: IndicatorSnapshot,
    regime: RegimeState,
    rr_tp2: float = 2.0,
) -> Tuple[float, str]:
    if direction == Direction.NONE:
        return 0.0, "No direction"

    trend_pts = 0.0
    htf_aligned = (
        snap.htf_close > snap.htf_ema50
        if direction == Direction.BUY
        else snap.htf_close < snap.htf_ema50
    )
    ltf_aligned = (
        snap.price_close > snap.ema50
        if direction == Direction.BUY
        else snap.price_close < snap.ema50
    )
    ema_stack = (
        snap.ema9 > snap.ema21
        if direction == Direction.BUY
        else snap.ema9 < snap.ema21
    )
    if htf_aligned:
        trend_pts += 15.0
    if ltf_aligned:
        trend_pts += 5.0
    if ema_stack:
        trend_pts += 5.0

    dist_ema21 = abs(snap.price_close - snap.ema21) / snap.atr14 if snap.atr14 > 0 else 99.0
    if dist_ema21 <= 0.8:
        entry_pts = 20.0
    elif dist_ema21 <= 1.5:
        entry_pts = 14.0
    elif dist_ema21 <= 2.2:
        entry_pts = 8.0
    else:
        entry_pts = 0.0

    if rr_tp2 >= 2.0:
        rr_pts = 15.0
    elif rr_tp2 >= 1.5:
        rr_pts = 10.0
    elif rr_tp2 >= 1.0:
        rr_pts = 5.0
    else:
        rr_pts = 0.0

    rsi_pts = 0.0
    if direction == Direction.BUY:
        if 45.0 <= snap.rsi14 <= 65.0:
            rsi_pts = 15.0
        elif 35.0 < snap.rsi14 < 72.0:
            rsi_pts = 10.0
    else:
        if 35.0 <= snap.rsi14 <= 55.0:
            rsi_pts = 15.0
        elif 28.0 < snap.rsi14 < 65.0:
            rsi_pts = 10.0

    vol_pts = 0.0
    if snap.volume_sma20 > 0:
        v_ratio = snap.volume_current / snap.volume_sma20
        if v_ratio >= 1.2:
            vol_pts = 10.0
        elif v_ratio >= 0.9:
            vol_pts = 6.0

    volat_pts = 10.0 if regime.regime in (Regime.NORMAL, Regime.TRENDING) else 5.0

    struct_pts = 0.0
    if direction == Direction.BUY and snap.price_close > snap.swing_low:
        struct_pts = 5.0
    elif direction == Direction.SELL and snap.price_close < snap.swing_high:
        struct_pts = 5.0

    total = trend_pts + entry_pts + rr_pts + rsi_pts + vol_pts + volat_pts + struct_pts
    explanation = (
        f"Trend:{trend_pts:.0f}/25 Entry:{entry_pts:.0f}/20 RR:{rr_pts:.0f}/15 "
        f"RSI:{rsi_pts:.0f}/15 Vol:{vol_pts:.0f}/10 Regime:{volat_pts:.0f}/10 Struct:{struct_pts:.0f}/5"
    )
    return total, explanation


def generate_signal(
    symbol: str,
    snap: IndicatorSnapshot,
    strategy_name: str = "SCALP",
    sl_buffer_pct: float = 3.0,
    tp1_ratio: float = 1.0,
    tp2_ratio: float = 2.0,
    tp3_ratio: float = 3.0,
    min_confidence: float = 75.0,
    min_atr_pct: float = 1.5,
    max_atr_pct: float = 12.0,
    crossover_vol_mult: float = 1.5,
    retest_vol_mult: float = 0.8,
    rsi_extreme_low: float = 25.0,
    rsi_extreme_high: float = 75.0,
    htf_tolerance_pct: float = 2.0,
) -> Optional[SignalRecord]:
    # Layer 2: Volatility Filter (1.5% - 12% ATR%)
    if snap.price_close <= 0:
        return None
    atr_pct = (snap.atr14 / snap.price_close) * 100.0
    if atr_pct < min_atr_pct or atr_pct > max_atr_pct:
        return None

    regime = evaluate_regime(snap)

    # Layer 5: HTF EMA50 Directional Filter (with 2% tolerance for Swing)
    tol = (htf_tolerance_pct / 100.0) if strategy_name == "SWING" else 0.0
    htf_bull = snap.htf_close >= snap.htf_ema50 * (1.0 - tol)
    htf_bear = snap.htf_close <= snap.htf_ema50 * (1.0 + tol)

    # Layer 3: Volume Confirmation (Crossover 1.5x vs Retest 0.8x)
    vol_ratio = (snap.volume_current / snap.volume_sma20) if snap.volume_sma20 > 0 else 0.0
    is_crossover = (abs(snap.ema9 - snap.ema21) / snap.atr14 <= 0.35) if snap.atr14 > 0 else False
    req_vol = crossover_vol_mult if is_crossover else retest_vol_mult
    if vol_ratio < req_vol:
        return None

    # Layer 4: RSI Extreme Filter
    direction = Direction.NONE
    if htf_bull and snap.ema9 > snap.ema21 and snap.price_close > snap.ema50 and rsi_extreme_low <= snap.rsi14 < 72.0:
        direction = Direction.BUY
    elif htf_bear and snap.ema9 < snap.ema21 and snap.price_close < snap.ema50 and 28.0 < snap.rsi14 <= rsi_extreme_high:
        direction = Direction.SELL

    if direction == Direction.NONE:
        return None

    entry = snap.price_close
    atr_dist = snap.atr14 * regime.atr_multiplier
    buf = atr_dist * (sl_buffer_pct / 100.0)

    if direction == Direction.BUY:
        sl = min(snap.swing_low - buf, entry - atr_dist - buf)
    else:
        sl = max(snap.swing_high + buf, entry + atr_dist + buf)

    sl_dist = abs(entry - sl)
    if sl_dist <= 0:
        return None

    tp1 = entry + sl_dist * tp1_ratio if direction == Direction.BUY else entry - sl_dist * tp1_ratio
    tp2 = entry + sl_dist * tp2_ratio if direction == Direction.BUY else entry - sl_dist * tp2_ratio
    tp3 = entry + sl_dist * tp3_ratio if direction == Direction.BUY else entry - sl_dist * tp3_ratio

    conf, explanation = score_confidence(direction, snap, regime, tp2_ratio)
    if conf < (min_confidence + regime.confidence_adj):
        return None

    return SignalRecord(
        symbol=symbol,
        direction=direction,
        entry_price=entry,
        stop_loss=sl,
        tp1=tp1,
        tp2=tp2,
        tp3=tp3,
        confidence=conf,
        strategy_name=strategy_name,
        explanation=explanation,
    )


def calculate_lot_size(
    equity: float,
    risk_pct: float,
    entry_price: float,
    stop_loss: float,
    tick_size: float,
    tick_value: float,
    vol_min: float,
    vol_max: float,
    vol_step: float,
) -> float:
    sl_dist = abs(entry_price - stop_loss)
    if sl_dist <= 0 or tick_size <= 0 or tick_value <= 0 or vol_step <= 0:
        return vol_min
    risk_amount = equity * (risk_pct / 100.0)
    loss_per_lot = (sl_dist / tick_size) * tick_value
    if loss_per_lot <= 0:
        return vol_min
    raw = risk_amount / loss_per_lot
    steps = int(raw // vol_step)
    lots = max(vol_min, min(vol_max, steps * vol_step))
    return round(lots, 2)
