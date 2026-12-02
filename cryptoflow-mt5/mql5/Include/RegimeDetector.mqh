//+------------------------------------------------------------------+
//|                                               RegimeDetector.mqh |
//|                        CryptoFlowSignals Independent MT5 Bot     |
//+------------------------------------------------------------------+
#property strict
#include "Config.mqh"
#include "Indicators.mqh"

struct RegimeState
{
   ENUM_MARKET_REGIME regime;
   double             atrMultiplier;        // 3.5x to 5.5x
   double             confidenceThresholdAdj;
   string             description;
};

class CRegimeDetector
{
public:
   static RegimeState Evaluate(const IndicatorSnapshot &snap)
   {
      RegimeState state;
      state.regime = REGIME_NORMAL;
      state.atrMultiplier = 4.2;
      state.confidenceThresholdAdj = 0.0;
      state.description = "Normal";

      if(!snap.valid || snap.atr50Avg <= 0)
         return state;

      double volRatio = snap.atr14 / snap.atr50Avg;
      double emaSpreadPct = MathAbs(snap.ema9 - snap.ema50) / snap.priceClose * 100.0;

      if(volRatio >= 1.45)
      {
         state.regime = REGIME_HIGH_VOL;
         state.atrMultiplier = 5.5;
         state.confidenceThresholdAdj = 5.0; // Stricter in high volatility
         state.description = "High Volatility (ATR Ratio " + DoubleToString(volRatio, 2) + ")";
      }
      else if(volRatio <= 0.70)
      {
         state.regime = REGIME_LOW_VOL;
         state.atrMultiplier = 3.5;
         state.confidenceThresholdAdj = 2.0;
         state.description = "Low Volatility (ATR Ratio " + DoubleToString(volRatio, 2) + ")";
      }
      else if(emaSpreadPct >= 0.60)
      {
         state.regime = REGIME_TRENDING;
         state.atrMultiplier = 4.0;
         state.confidenceThresholdAdj = 0.0;
         state.description = "Trending (EMA Spread " + DoubleToString(emaSpreadPct, 2) + "%)";
      }
      else
      {
         state.regime = REGIME_NORMAL;
         state.atrMultiplier = 4.5;
         state.confidenceThresholdAdj = 0.0;
         state.description = "Normal (ATR Ratio " + DoubleToString(volRatio, 2) + ")";
      }

      return state;
   }
};
