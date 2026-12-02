//+------------------------------------------------------------------+
//|                                                   MarketData.mqh |
//|                        CryptoFlowSignals Independent MT5 Bot     |
//+------------------------------------------------------------------+
#property strict

struct SymbolSpecs
{
   string symbol;
   double point;
   int    digits;
   double volMin;
   double volMax;
   double volStep;
   double tickValue;
   double tickSize;
   long   stopsLevel;
   long   spreadPoints;
   ENUM_ORDER_TYPE_FILLING fillingMode;
   bool   valid;
};

class CMarketData
{
public:
   //--- Dynamically discover all tradable cryptocurrency symbols on the connected Exness MT5 account
   static int DiscoverExnessCryptoSymbols(string &outSymbols[])
   {
      ArrayResize(outSymbols, 0);
      int total = SymbolsTotal(false);
      for(int i = 0; i < total; i++)
      {
         string name = SymbolName(i, false);
         if(name == "") continue;

         // Must be tradable (full trading mode)
         long tradeMode = SymbolInfoInteger(name, SYMBOL_TRADE_MODE);
         if(tradeMode != SYMBOL_TRADE_MODE_FULL) continue;

         string path = SymbolInfoString(name, SYMBOL_PATH);
         string cat  = SymbolInfoString(name, SYMBOL_CATEGORY);
         StringToUpper(path);
         StringToUpper(cat);

         bool isCrypto = (StringFind(path, "CRYPTO") >= 0 || StringFind(cat, "CRYPTO") >= 0);
         if(!isCrypto) continue;

         if(SymbolSelect(name, true))
         {
            int n = ArraySize(outSymbols);
            ArrayResize(outSymbols, n + 1);
            outSymbols[n] = name;
         }
      }
      return ArraySize(outSymbols);
   }

   //--- Validate an explicit symbol without silent substitution
   static bool IsTradableSymbol(const string symbol)
   {
      if(symbol == "" || !SymbolSelect(symbol, true))
         return false;
      return (SymbolInfoInteger(symbol, SYMBOL_TRADE_MODE) == SYMBOL_TRADE_MODE_FULL);
   }

   static SymbolSpecs GetSpecs(const string symbol)
   {
      SymbolSpecs s;
      s.symbol = symbol;
      s.valid  = false;

      if(symbol == "" || !SymbolSelect(symbol, true))
         return s;

      s.point        = SymbolInfoDouble(symbol, SYMBOL_POINT);
      s.digits       = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
      s.volMin       = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
      s.volMax       = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX);
      s.volStep      = SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP);
      s.tickValue    = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_VALUE);
      s.tickSize     = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
      s.stopsLevel   = SymbolInfoInteger(symbol, SYMBOL_TRADE_STOPS_LEVEL);
      s.spreadPoints = SymbolInfoInteger(symbol, SYMBOL_SPREAD);

      long filling = SymbolInfoInteger(symbol, SYMBOL_FILLING_MODE);
      if((filling & SYMBOL_FILLING_IOC) != 0)
         s.fillingMode = ORDER_FILLING_IOC;
      else if((filling & SYMBOL_FILLING_FOK) != 0)
         s.fillingMode = ORDER_FILLING_FOK;
      else
         s.fillingMode = ORDER_FILLING_RETURN;

      s.valid = (s.point > 0 && s.volStep > 0 && s.tickSize > 0);
      return s;
   }

   static double NormalizePrice(const string symbol, const double price)
   {
      int digits = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
      return NormalizeDouble(price, digits);
   }

   static double NormalizeVolume(const SymbolSpecs &specs, double volume)
   {
      if(specs.volStep <= 0) return 0.0;
      double steps = MathFloor(volume / specs.volStep);
      double norm  = steps * specs.volStep;
      if(norm < specs.volMin) norm = specs.volMin;
      if(norm > specs.volMax) norm = specs.volMax;
      return NormalizeDouble(norm, 2);
   }
};
