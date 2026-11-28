# Dave's Auctioner

Streamlined Auction House toolkit with a Rapid Bag Sell Grid, Undercut Checker, Shopping Lists, and Price History Tooltips.

## Features

- **Rapid Sell Tab**: Value-sorted queue of auctionable bag items with category filters, right-click ignore list, live competition lookup, 1c auto-undercut pricing, 12h/24h/48h durations, and auto-advance after posting.
- **Undercuts Tab**: Lists active owned auctions, scans live market lows to flag undercut items, and provides per-row Cancel and Cancel Next Undercut buttons.
- **Shopping Lists Tab**: Create and manage named lists, import directly from Dave's Notes, scan multiple terms at once with deal % highlighting, and 1-click Inspect.
- **Market Scanning & Tooltips**: Full Market Scan (with 15-minute cooldown), zero-cooldown Bag Scan, rolling average price history, and item tooltips comparing AH value (net of 5% cut) against vendor price.

## Slash Commands

Use /da or /dauction:

- /da scan — Start a Full Market Scan (or Bag Scan fallback) at the Auction House
- /da clear — Wipe saved market prices and rolling averages

## License

MIT License. See LICENSE for details.
