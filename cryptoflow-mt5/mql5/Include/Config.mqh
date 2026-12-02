//+------------------------------------------------------------------+
//|                                                       Config.mqh |
//|                        CryptoFlowSignals Independent MT5 Bot     |
//|                                                                  |
//+------------------------------------------------------------------+
#property copyright "CryptoFlow-MT5 Independent Reconstruction"
#property strict

enum ENUM_STRATEGY_MODE
{
   MODE_SCALP = 0,   // Scalp Mode (M5 entry / M15 EMA50 bias)
   MODE_SWING = 1,   // Swing Mode (M15 entry / H1 EMA50 bias)
   MODE_BOTH  = 2    // Both Scalp & Swing
};

enum ENUM_SIGNAL_DIRECTION
{
   DIR_NONE = 0,
   DIR_BUY  = 1,
   DIR_SELL = -1
};

enum ENUM_MARKET_REGIME
{
   REGIME_LOW_VOL    = 0,  // Low Volatility
   REGIME_NORMAL     = 1,  // Normal Volatility
   REGIME_HIGH_VOL   = 2,  // High Volatility
   REGIME_TRENDING   = 3   // Strong Trend
};

//--- Trading Mode & Safety Gates
input group "=== 1. Safety & Execution Mode ==="
input bool               InpLiveTradingEnabled = false;       // Enable Live Trading (MUST be true for real accounts)
input bool               InpManualConfirmation = true;        // Manual Confirmation Mode (alerts only, no auto-order)
input bool               InpEmergencyStop      = false;       // Emergency Disable Switch
input ulong              InpMagicNumber        = 20261202;    // EA Magic Number

//--- Strategy & Scanning
input group "=== 2. Strategy & Market Scanning ==="
input ENUM_STRATEGY_MODE InpStrategyMode       = MODE_BOTH;   // Strategy Mode
input string             InpSymbolsOverride    = "";          // Optional Symbol Override (empty = Auto-Discover Exness Crypto)
input int                InpScanIntervalSec    = 60;          // Market Scan Interval (seconds)
input int                InpSignalCooldownMin  = 360;         // Duplicate Signal Cooldown (minutes, 360 = 6h)
input double             InpMinConfidence      = 75.0;        // Minimum Confidence Score (0-100)

//--- 6-Layer Quality Control Filters
input group "=== 2b. 6-Layer Quality Control ==="
input double             InpMinAtrPct          = 1.5;         // Min ATR% Volatility Filter
input double             InpMaxAtrPct          = 12.0;        // Max ATR% Volatility Filter
input double             InpCrossoverVolMult   = 1.5;         // Crossover Setup Min Volume Multiplier
input double             InpRetestVolMult      = 0.8;         // Retest Setup Min Volume Multiplier
input double             InpRsiExtremeLow      = 25.0;        // Reject LONG if RSI < this
input double             InpRsiExtremeHigh     = 75.0;        // Reject SHORT if RSI > this
input double             InpHtfTolerancePct    = 2.0;         // Swing HTF EMA50 Tolerance (%)

//--- Risk Management
input group "=== 3. Risk Management ==="
input double             InpRiskPercent        = 1.0;         // Risk Per Trade (% of Equity)
input int                InpMaxOpenPositions   = 3;           // Max Simultaneous Positions
input double             InpMaxDailyLossPct    = 3.0;         // Max Daily Loss (% of Start-of-Day Equity)
input double             InpMaxDrawdownPct     = 10.0;        // Max Total Drawdown (% from Peak Equity)
input int                InpMaxDailyTrades     = 10;          // Max Trades Per Day
input int                InpMaxSpreadPoints    = 500;         // Max Allowed Spread (points)

//--- Session Filter
input group "=== 4. Trading Session (Server Time) ==="
input bool               InpUseSessionFilter   = false;       // Enable Trading Session Filter
input int                InpSessionStartHour   = 0;           // Session Start Hour (0-23)
input int                InpSessionEndHour     = 23;          // Session End Hour (0-23)

//--- Take Profit & Stop Loss
input group "=== 5. Stop Loss & 3-Tier Take Profit ==="
input double             InpSLBufferPct        = 3.0;         // Stop-Loss Execution Buffer (%)
input double             InpTP1Ratio           = 1.0;         // TP1 Risk:Reward Ratio
input double             InpTP2Ratio           = 2.0;         // TP2 Risk:Reward Ratio
input double             InpTP3Ratio           = 3.0;         // TP3 Risk:Reward Ratio
input double             InpTP1ClosePct        = 40.0;        // % Volume to Close at TP1
input double             InpTP2ClosePct        = 35.0;        // % Volume to Close at TP2
input bool               InpMoveSLToBEOnTP1    = true;        // Move SL to Breakeven after TP1

//--- Logging
input group "=== 6. Logging ==="
input bool               InpEnableFileLog      = true;        // Write Logs to MQL5/Files/CryptoFlowBot.log
