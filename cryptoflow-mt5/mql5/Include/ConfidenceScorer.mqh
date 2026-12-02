//+------------------------------------------------------------------+
//|                                             ConfidenceScorer.mqh |
//|                        CryptoFlowSignals Independent MT5 Bot     |
//+------------------------------------------------------------------+
#property strict
#include "Config.mqh"
#include "Indicators.mqh"
#include "RegimeDetector.mqh"

struct ConfidenceResult
{
   double totalScore;
   string tier;
   string explanation;
};

class CConfidenceScorer
{
public:
   static ConfidenceResult Score(const ENUM_SIGNAL_DIRECTION dir,
                                 const IndicatorSnapshot &snap,
                                 const RegimeState &regime,
                                 const double riskRewardTP2)
   {
      ConfidenceResult res;
      res.totalScore = 0.0;
      res.tier = "Below Threshold";
      res.explanation = "";

      if(dir == DIR_NONE || !snap.valid)
         return res;

      double trendPts = 0.0;      // max 25
      double entryPts = 0.0;      // max 20
      double rrPts    = 0.0;      // max 15
      double rsiPts   = 0.0;      // max 15
      double volPts   = 0.0;      // max 10
      double volatPts = 0.0;      // max 10
      double structPts= 0.0;      // max 5

      // 1. Trend Alignment (25 pts): HTF EMA50 + Entry EMA50 + EMA9/21 stack
      bool htfAligned = (dir == DIR_BUY) ? (snap.htfClose > snap.htfEma50) : (snap.htfClose < snap.htfEma50);
      bool ltfAligned = (dir == DIR_BUY) ? (snap.priceClose > snap.ema50) : (snap.priceClose < snap.ema50);
      bool emaStack   = (dir == DIR_BUY) ? (snap.ema9 > snap.ema21) : (snap.ema9 < snap.ema21);
      if(htfAligned) trendPts += 15.0;
      if(ltfAligned) trendPts += 5.0;
      if(emaStack)   trendPts += 5.0;

      // 2. Entry Quality (20 pts): Pullback near EMA21 without overextension
      double distToEma21 = MathAbs(snap.priceClose - snap.ema21) / snap.atr14;
      if(distToEma21 <= 0.8)      entryPts = 20.0;
      else if(distToEma21 <= 1.5) entryPts = 14.0;
      else if(distToEma21 <= 2.2) entryPts = 8.0;

      // 3. Risk-Reward (15 pts)
      if(riskRewardTP2 >= 2.0)      rrPts = 15.0;
      else if(riskRewardTP2 >= 1.5) rrPts = 10.0;
      else if(riskRewardTP2 >= 1.0) rrPts = 5.0;

      // 4. RSI Momentum (15 pts)
      if(dir == DIR_BUY)
      {
         if(snap.rsi14 >= 45.0 && snap.rsi14 <= 65.0) rsiPts = 15.0;
         else if(snap.rsi14 > 35.0 && snap.rsi14 < 72.0) rsiPts = 10.0;
      }
      else
      {
         if(snap.rsi14 >= 35.0 && snap.rsi14 <= 55.0) rsiPts = 15.0;
         else if(snap.rsi14 > 28.0 && snap.rsi14 < 65.0) rsiPts = 10.0;
      }

      // 5. Volume Confirmation (10 pts)
      if(snap.volumeSma20 > 0)
      {
         double vRatio = snap.volumeCurrent / snap.volumeSma20;
         if(vRatio >= 1.2)      volPts = 10.0;
         else if(vRatio >= 0.9) volPts = 6.0;
      }

      // 6. Volatility Regime (10 pts)
      if(regime.regime == REGIME_NORMAL || regime.regime == REGIME_TRENDING)
         volatPts = 10.0;
      else
         volatPts = 5.0;

      // 7. Market Structure (5 pts)
      if(dir == DIR_BUY && snap.priceClose > snap.swingLow)
         structPts = 5.0;
      else if(dir == DIR_SELL && snap.priceClose < snap.swingHigh)
         structPts = 5.0;

      res.totalScore = trendPts + entryPts + rrPts + rsiPts + volPts + volatPts + structPts;

      if(res.totalScore >= 85.0)      res.tier = "High Conviction";
      else if(res.totalScore >= 75.0) res.tier = "Standard";
      else if(res.totalScore >= 70.0) res.tier = "Low Conviction";
      else                            res.tier = "Below Threshold";

      res.explanation = StringFormat(
         "Trend:%.0f/25 Entry:%.0f/20 RR:%.0f/15 RSI:%.0f/15 Vol:%.0f/10 Regime:%.0f/10 Struct:%.0f/5 | %s",
         trendPts, entryPts, rrPts, rsiPts, volPts, volatPts, structPts, regime.description
      );
      return res;
   }
};
