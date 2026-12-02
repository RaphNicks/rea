//+------------------------------------------------------------------+
//|                                                   Indicators.mqh |
//|                        CryptoFlowSignals Independent MT5 Bot     |
//+------------------------------------------------------------------+
#property strict

struct IndicatorSnapshot
{
   double priceClose;
   double ema9;
   double ema21;
   double ema50;
   double htfEma50;
   double htfClose;
   double rsi14;
   double atr14;
   double atr50Avg;
   double volumeCurrent;
   double volumeSma20;
   double swingHigh;
   double swingLow;
   bool   valid;
};

class CIndicators
{
private:
   static bool CopySingleValue(const int handle, const int shift, double &outVal)
   {
      if(handle == INVALID_HANDLE) return false;
      double buf[];
      ArraySetAsSeries(buf, true);
      if(CopyBuffer(handle, 0, shift, 1, buf) < 1) return false;
      outVal = buf[0];
      return true;
   }

public:
   static bool ComputeSnapshot(const string symbol,
                               const ENUM_TIMEFRAMES entryTF,
                               const ENUM_TIMEFRAMES htfTF,
                               IndicatorSnapshot &snap)
   {
      snap.valid = false;
      const int shift = 1; // Use closed bar to avoid repainting

      int hEma9   = iMA(symbol, entryTF, 9, 0, MODE_EMA, PRICE_CLOSE);
      int hEma21  = iMA(symbol, entryTF, 21, 0, MODE_EMA, PRICE_CLOSE);
      int hEma50  = iMA(symbol, entryTF, 50, 0, MODE_EMA, PRICE_CLOSE);
      int hHtf50  = iMA(symbol, htfTF,   50, 0, MODE_EMA, PRICE_CLOSE);
      int hRsi    = iRSI(symbol, entryTF, 14, PRICE_CLOSE);
      int hAtr    = iATR(symbol, entryTF, 14);

      bool ok = CopySingleValue(hEma9,  shift, snap.ema9)  &&
                CopySingleValue(hEma21, shift, snap.ema21) &&
                CopySingleValue(hEma50, shift, snap.ema50) &&
                CopySingleValue(hHtf50, shift, snap.htfEma50) &&
                CopySingleValue(hRsi,   shift, snap.rsi14) &&
                CopySingleValue(hAtr,   shift, snap.atr14);

      // Compute 50-bar ATR average for volatility regime
      double atrBuf[];
      ArraySetAsSeries(atrBuf, true);
      if(ok && CopyBuffer(hAtr, 0, shift, 50, atrBuf) >= 50)
      {
         double sum = 0.0;
         for(int i = 0; i < 50; i++) sum += atrBuf[i];
         snap.atr50Avg = sum / 50.0;
      }
      else
      {
         ok = false;
      }

      IndicatorRelease(hEma9);
      IndicatorRelease(hEma21);
      IndicatorRelease(hEma50);
      IndicatorRelease(hHtf50);
      IndicatorRelease(hRsi);
      IndicatorRelease(hAtr);

      if(!ok) return false;

      snap.priceClose = iClose(symbol, entryTF, shift);
      snap.htfClose   = iClose(symbol, htfTF, shift);

      // Volume SMA(20)
      long volSum = 0;
      snap.volumeCurrent = (double)iVolume(symbol, entryTF, shift);
      for(int i = shift; i < shift + 20; i++)
         volSum += iVolume(symbol, entryTF, i);
      snap.volumeSma20 = (double)volSum / 20.0;

      // Swing High / Low over last 20 closed bars
      int highIdx = iHighest(symbol, entryTF, MODE_HIGH, 20, shift);
      int lowIdx  = iLowest(symbol, entryTF, MODE_LOW, 20, shift);
      snap.swingHigh = (highIdx >= 0) ? iHigh(symbol, entryTF, highIdx) : snap.priceClose;
      snap.swingLow  = (lowIdx >= 0)  ? iLow(symbol, entryTF, lowIdx)   : snap.priceClose;

      snap.valid = (snap.priceClose > 0 && snap.atr14 > 0);
      return snap.valid;
   }
};
