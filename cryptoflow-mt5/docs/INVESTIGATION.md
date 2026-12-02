# CryptoFlowSignals & REA Investigation Report

## 1. REA (Reverse Engineer Anything) Investigation

### 1.1 Architecture & Capabilities
REA (`morluto/rea`, forked to `RaphNicks/rea`) is a Model Context Protocol (MCP) server and CLI toolkit designed to connect coding agents to reverse-engineering workflows across:
- **Static JavaScript / Electron / Web**: Route inventory (`javascript-route-inventory.md`), V8/Bun/Deno standalone analysis, Playwright trace inspection.
- **Native Binaries**: Hopper, Ghidra, IDA, Kuna, Cutter, Rizin, objdump, ELF/PE inspection.
- **Mobile & Managed Runtimes**: Android APK/JADX/APKTool, .NET assemblies, IL2CPP metadata, Python `.pyc` / packaged apps, Erlang BEAM, Go, Rust.
- **Runtime & Network**: Frida instrumentation, PCAP / HTTP3 capture lab.

### 1.2 Limitations & Environment Constraints
- Static JavaScript analysis requires no native disassembler, whereas native binary analysis requires Hopper/Ghidra/IDA/Kuna.
- On Linux, process ownership checks require a `procps`-compatible `ps`.
- REA cannot bypass server-side authentication, paywalls, or private backend APIs.

---

## 2. Target Software Investigation: CryptoFlowSignals

- **Target URL**: `https://cryptoflowsignals.com/`
- **Auth Entry Point**: `https://cryptoflowsignals.com/auth?ref=LAUPNGNW`

### 2.1 Observable Public Features (Direct Evidence)
From the publicly accessible landing page (`BOT ENGINE v2.5`):
1. **Dual-Strategy Modes**:
   - **SCALP MODE**: 5-minute (`M5`) entry validated against 15-minute (`M15`) `EMA50` bias.
   - **SWING MODE**: 15-minute (`M15`) entry validated against 1-hour (`H1`) `EMA50` bias.
   - **HTF Alignment**: Requires higher-timeframe alignment before executing any trade.
2. **Built-In Risk Engine**:
   - **Regime-Adaptive ATR Multipliers**: `3.5x` to `5.5x` based on volatility regime.
   - **Auto Stop-Loss Placement**: Market structure + swing highs/lows + `3%` execution buffer.
   - **Three-Tier Take-Profit System**: `TP1` (conservative) → `TP2` (target) → `TP3` (extended).
3. **AI Confidence Scoring (Weighted System)**:
   - Trend: `25 pts`
   - Entry: `20 pts`
   - Risk-Reward: `15 pts`
   - RSI: `15 pts`
   - Volume: `10 pts`
   - Volatility: `10 pts`
   - Structure: `5 pts`
   - Conviction tiers: High Conviction (`85–100%`), Standard (`75–84.9%`), Low Conviction (`70–74.9%`).
4. **Live Market Regime Detection**:
   - Analyzes BTC momentum, volume, and price action.
   - Adjusts ATR multipliers for stop-loss protection.
   - Modifies confidence thresholds based on market state.
   - Updates every 60 seconds.

### 2.2 Evidence Classification: Verified vs. Independently Designed

| Component | Evidence Status | Notes |
|---|---|---|
| Dual-timeframe Scalp (M5/M15) & Swing (M15/H1) | **Direct** | Explicitly documented on `cryptoflowsignals.com` |
| EMA50 Higher-Timeframe Bias | **Direct** | Explicitly documented |
| Regime-Adaptive ATR Multiplier (3.5x–5.5x) | **Direct** | Explicitly documented |
| 3-Tier Take Profit (TP1, TP2, TP3) | **Direct** | Explicitly documented |
| Weighted Confidence Scoring (25/20/15/15/10/10/5) | **Direct** | Explicitly documented |
| Exact Entry Trigger Conditions | **Unavailable (Auth-gated)** | Independently engineered using EMA21/EMA9 pullback + RSI + structure |
| Exact TP1/TP2/TP3 R:R Ratios | **Unavailable (Auth-gated)** | Independently engineered (1.0R / 2.0R / 3.0R) |
| Exact BTC Regime Formula | **Unavailable (Auth-gated)** | Independently engineered using ATR ratio + EMA slope + volume ratio |
| Server-side Signal Feed & Exchange API | **Unavailable (Auth-gated)** | Replaced with native MQL5 on-chart/multi-symbol execution for Exness MT5 |

---

## 3. Exness MetaTrader 5 Integration Notes
- **Symbol Naming**: Exness crypto CFDs typically use `BTCUSDm`, `ETHUSDm`, `SOLUSDm` (Standard/Pro/Raw) or `BTCUSD`, `ETHUSD`, `SOLUSD` depending on account type. The EA auto-resolves symbols with or without the `m` suffix.
- **Order Filling**: Exness MT5 accounts may require `ORDER_FILLING_IOC`, `ORDER_FILLING_FOK`, or `ORDER_FILLING_RETURN` depending on symbol execution mode. The EA queries `SYMBOL_FILLING_MODE` dynamically.
- **Volume & Stop-Level**: Queries `SYMBOL_VOLUME_MIN`, `SYMBOL_VOLUME_MAX`, `SYMBOL_VOLUME_STEP`, and `SYMBOL_TRADE_STOPS_LEVEL` dynamically—no hardcoded lot sizes or leverage assumptions.
- **Security**: Runs 100% locally inside MT5. Never requires Exness passwords or withdrawal permissions.
