//+------------------------------------------------------------------+
//|                                                CryptoFlowBot.mq5 |
//|                        CryptoFlowSignals Independent MT5 Bot     |
//+------------------------------------------------------------------+
#property copyright "CryptoFlow-MT5 Independent Reconstruction"
#property version   "1.00"
#property strict

#include "../Include/Config.mqh"
#include "../Include/Logger.mqh"
#include "../Include/MarketData.mqh"
#include "../Include/Indicators.mqh"
#include "../Include/RegimeDetector.mqh"
#include "../Include/ConfidenceScorer.mqh"
#include "../Include/SignalEngine.mqh"
#include "../Include/RiskManager.mqh"
#include "../Include/TradeManager.mqh"

CLogger       *g_logger       = NULL;
CSignalEngine *g_signalEngine = NULL;
CRiskManager  *g_riskManager  = NULL;
CTradeManager *g_tradeManager = NULL;

string g_symbols[];
string g_lastStatus = "Initialized";

void ParseSymbols()
{
   ArrayResize(g_symbols, 0);
   if(InpSymbolsOverride == "")
   {
      int found = CMarketData::DiscoverExnessCryptoSymbols(g_symbols);
      g_logger.Info(StringFormat("Auto-discovered %d tradable Exness crypto symbols.", found));
      return;
   }

   string raw[];
   int count = StringSplit(InpSymbolsOverride, ',', raw);
   for(int i = 0; i < count; i++)
   {
      StringTrimLeft(raw[i]);
      StringTrimRight(raw[i]);
      if(raw[i] == "") continue;
      if(CMarketData::IsTradableSymbol(raw[i]))
      {
         int n = ArraySize(g_symbols);
         ArrayResize(g_symbols, n + 1);
         g_symbols[n] = raw[i];
         g_logger.Info("Added override symbol: " + raw[i]);
      }
      else
      {
         g_logger.Warn("Excluded unavailable/non-tradable symbol (no substitution): " + raw[i]);
      }
   }
}

int OnInit()
{
   g_logger       = new CLogger("CryptoFlowBot.log", InpEnableFileLog);
   g_signalEngine = new CSignalEngine(InpSignalCooldownMin);
   g_riskManager  = new CRiskManager(InpMagicNumber);
   g_tradeManager = new CTradeManager(InpMagicNumber, g_logger);

   ParseSymbols();
   EventSetTimer(InpScanIntervalSec);

   g_logger.Info("CryptoFlowBot initialized. LiveTrading=" + (InpLiveTradingEnabled ? "ON" : "OFF") +
                 " ManualConfirm=" + (InpManualConfirmation ? "ON" : "OFF"));
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   EventKillTimer();
   if(g_logger       != NULL) { delete g_logger;       g_logger = NULL; }
   if(g_signalEngine != NULL) { delete g_signalEngine; g_signalEngine = NULL; }
   if(g_riskManager  != NULL) { delete g_riskManager;  g_riskManager = NULL; }
   if(g_tradeManager != NULL) { delete g_tradeManager; g_tradeManager = NULL; }
   Comment("");
}

void OnTick()
{
   if(g_tradeManager != NULL)
      g_tradeManager.ManageOpenTrades(InpTP1ClosePct, InpTP2ClosePct, InpMoveSLToBEOnTP1);
}

void ProcessStrategy(const string sym, const ENUM_TIMEFRAMES entryTF, const ENUM_TIMEFRAMES htfTF, const string stratName)
{
   SymbolSpecs specs = CMarketData::GetSpecs(sym);
   string reason = "";
   if(!g_riskManager.CanTrade(specs, InpEmergencyStop, InpLiveTradingEnabled,
                              InpMaxOpenPositions, InpMaxDailyLossPct, InpMaxDrawdownPct,
                              InpMaxDailyTrades, InpMaxSpreadPoints, InpUseSessionFilter,
                              InpSessionStartHour, InpSessionEndHour, reason))
   {
      g_lastStatus = sym + ": " + reason;
      return;
   }

   SignalRecord sig = g_signalEngine.EvaluateSymbol(sym, entryTF, htfTF, stratName,
                                                    InpSLBufferPct, InpTP1Ratio, InpTP2Ratio, InpTP3Ratio,
                                                    InpMinConfidence);
   if(!sig.valid) return;

   double lots = g_riskManager.CalculateLotSize(specs, sig.entryPrice, sig.stopLoss, InpRiskPercent);

   if(InpManualConfirmation)
   {
      string msg = StringFormat("[SIGNAL] %s %s (%s) | Conf: %.1f%% | Entry: %.5f SL: %.5f TP1: %.5f TP2: %.5f TP3: %.5f | %s",
                                (sig.direction == DIR_BUY ? "BUY" : "SELL"),
                                sig.symbol, sig.strategyName, sig.confidence,
                                sig.entryPrice, sig.stopLoss, sig.tp1, sig.tp2, sig.tp3, sig.explanation);
      g_logger.Info(msg);
      Alert(msg);
      g_lastStatus = "Manual Signal: " + sig.symbol;
      return;
   }

   if(g_tradeManager.ExecuteSignal(sig, specs, lots))
   {
      g_riskManager.IncrementDailyTrades();
      g_lastStatus = "Executed: " + sig.symbol;
   }
}

void OnTimer()
{
   for(int i = 0; i < ArraySize(g_symbols); i++)
   {
      string sym = g_symbols[i];
      if(InpStrategyMode == MODE_SCALP || InpStrategyMode == MODE_BOTH)
         ProcessStrategy(sym, PERIOD_M5, PERIOD_M15, "SCALP");

      if(InpStrategyMode == MODE_SWING || InpStrategyMode == MODE_BOTH)
         ProcessStrategy(sym, PERIOD_M15, PERIOD_H1, "SWING");
   }

   Comment("CryptoFlowBot v1.00 | Symbols: ", ArraySize(g_symbols),
           " | Open: ", g_riskManager.CountOpenPositions(),
           " | Status: ", g_lastStatus);
}
