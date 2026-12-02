# CryptoFlowBot — Exness MT5 User Guide

This guide explains how to install, configure, and run **CryptoFlowBot** on your **Exness MetaTrader 5** account.

---

## Step 1: Copy Files to MetaTrader 5
1. Open **MetaTrader 5** (logged into your Exness **Demo** account first).
2. Click **File → Open Data Folder**.
3. Open the `MQL5` folder.
4. Copy `cryptoflow-mt5/mql5/Experts/CryptoFlowBot.mq5` into `MQL5/Experts/`.
5. Copy all `.mqh` files from `cryptoflow-mt5/mql5/Include/` into `MQL5/Include/`.

## Step 2: Compile the Expert Advisor
1. In MT5, press **F4** to open **MetaEditor**.
2. In the Navigator panel, open `Experts/CryptoFlowBot.mq5`.
3. Click **Compile** (or press **F7**). Confirm `0 errors, 0 warnings`.

## Step 3: Attach to a Chart
1. In MT5, open any crypto chart (e.g., `BTCUSDm` or `BTCUSD`).
2. Ensure **Algo Trading** is enabled in the top toolbar (green icon).
3. Drag **CryptoFlowBot** from the Navigator onto the chart.
4. In the **Inputs** tab, click **Load** and select `cryptoflow-mt5/config/demo_safe.set`.
5. Click **OK**.

## Step 4: Demo Testing
- By default, `InpManualConfirmation = true`: the bot will alert you when a high-confidence signal appears without placing orders.
- Once you verify signals in the **Experts** tab, set `InpManualConfirmation = false` on your **Demo** account to test automated execution and partial TP1/TP2/TP3 management.

## Step 5: Activating Live Trading (When Ready)
1. Switch to your Exness **Real** account.
2. Open the EA **Inputs** and set:
   - `InpLiveTradingEnabled = true`
   - `InpManualConfirmation = false` (for full automation)
3. Monitor the **Experts** tab and `MQL5/Files/CryptoFlowBot.log`.

## Troubleshooting
- **"Could not resolve symbol"**: Add `BTCUSDm`, `ETHUSDm`, `SOLUSDm` to Market Watch (Ctrl+U) or update `InpSymbolsList`.
- **"Live trading is disabled on real account"**: Set `InpLiveTradingEnabled = true` in EA Inputs.
