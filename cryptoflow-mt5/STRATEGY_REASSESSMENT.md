# Strategy Reassessment: Are We Rebuilding the Actual CryptoFlowSignals Bot?

## Evidence Classification Framework
Every claim and component in this reassessment is classified into one of four categories:
- **Category A (Directly Observed)**: Behaviour, data, or rules directly observed on `cryptoflowsignals.com` (e.g., live feed snippets, UI elements).
- **Category B (Explicitly Advertised)**: Quantitative or structural rules explicitly stated in CryptoFlowSignals' public documentation/landing page.
- **Category C (Inferred)**: Technical assumptions inferred from advertised rules.
- **Category D (Independently Implemented)**: Design decisions created independently because the proprietary server-side logic is not publicly accessible.

---

## 1. What We Genuinely Know About the Original Bot

From `https://cryptoflowsignals.com/` (including the 6-Layer Bot Quality Control and Bot Engine v2.5 specifications):
1. **Dual-Strategy Modes (Category B)**:
   - **Scalp Mode**: 5-minute (`M5`) entry validated against 15-minute (`M15`) `EMA50` bias.
   - **Swing Mode**: 15-minute (`M15`) entry validated against 1-hour (`H1`) `EMA50` bias.
2. **6-Layer Quality Control Filters (Category B)**:
   - **Liquidity Filter**: Top-90 pairs by 24h volume (min `$50M`).
   - **Volatility Filter**: Rejects markets with `<1.5% ATR` (dead) or `>12% ATR` (overheated).
   - **Volume Confirmation**: **Crossover setups** require `1.5x` average volume; **Retest setups** allow `0.8x` average volume.
   - **RSI Extreme Filter**: Rejects `RSI < 25` for LONG and `RSI > 75` for SHORT.
   - **HTF Directional Filter**: Swing trades must align with `1h EMA50` (LONG above, SHORT below, with a **2% tolerance**).
   - **Deduplication System**: 6-hour cooldown per pair; max 1 active trade per pair.
3. **Risk & Exit Architecture (Category B)**:
   - Regime-adaptive ATR multipliers (`3.5x` to `5.5x`).
   - Stop-loss placement: Market structure + swing highs/lows + `3%` execution buffer.
   - Three-tier take-profit system (`TP1`, `TP2`, `TP3`).
   - Weighted confidence scoring: Trend (`25`), Entry (`20`), Risk-Reward (`15`), RSI (`15`), Volume (`10`), Volatility (`10`), Structure (`5`).
   - Conviction tiers: High (`85–100%`), Standard (`75–84.9%`), Low (`70–74.9%`).
4. **Execution Environment (Category B)**:
   - Connects via trade-only API keys to **Binance, Bybit, OKX, MEXC, BingX, and Kraken** for **Spot and Futures** trading across 150+ crypto pairs.
   - **Not** an MT5 CFD bot natively; Exness MT5 integration is an independent adaptation.

---

## 2. What We Do Not Know

- **Exact Setup Definitions**: While we know there are *Crossover* and *Retest* setups, the exact indicator/price-action conditions for those crossovers and retests are **not** disclosed.
- **Institutional / Price-Action Concepts**: Publicly accessible evidence does **not** confirm or reveal any use of liquidity sweeps, order blocks, fair value gaps (FVGs), BOS/CHOCH, Fibonacci levels, or session-based rules.
- **Exact TP1/TP2/TP3 Ratios & Partial Close Percentages**: The exact R:R multiples or percentage splits at each TP tier are not published.
- **Exact BTC Regime Formula**: We know it analyzes BTC momentum, volume, and price action every 60 seconds, but the exact mathematical formula is server-side.
- **Genuine Historical Signal Records**: Publicly visible trade tickers (e.g., `ORCAUSDT -> TP3 Hit +3.3%`) show only pair, TP tier hit, and percentage gain—not entry price, SL price, timestamp, or confidence score.

---

## 3. Audit of Current Implementation (`cryptoflow-mt5/`)

| Component | Current Implementation | Classification | Assessment |
|---|---|---|---|
| **Scalp (M5/M15) & Swing (M15/H1) EMA50** | `SignalEngine.mqh` | **Category B** | Matches advertised timeframes and EMA50 bias, though missing the **2% tolerance** on Swing HTF alignment. |
| **EMA9/EMA21 Entry** | `SignalEngine.mqh` | **Category D** | Independently invented; original bot mentions *Crossover* and *Retest* setups, not specifically EMA9/EMA21. |
| **RSI(14) Rules** | `SignalEngine.mqh` (`40–72` Buy, `28–60` Sell) | **Category D** | Independently invented; original bot's RSI Extreme Filter specifically rejects `<25` (LONG) and `>75` (SHORT). |
| **ATR(14)/ATR(50) Regime** | `RegimeDetector.mqh` (`3.5x–5.5x`) | **Category B / D** | Multiplier range (`3.5x–5.5x`) is **Category B**; using `ATR14/ATR50` ratio is **Category D** (original uses BTC momentum/volume). |
| **Volatility Filter (`1.5%–12% ATR`)** | Not implemented | **Gap** | Advertised in Filter 2 but not yet enforced in `SignalEngine.mqh`. |
| **1R / 2R / 3R Take-Profit Levels** | `Config.mqh` | **Category D** | Independently invented R:R ratios. |
| **Confidence Scoring** | `ConfidenceScorer.mqh` (`25/20/15/15/10/10/5`) | **Category B / D** | Point weights are **Category B**; internal sub-scoring formulas are **Category D**. |
| **Deduplication Cooldown** | `SignalEngine.mqh` (`60 min` default) | **Category B / D** | Mechanism is **Category B**, but default should be `360 min` (6 hours) to match Filter 6. |
| **Exness MT5 Execution & Risk** | `MarketData.mqh`, `RiskManager.mqh`, `TradeManager.mqh` | **Category D** | Independently engineered for Exness MT5 CFDs (vs. Spot/Futures on crypto exchanges). |

---

## 4. Original Execution Environment vs. Exness MT5

- **Original**: Crypto exchanges (Binance, Bybit, OKX, MEXC, BingX, Kraken) trading **Spot & Perpetual Futures** (`USDT` pairs, 24/7, maker/taker fees, funding rates).
- **Exness MT5**: **CFD** instruments (`BTCUSDm`, `ETHUSDm`, `SOLUSDm`), broker-defined spreads, swap/overnight fees, `SYMBOL_TRADE_STOPS_LEVEL` restrictions, and lot-step sizing.

---

## 5. What Additional Evidence Would Materially Improve Reconstruction
1. **Legitimate Signal Logs**: Real-time or historical signal outputs showing exact entry, SL, TP1/TP2/TP3, timeframe, and confidence score.
2. **Chart Screenshots of Setups**: Visual examples of *Crossover* vs. *Retest* entries to replace the generic EMA9/EMA21 trigger.

---

## 6. How Closely Can This Be Considered a Reconstruction?
The current implementation is an **architectural and parameter-level reconstruction** of CryptoFlowSignals' publicly documented framework (dual-timeframe EMA50, 3.5x–5.5x ATR SL, 3-tier TP, weighted confidence scoring, and risk gates), paired with **independently engineered** entry triggers and Exness MT5 execution. It is **not** a 1:1 clone of the proprietary server-side algorithm.

---

## 7. Revised Strategy-Development Recommendation
Before adding new indicators, the next development step (if desired) should align existing parameters with the newly discovered **6-Layer Quality Control** rules:
1. Add the **1.5%–12% ATR% Volatility Filter** (Filter 2).
2. Implement distinct **Crossover (1.5x volume)** and **Retest (0.8x volume)** setup paths (Filter 3).
3. Update the **RSI Extreme Filter** to `<25` (LONG) / `>75` (SHORT) (Filter 4).
4. Add the **2% tolerance** to the 1h `EMA50` Swing filter (Filter 5).
5. Change default `InpSignalCooldownMin` from `60` to `360` (6 hours, Filter 6).
