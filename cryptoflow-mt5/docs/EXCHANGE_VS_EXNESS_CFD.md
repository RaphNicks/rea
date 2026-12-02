# Original Crypto Exchanges vs. Exness MT5 CFDs

## 1. Execution Environment Differences

| Dimension | CryptoFlowSignals (Original) | Exness MT5 (This Bot) |
|---|---|---|
| **Markets** | Spot & Perpetual Futures (`USDT` pairs) | Crypto CFDs (`BTCUSDm`, `ETHUSDm`, `SOLUSDm`, etc.) |
| **Venues** | Binance, Bybit, OKX, MEXC, BingX, Kraken | Exness MetaTrader 5 Server |
| **Universe** | 150+ altcoins; Top-90 by 24h USD volume (`>= $50M`) | Dynamically discovered tradable `Crypto` symbols on your Exness account |
| **Volume Data** | Global 24h exchange quote volume (USD) | Broker **tick volume** (price updates per bar) |
| **Costs** | Maker/Taker fees + funding rates | Bid/Ask spread + overnight swap |
| **Order Rules** | Exchange min notional & tick size | `SYMBOL_VOLUME_MIN/STEP/MAX`, `SYMBOL_TRADE_STOPS_LEVEL`, `SYMBOL_FILLING_MODE` |

## 2. Adapting the 6-Layer Quality Control to Exness MT5
1. **Liquidity Filter**: Because Exness MT5 does not expose global 24h USD volume, the bot dynamically discovers all tradable crypto CFDs on your Exness account (`SYMBOL_TRADE_MODE_FULL`) and filters out wide spreads via `InpMaxSpreadPoints`. Unavailable symbols are excluded—never silently substituted.
2. **Tick Volume vs. Global Volume**: MT5 tick volume measures broker price-update frequency, not global USD turnover. It is used as a relative activity proxy (`volumeCurrent / volumeSma20`) for Crossover (`1.5x`) and Retest (`0.8x`) confirmation.
