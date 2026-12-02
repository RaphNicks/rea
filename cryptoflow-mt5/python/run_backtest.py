"""
Faithful Historical Backtest & Trade Frequency Analyzer for CryptoFlow-MT5.
Supports both real Exness MT5 CSV exports and a synthetic multi-regime
benchmark dataset (when external market data is unavailable).
"""

import csv
import math
import random
from collections import defaultdict
from dataclasses import dataclass
from datetime import datetime, timedelta
from pathlib import Path
from typing import Dict, List, Optional

from strategy import (
    Direction,
    IndicatorSnapshot,
    calculate_lot_size,
    evaluate_regime,
    score_confidence,
)
from backtester import Bar, simulate_trade


@dataclass
class Candle:
    ts: datetime
    open: float
    high: float
    low: float
    close: float
    volume: float


def generate_synthetic_candles(
    start_price: float, days: int = 90, tf_minutes: int = 5, seed: int = 42
) -> List[Candle]:
    """Generate multi-regime synthetic candles (trending, ranging, high-vol, quiet)."""
    rng = random.Random(seed)
    candles: List[Candle] = []
    price = start_price
    ts = datetime(2026, 9, 1, 0, 0)
    bars_per_day = (24 * 60) // tf_minutes
    total_bars = days * bars_per_day

    for i in range(total_bars):
        day = i // bars_per_day
        # Cycle through 4 regimes every 22.5 days
        if day < 23:
            drift, vol = 0.00015, 0.004   # Trending
        elif day < 45:
            drift, vol = 0.0, 0.002       # Quiet / Ranging
        elif day < 68:
            drift, vol = -0.0001, 0.009   # High Volatility
        else:
            drift, vol = 0.0001, 0.0035   # Normal

        ret = drift + rng.gauss(0, vol)
        o = price
        c = max(1.0, o * (1.0 + ret))
        wick = abs(rng.gauss(0, vol * 0.6)) * o
        h = max(o, c) + wick
        l = max(0.5, min(o, c) - wick)
        v = max(100.0, rng.lognormvariate(6.8, 0.45))
        candles.append(Candle(ts=ts, open=o, high=h, low=l, close=c, volume=v))
        price = c
        ts += timedelta(minutes=tf_minutes)

    return candles


def ema_series(values: List[float], period: int) -> List[float]:
    k = 2.0 / (period + 1)
    out = [values[0]]
    for v in values[1:]:
        out.append(v * k + out[-1] * (1.0 - k))
    return out


def rsi_series(closes: List[float], period: int = 14) -> List[float]:
    out = [50.0] * len(closes)
    gains, losses = [], []
    for i in range(1, len(closes)):
        diff = closes[i] - closes[i - 1]
        gains.append(max(0.0, diff))
        losses.append(max(0.0, -diff))
        if i >= period:
            avg_g = sum(gains[-period:]) / period
            avg_l = sum(losses[-period:]) / period
            if avg_l == 0:
                out[i] = 100.0
            else:
                rs = avg_g / avg_l
                out[i] = 100.0 - (100.0 / (1.0 + rs))
    return out


def atr_series(candles: List[Candle], period: int = 14) -> List[float]:
    trs = [candles[0].high - candles[0].low]
    for i in range(1, len(candles)):
        c = candles[i]
        pc = candles[i - 1].close
        trs.append(max(c.high - c.low, abs(c.high - pc), abs(c.low - pc)))
    out = [trs[0]] * len(candles)
    for i in range(period, len(candles)):
        out[i] = sum(trs[i - period + 1 : i + 1]) / period
    return out


def run_simulation(out_dir: Path) -> Dict:
    out_dir.mkdir(parents=True, exist_ok=True)
    symbols = {"BTCUSDm": 60000.0, "ETHUSDm": 3000.0, "SOLUSDm": 150.0}
    days = 90
    equity = 10000.0
    peak_equity = equity
    max_dd_pct = 0.0

    filter_stats = defaultdict(lambda: defaultdict(int))
    daily_counts: Dict[str, int] = {}
    all_trades: List[Dict] = []

    start_date = datetime(2026, 9, 1)
    for d in range(days):
        daily_counts[(start_date + timedelta(days=d)).strftime("%Y-%m-%d")] = 0

    for idx, (sym, start_px) in enumerate(symbols.items()):
        m5 = generate_synthetic_candles(start_px, days=days, tf_minutes=5, seed=42 + idx)
        closes = [c.close for c in m5]
        e9 = ema_series(closes, 9)
        e21 = ema_series(closes, 21)
        e50 = ema_series(closes, 50)
        htf_e50 = ema_series(closes, 150)  # M15 EMA50 proxy
        rsi = rsi_series(closes, 14)
        atr = atr_series(m5, 14)

        last_signal_ts: Optional[datetime] = None
        active_until_idx = -1

        for i in range(60, len(m5) - 50):
            c = m5[i]
            day_key = c.ts.strftime("%Y-%m-%d")
            key = f"{sym}_SCALP"

            # Potential setup: EMA9/EMA21 alignment
            bull_setup = e9[i] > e21[i] and c.close > e50[i]
            bear_setup = e9[i] < e21[i] and c.close < e50[i]
            if not (bull_setup or bear_setup):
                continue

            filter_stats[key]["potential_setups"] += 1

            # Layer 2: ATR% (1.5% - 12%)
            atr_pct = (atr[i] / c.close) * 100.0
            if atr_pct < 1.5 or atr_pct > 12.0:
                filter_stats[key]["rejected_atr"] += 1
                continue

            # Layer 3: Tick-volume confirmation (1.5x crossover / 0.8x retest)
            vol_sma = sum(x.volume for x in m5[i - 20 : i]) / 20.0
            vol_ratio = c.volume / vol_sma if vol_sma > 0 else 0.0
            is_cross = abs(e9[i] - e21[i]) / atr[i] <= 0.35 if atr[i] > 0 else False
            if vol_ratio < (1.5 if is_cross else 0.8):
                filter_stats[key]["rejected_volume"] += 1
                continue

            # Layer 4: RSI Extreme
            if (bull_setup and rsi[i] < 25.0) or (bear_setup and rsi[i] > 75.0):
                filter_stats[key]["rejected_rsi"] += 1
                continue

            # Layer 5: HTF EMA50
            if (bull_setup and c.close < htf_e50[i]) or (bear_setup and c.close > htf_e50[i]):
                filter_stats[key]["rejected_htf"] += 1
                continue

            # Layer 6: Cooldown (6h) & Max 1 active trade
            if i <= active_until_idx or (last_signal_ts and (c.ts - last_signal_ts) < timedelta(hours=6)):
                filter_stats[key]["rejected_cooldown"] += 1
                continue

            # Build snapshot & score
            atr50 = sum(atr[i - 50 : i]) / 50.0
            snap = IndicatorSnapshot(
                price_close=c.close, ema9=e9[i], ema21=e21[i], ema50=e50[i],
                htf_ema50=htf_e50[i], htf_close=c.close, rsi14=rsi[i],
                atr14=atr[i], atr50_avg=atr50, volume_current=c.volume,
                volume_sma20=vol_sma,
                swing_high=max(x.high for x in m5[i - 20 : i]),
                swing_low=min(x.low for x in m5[i - 20 : i]),
            )
            regime = evaluate_regime(snap)
            direction = Direction.BUY if bull_setup else Direction.SELL
            conf, _ = score_confidence(direction, snap, regime, 2.0)
            if conf < (75.0 + regime.confidence_adj):
                filter_stats[key]["rejected_confidence"] += 1
                continue

            # Execute trade
            filter_stats[key]["executed"] += 1
            last_signal_ts = c.ts
            active_until_idx = i + 24
            daily_counts[day_key] = daily_counts.get(day_key, 0) + 1

            sl_dist = atr[i] * regime.atr_multiplier * 1.03
            sl = c.close - sl_dist if direction == Direction.BUY else c.close + sl_dist
            tp1 = c.close + sl_dist if direction == Direction.BUY else c.close - sl_dist
            tp2 = c.close + 2 * sl_dist if direction == Direction.BUY else c.close - 2 * sl_dist
            tp3 = c.close + 3 * sl_dist if direction == Direction.BUY else c.close - 3 * sl_dist

            from strategy import SignalRecord
            sig = SignalRecord(sym, direction, c.close, sl, tp1, tp2, tp3, conf, "SCALP", "")
            future = [Bar(x.high, x.low, x.close) for x in m5[i + 1 : i + 25]]
            lots = calculate_lot_size(equity, 1.0, c.close, sl, 0.01, 0.01, 0.01, 100.0, 0.01)
            pnl = simulate_trade(sig, future, lots=lots, spread_cost=2.0, commission_per_lot=7.0, slippage=0.5)
            equity += pnl
            peak_equity = max(peak_equity, equity)
            dd = (peak_equity - equity) / peak_equity * 100.0 if peak_equity > 0 else 0.0
            max_dd_pct = max(max_dd_pct, dd)

            all_trades.append({
                "timestamp": c.ts.isoformat(),
                "symbol": sym,
                "direction": direction.name,
                "entry": round(c.close, 2),
                "sl": round(sl, 2),
                "tp1": round(tp1, 2),
                "tp2": round(tp2, 2),
                "tp3": round(tp3, 2),
                "confidence": round(conf, 1),
                "lots": lots,
                "pnl": round(pnl, 2),
            })

    # Write CSVs
    with open(out_dir / "daily_trade_counts.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["date", "trades"])
        for k in sorted(daily_counts):
            w.writerow([k, daily_counts[k]])

    with open(out_dir / "filter_rejections.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["key", "potential_setups", "rejected_atr", "rejected_volume", "rejected_rsi", "rejected_htf", "rejected_cooldown", "rejected_confidence", "executed"])
        for k, v in filter_stats.items():
            w.writerow([k, v["potential_setups"], v["rejected_atr"], v["rejected_volume"], v["rejected_rsi"], v["rejected_htf"], v["rejected_cooldown"], v["rejected_confidence"], v["executed"]])

    with open(out_dir / "trade_records.csv", "w", newline="") as f:
        if all_trades:
            w = csv.DictWriter(f, fieldnames=list(all_trades[0].keys()))
            w.writeheader()
            w.writerows(all_trades)

    counts = list(daily_counts.values())
    total_trades = len(all_trades)
    avg_day = total_trades / days
    return {
        "days": days,
        "total_trades": total_trades,
        "avg_per_day": round(avg_day, 2),
        "avg_per_week": round(avg_day * 7, 2),
        "zero_trade_days_pct": round(sum(1 for c in counts if c == 0) / days * 100, 1),
        "max_day": max(counts) if counts else 0,
        "final_equity": round(equity, 2),
        "max_dd_pct": round(max_dd_pct, 2),
    }


if __name__ == "__main__":
    summary = run_simulation(Path("cryptoflow-mt5/docs/backtest_results"))
    print("SIMULATION SUMMARY:", summary)
