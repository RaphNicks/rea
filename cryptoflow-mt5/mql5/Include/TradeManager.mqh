//+------------------------------------------------------------------+
//|                                                 TradeManager.mqh |
//|                        CryptoFlowSignals Independent MT5 Bot     |
//+------------------------------------------------------------------+
#property strict
#include <Trade/Trade.mqh>
#include "Config.mqh"
#include "MarketData.mqh"
#include "SignalEngine.mqh"
#include "Logger.mqh"

struct ManagedTrade
{
   ulong  ticket;
   string symbol;
   double tp1;
   double tp2;
   double tp3;
   bool   tp1Hit;
   bool   tp2Hit;
};

class CTradeManager
{
private:
   CTrade       m_trade;
   CLogger     *m_logger;
   ManagedTrade m_trades[];

   void RegisterTrade(const ulong ticket, const SignalRecord &sig)
   {
      int n = ArraySize(m_trades);
      ArrayResize(m_trades, n + 1);
      m_trades[n].ticket = ticket;
      m_trades[n].symbol = sig.symbol;
      m_trades[n].tp1    = sig.tp1;
      m_trades[n].tp2    = sig.tp2;
      m_trades[n].tp3    = sig.tp3;
      m_trades[n].tp1Hit = false;
      m_trades[n].tp2Hit = false;
   }

public:
   CTradeManager(const ulong magic, CLogger *logger)
   {
      m_trade.SetExpertMagicNumber(magic);
      m_trade.SetDeviationInPoints(30);
      m_logger = logger;
   }

   bool ExecuteSignal(const SignalRecord &sig, const SymbolSpecs &specs, const double lots)
   {
      m_trade.SetTypeFilling(specs.fillingMode);
      string comment = StringFormat("CF|%s|%.0f%%", sig.strategyName, sig.confidence);

      bool ok = false;
      if(sig.direction == DIR_BUY)
         ok = m_trade.Buy(lots, sig.symbol, 0.0, sig.stopLoss, sig.tp3, comment);
      else if(sig.direction == DIR_SELL)
         ok = m_trade.Sell(lots, sig.symbol, 0.0, sig.stopLoss, sig.tp3, comment);

      if(ok)
      {
         ulong ticket = m_trade.ResultOrder();
         RegisterTrade(ticket, sig);
         m_logger.Trade(StringFormat("Executed %s %s %.2f lots | Entry:%.5f SL:%.5f TP1:%.5f TP2:%.5f TP3:%.5f | Conf:%.1f%%",
                                     (sig.direction == DIR_BUY ? "BUY" : "SELL"),
                                     sig.symbol, lots, sig.entryPrice, sig.stopLoss,
                                     sig.tp1, sig.tp2, sig.tp3, sig.confidence));
         return true;
      }
      else
      {
         m_logger.Error(StringFormat("Order failed for %s: %d (%s)",
                                     sig.symbol, m_trade.ResultRetcode(), m_trade.ResultRetcodeDescription()));
         return false;
      }
   }

   void ManageOpenTrades(const double tp1ClosePct, const double tp2ClosePct, const bool moveSLToBE)
   {
      for(int i = ArraySize(m_trades) - 1; i >= 0; i--)
      {
         if(!PositionSelectByTicket(m_trades[i].ticket))
         {
            // Position closed; remove from tracking
            ArrayRemove(m_trades, i, 1);
            continue;
         }

         string sym = m_trades[i].symbol;
         long type  = PositionGetInteger(POSITION_TYPE);
         double vol = PositionGetDouble(POSITION_VOLUME);
         double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
         double curSL     = PositionGetDouble(POSITION_SL);
         double curTP     = PositionGetDouble(POSITION_TP);
         double price     = (type == POSITION_TYPE_BUY) ? SymbolInfoDouble(sym, SYMBOL_BID) : SymbolInfoDouble(sym, SYMBOL_ASK);

         SymbolSpecs specs = CMarketData::GetSpecs(sym);
         if(!specs.valid) continue;

         bool hitTP1 = (type == POSITION_TYPE_BUY) ? (price >= m_trades[i].tp1) : (price <= m_trades[i].tp1);
         if(!m_trades[i].tp1Hit && hitTP1)
         {
            double closeVol = CMarketData::NormalizeVolume(specs, vol * (tp1ClosePct / 100.0));
            if(closeVol >= specs.volMin && closeVol < vol)
               m_trade.PositionClosePartial(m_trades[i].ticket, closeVol);

            if(moveSLToBE)
               m_trade.PositionModify(m_trades[i].ticket, CMarketData::NormalizePrice(sym, openPrice), curTP);

            m_trades[i].tp1Hit = true;
            m_logger.Trade("TP1 hit on " + sym + " — partial close & BE SL applied");
         }

         bool hitTP2 = (type == POSITION_TYPE_BUY) ? (price >= m_trades[i].tp2) : (price <= m_trades[i].tp2);
         if(!m_trades[i].tp2Hit && hitTP2)
         {
            double remVol = PositionGetDouble(POSITION_VOLUME);
            double closeVol = CMarketData::NormalizeVolume(specs, remVol * (tp2ClosePct / 100.0));
            if(closeVol >= specs.volMin && closeVol < remVol)
               m_trade.PositionClosePartial(m_trades[i].ticket, closeVol);

            m_trades[i].tp2Hit = true;
            m_logger.Trade("TP2 hit on " + sym + " — partial close applied");
         }
      }
   }
};
