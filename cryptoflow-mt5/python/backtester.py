"""
Event-driven backtester with realistic spread, commission, slippage,
and 3-tier partial take-profit simulation.
"""

from dataclasses import dataclass
from typing import List
from strategy import Direction, SignalRecord


@dataclass
class Bar:
    high: float
    low: float
    close: float


@dataclass
class BacktestResult:
    trades: int
    wins: int
    losses: int
    final_equity: float
    max_drawdown_pct: float


def simulate_trade(
    sig: SignalRecord,
    future_bars: List[Bar],
    lots: float,
    spread_cost: float = 0.0,
    commission_per_lot: float = 7.0,
    slippage: float = 0.0,
) -> float:
    """Simulate a single trade with 40% TP1, 35% TP2, 25% TP3 partial closes."""
    rem = 1.0
    pnl = -(commission_per_lot * lots) - (spread_cost * lots)
    tp1_hit = False
    tp2_hit = False
    sl = sig.stop_loss
    entry = sig.entry_price + (slippage if sig.direction == Direction.BUY else -slippage)

    for bar in future_bars:
        if sig.direction == Direction.BUY:
            if bar.low <= sl:
                pnl += (sl - entry) * lots * rem
                return pnl
            if not tp1_hit and bar.high >= sig.tp1:
                pnl += (sig.tp1 - entry) * lots * 0.40
                rem -= 0.40
                tp1_hit = True
                sl = entry  # Move to breakeven
            if not tp2_hit and bar.high >= sig.tp2:
                pnl += (sig.tp2 - entry) * lots * 0.35
                rem -= 0.35
                tp2_hit = True
            if bar.high >= sig.tp3:
                pnl += (sig.tp3 - entry) * lots * rem
                return pnl
        else:
            if bar.high >= sl:
                pnl += (entry - sl) * lots * rem
                return pnl
            if not tp1_hit and bar.low <= sig.tp1:
                pnl += (entry - sig.tp1) * lots * 0.40
                rem -= 0.40
                tp1_hit = True
                sl = entry
            if not tp2_hit and bar.low <= sig.tp2:
                pnl += (entry - sig.tp2) * lots * 0.35
                rem -= 0.35
                tp2_hit = True
            if bar.low <= sig.tp3:
                pnl += (entry - sig.tp3) * lots * rem
                return pnl

    last_close = future_bars[-1].close if future_bars else entry
    diff = (last_close - entry) if sig.direction == Direction.BUY else (entry - last_close)
    pnl += diff * lots * rem
    return pnl
