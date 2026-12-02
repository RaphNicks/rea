# CryptoFlow-MT5 — Independent Trading Bot

An independent, native **MQL5 Expert Advisor** (`CryptoFlowBot.mq5`) and Python validation suite reconstructing the observable trading engine of CryptoFlowSignals for **Exness MetaTrader 5**.

> **Note:** All original REA files in this repository are preserved untouched. This project lives in `cryptoflow-mt5/`.

---

## 1. Reconstructed vs. Independently Engineered Components

| Component | Status | Details |
|---|---|---|
| Dual-Strategy Modes (Scalp M5/M15, Swing M15/H1) | **Reconstructed (Direct)** | HTF EMA50 alignment required |
| Regime-Adaptive ATR Multipliers (3.5x–5.5x) | **Reconstructed (Direct)** | Adjusts SL distance & confidence threshold |
| 3-Tier Take Profit (TP1, TP2, TP3) | **Reconstructed (Direct)** | Partial closes + breakeven SL move |
| Weighted Confidence Scoring (25/20/15/15/10/10/5) | **Reconstructed (Direct)** | Trend, Entry, R:R, RSI, Volume, Regime, Structure |
| Entry Triggers & Exact R:R Ratios | **Independently Designed** | EMA9/21 pullback + RSI + 1R/2R/3R targets |
| Exness MT5 Execution & Risk Engine | **Independently Designed** | Native `CTrade`, dynamic symbol/lot/filling resolution |

See `docs/INVESTIGATION.md` for the full REA & CryptoFlowSignals evidence report.

---

## 2. Project Structure

```text
cryptoflow-mt5/
├── config/
│   └── demo_safe.set          # Safe default MT5 configuration
├── docs/
│   └── INVESTIGATION.md       # REA & CryptoFlowSignals reverse-engineering report
├── mql5/
│   ├── Experts/
│   │   └── CryptoFlowBot.mq5  # Main MQL5 Expert Advisor
│   └── Include/
│       ├── Config.mqh         # Input parameters & enums
│       ├── Logger.mqh         # File & terminal logging
│       ├── MarketData.mqh     # Exness symbol resolution & specs
│       ├── Indicators.mqh     # EMA9/21/50, HTF EMA50, RSI14, ATR14, Swings
│       ├── RegimeDetector.mqh # Volatility regime & adaptive ATR multiplier
│       ├── ConfidenceScorer.mqh # 8-factor weighted scoring
│       ├── SignalEngine.mqh   # Signal generation & duplicate cooldown
│       ├── RiskManager.mqh    # Risk gates & dynamic lot sizing
│       └── TradeManager.mqh   # CTrade execution & partial TP1/TP2/TP3 closes
├── python/
│   ├── strategy.py            # Python mirror of MQL5 logic
│   ├── backtester.py          # Event-driven backtester with spread/commission/slippage
│   └── tests/
│       └── test_cryptoflow.py # Unit & validation tests
├── README.md
└── USER_GUIDE.md
```

---

## 3. Safety Defaults
- `InpLiveTradingEnabled = false` (blocks real-account orders until explicitly enabled)
- `InpManualConfirmation = true` (alerts signals without auto-executing until disabled)
- `InpEmergencyStop = false` (set `true` to halt all trading immediately)
- Runs 100% locally in MetaTrader 5—never requires your Exness password or withdrawal permissions.
