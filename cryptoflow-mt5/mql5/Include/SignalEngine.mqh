//+------------------------------------------------------------------+
//|                                                 SignalEngine.mqh |
//|                        CryptoFlowSignals Independent MT5 Bot     |
//+------------------------------------------------------------------+
#property strict
#include "Config.mqh"
#include "MarketData.mqh"
#include "Indicators.mqh"
#include "RegimeDetector.mqh"
#include "ConfidenceScorer.mqh"

struct SignalRecord
{
   string                symbol;
   ENUM_SIGNAL_DIRECTION direction;
   double                entryPrice;
   double                stopLoss;
   double                tp1;
   double                tp2;
   double                tp3;
   double                confidence;
   string                strategyName;
   ENUM_TIMEFRAMES       timeframe;
   datetime              timestamp;
   string                explanation;
   bool                  valid;
};

struct CooldownEntry
{
   string   key;
   datetime lastSignalTime;
};

class CSignalEngine
{
private:
   CooldownEntry m_cooldowns[];
   int           m_cooldownMinutes;

   bool IsOnCooldown(const string symbol, const string strategy)
   {
      string key = symbol + "_" + strategy;
      datetime now = TimeCurrent();
      for(int i = 0; i < ArraySize(m_cooldowns); i++)
      {
         if(m_cooldowns[i].key == key)
         {
            if((now - m_cooldowns[i].lastSignalTime) < m_cooldownMinutes * 60)
               return true;
            m_cooldowns[i].lastSignalTime = now;
            return false;
         }
      }
      int n = ArraySize(m_cooldowns);
      ArrayResize(m_cooldowns, n + 1);
      m_cooldowns[n].key = key;
      m_cooldowns[n].lastSignalTime = now;
      return false;
   }

public:
   CSignalEngine(const int cooldownMinutes = 60)
   {
      m_cooldownMinutes = cooldownMinutes;
   }

   SignalRecord EvaluateSymbol(const string symbol,
                               const ENUM_TIMEFRAMES entryTF,
                               const ENUM_TIMEFRAMES htfTF,
                               const string strategyName,
                               const double slBufferPct,
                               const double tp1Ratio,
                               const double tp2Ratio,
                               const double tp3Ratio,
                               const double minConfidence)
   {
      SignalRecord sig;
      sig.valid = false;
      sig.symbol = symbol;
      sig.strategyName = strategyName;
      sig.timeframe = entryTF;
      sig.timestamp = TimeCurrent();

      IndicatorSnapshot snap;
      if(!CIndicators::ComputeSnapshot(symbol, entryTF, htfTF, snap))
         return sig;

      //--- Layer 2: Volatility Filter (1.5% - 12% ATR%)
      double atrPct = (snap.atr14 / snap.priceClose) * 100.0;
      if(atrPct < InpMinAtrPct || atrPct > InpMaxAtrPct)
         return sig;

      RegimeState regime = CRegimeDetector::Evaluate(snap);

      //--- Layer 5: HTF EMA50 Directional Filter (with 2% tolerance for Swing)
      double tol = (strategyName == "SWING") ? (InpHtfTolerancePct / 100.0) : 0.0;
      bool htfBull = (snap.htfClose >= snap.htfEma50 * (1.0 - tol));
      bool htfBear = (snap.htfClose <= snap.htfEma50 * (1.0 + tol));

      //--- Setup Type Detection: Crossover vs Retest (Layer 3)
      double volRatio = (snap.volumeSma20 > 0) ? (snap.volumeCurrent / snap.volumeSma20) : 0.0;
      bool isCrossover = (MathAbs(snap.ema9 - snap.ema21) / snap.atr14 <= 0.35);
      double reqVolMult = isCrossover ? InpCrossoverVolMult : InpRetestVolMult;
      if(volRatio < reqVolMult)
         return sig;

      //--- Determine directional bias + Layer 4: RSI Extreme Filter
      ENUM_SIGNAL_DIRECTION dir = DIR_NONE;
      if(htfBull && snap.ema9 > snap.ema21 && snap.priceClose > snap.ema50 &&
         snap.rsi14 >= InpRsiExtremeLow && snap.rsi14 < 72.0)
         dir = DIR_BUY;
      else if(htfBear && snap.ema9 < snap.ema21 && snap.priceClose < snap.ema50 &&
              snap.rsi14 <= InpRsiExtremeHigh && snap.rsi14 > 28.0)
         dir = DIR_SELL;

      if(dir == DIR_NONE)
         return sig;

      double ask = SymbolInfoDouble(symbol, SYMBOL_ASK);
      double bid = SymbolInfoDouble(symbol, SYMBOL_BID);
      if(ask <= 0 || bid <= 0) return sig;

      double entry = (dir == DIR_BUY) ? ask : bid;
      double atrDist = snap.atr14 * regime.atrMultiplier;
      double buffer  = atrDist * (slBufferPct / 100.0);

      double rawSL = 0.0;
      if(dir == DIR_BUY)
      {
         double structSL = snap.swingLow - buffer;
         double atrSL    = entry - atrDist - buffer;
         rawSL = MathMin(structSL, atrSL);
      }
      else
      {
         double structSL = snap.swingHigh + buffer;
         double atrSL    = entry + atrDist + buffer;
         rawSL = MathMax(structSL, atrSL);
      }

      double slDist = MathAbs(entry - rawSL);
      if(slDist <= 0) return sig;

      double tp1 = (dir == DIR_BUY) ? entry + slDist * tp1Ratio : entry - slDist * tp1Ratio;
      double tp2 = (dir == DIR_BUY) ? entry + slDist * tp2Ratio : entry - slDist * tp2Ratio;
      double tp3 = (dir == DIR_BUY) ? entry + slDist * tp3Ratio : entry - slDist * tp3Ratio;

      ConfidenceResult conf = CConfidenceScorer::Score(dir, snap, regime, tp2Ratio);
      double requiredConf = minConfidence + regime.confidenceThresholdAdj;

      if(conf.totalScore < requiredConf)
         return sig;

      if(IsOnCooldown(symbol, strategyName))
         return sig;

      sig.direction   = dir;
      sig.entryPrice  = CMarketData::NormalizePrice(symbol, entry);
      sig.stopLoss    = CMarketData::NormalizePrice(symbol, rawSL);
      sig.tp1         = CMarketData::NormalizePrice(symbol, tp1);
      sig.tp2         = CMarketData::NormalizePrice(symbol, tp2);
      sig.tp3         = CMarketData::NormalizePrice(symbol, tp3);
      sig.confidence  = conf.totalScore;
      sig.explanation = conf.explanation;
      sig.valid       = true;
      return sig;
   }
};
