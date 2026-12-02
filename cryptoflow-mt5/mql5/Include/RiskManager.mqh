//+------------------------------------------------------------------+
//|                                                  RiskManager.mqh |
//|                        CryptoFlowSignals Independent MT5 Bot     |
//+------------------------------------------------------------------+
#property strict
#include "Config.mqh"
#include "MarketData.mqh"

class CRiskManager
{
private:
   double   m_dayStartEquity;
   double   m_peakEquity;
   int      m_dayOfYear;
   int      m_dailyTrades;
   ulong    m_magic;

   void CheckNewDay()
   {
      MqlDateTime dt;
      TimeCurrent(dt);
      if(dt.day_of_year != m_dayOfYear)
      {
         m_dayOfYear      = dt.day_of_year;
         m_dayStartEquity = AccountInfoDouble(ACCOUNT_EQUITY);
         m_dailyTrades    = 0;
      }
      double eq = AccountInfoDouble(ACCOUNT_EQUITY);
      if(eq > m_peakEquity) m_peakEquity = eq;
   }

public:
   CRiskManager(const ulong magic)
   {
      m_magic          = magic;
      m_dayStartEquity = AccountInfoDouble(ACCOUNT_EQUITY);
      m_peakEquity     = m_dayStartEquity;
      MqlDateTime dt;
      TimeCurrent(dt);
      m_dayOfYear      = dt.day_of_year;
      m_dailyTrades    = 0;
   }

   void IncrementDailyTrades() { m_dailyTrades++; }

   int CountOpenPositions()
   {
      int count = 0;
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket > 0 && PositionGetInteger(POSITION_MAGIC) == (long)m_magic)
            count++;
      }
      return count;
   }

   bool HasOpenPositionOnSymbol(const string symbol)
   {
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(ticket > 0 &&
            PositionGetInteger(POSITION_MAGIC) == (long)m_magic &&
            PositionGetString(POSITION_SYMBOL) == symbol)
            return true;
      }
      return false;
   }

   bool CanTrade(const SymbolSpecs &specs,
                 const bool emergencyStop,
                 const bool liveTradingEnabled,
                 const int maxOpenPositions,
                 const double maxDailyLossPct,
                 const double maxDrawdownPct,
                 const int maxDailyTrades,
                 const int maxSpreadPoints,
                 const bool useSessionFilter,
                 const int sessionStartHour,
                 const int sessionEndHour,
                 string &outReason)
   {
      CheckNewDay();

      if(emergencyStop)
      {
         outReason = "Emergency stop is active";
         return false;
      }

      if(AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_REAL && !liveTradingEnabled)
      {
         outReason = "Live trading is disabled on real account (InpLiveTradingEnabled=false)";
         return false;
      }

      if(!specs.valid)
      {
         outReason = "Invalid symbol specifications";
         return false;
      }

      if(specs.spreadPoints > maxSpreadPoints)
      {
         outReason = StringFormat("Spread %d > max %d", specs.spreadPoints, maxSpreadPoints);
         return false;
      }

      if(CountOpenPositions() >= maxOpenPositions)
      {
         outReason = "Max simultaneous positions reached";
         return false;
      }

      if(HasOpenPositionOnSymbol(specs.symbol))
      {
         outReason = "Position already open on " + specs.symbol;
         return false;
      }

      if(m_dailyTrades >= maxDailyTrades)
      {
         outReason = "Max daily trades reached";
         return false;
      }

      double equity = AccountInfoDouble(ACCOUNT_EQUITY);
      if(m_dayStartEquity > 0)
      {
         double dailyLossPct = (m_dayStartEquity - equity) / m_dayStartEquity * 100.0;
         if(dailyLossPct >= maxDailyLossPct)
         {
            outReason = StringFormat("Daily loss limit reached (%.2f%%)", dailyLossPct);
            return false;
         }
      }

      if(m_peakEquity > 0)
      {
         double ddPct = (m_peakEquity - equity) / m_peakEquity * 100.0;
         if(ddPct >= maxDrawdownPct)
         {
            outReason = StringFormat("Max drawdown limit reached (%.2f%%)", ddPct);
            return false;
         }
      }

      if(useSessionFilter)
      {
         MqlDateTime dt;
         TimeCurrent(dt);
         if(dt.hour < sessionStartHour || dt.hour > sessionEndHour)
         {
            outReason = "Outside allowed trading session";
            return false;
         }
      }

      outReason = "OK";
      return true;
   }

   double CalculateLotSize(const SymbolSpecs &specs,
                           const double entryPrice,
                           const double stopLoss,
                           const double riskPercent)
   {
      double equity = AccountInfoDouble(ACCOUNT_EQUITY);
      double riskAmount = equity * (riskPercent / 100.0);
      double slDist = MathAbs(entryPrice - stopLoss);
      if(slDist <= 0 || specs.tickSize <= 0 || specs.tickValue <= 0)
         return specs.volMin;

      double ticks = slDist / specs.tickSize;
      double lossPerLot = ticks * specs.tickValue;
      if(lossPerLot <= 0) return specs.volMin;

      double rawLots = riskAmount / lossPerLot;
      return CMarketData::NormalizeVolume(specs, rawLots);
   }
};
