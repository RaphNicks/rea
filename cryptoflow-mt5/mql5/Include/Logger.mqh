//+------------------------------------------------------------------+
//|                                                       Logger.mqh |
//|                        CryptoFlowSignals Independent MT5 Bot     |
//+------------------------------------------------------------------+
#property strict

class CLogger
{
private:
   string m_logFile;
   bool   m_fileEnabled;

   void WriteToFile(const string level, const string msg)
   {
      if(!m_fileEnabled) return;
      int handle = FileOpen(m_logFile, FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE);
      if(handle != INVALID_HANDLE)
      {
         FileSeek(handle, 0, SEEK_END);
         string line = TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS) + " [" + level + "] " + msg;
         FileWriteString(handle, line + "\r\n");
         FileClose(handle);
      }
   }

public:
   CLogger(const string fileName = "CryptoFlowBot.log", const bool enableFile = true)
   {
      m_logFile     = fileName;
      m_fileEnabled = enableFile;
   }

   void SetFileEnabled(const bool enabled) { m_fileEnabled = enabled; }

   void Info(const string msg)
   {
      Print("[INFO] ", msg);
      WriteToFile("INFO", msg);
   }

   void Warn(const string msg)
   {
      Print("[WARN] ", msg);
      WriteToFile("WARN", msg);
   }

   void Error(const string msg)
   {
      Print("[ERROR] ", msg);
      WriteToFile("ERROR", msg);
   }

   void Trade(const string msg)
   {
      Print("[TRADE] ", msg);
      WriteToFile("TRADE", msg);
   }
};
