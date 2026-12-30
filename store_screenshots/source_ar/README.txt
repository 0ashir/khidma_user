Arabic (RTL) store screenshots for the customer app, made 2026-12-30 from the same
HTML sources as the English set (ios/source and ipad/source).

Files (next to the English ones, same numbers, "_ar" instead of "_en"):
  Play Store : 01_home_ar.png ... 08_request_ar.png            1080x1920
  iPhone     : ios/iphone_1206x2622/*_ar.png, ios/iphone_1320x2868/*_ar.png
  iPad       : ipad/ipad_2048x2732/*_ar.png,  ipad/ipad_2064x2752/*_ar.png

Rebuild: python build_ar.py "<this store_screenshots folder>" [play|ios|ipad|all]
Texts: ar_text.py (English -> Arabic). Needs playwright + internet (Google Fonts:
Noto Sans Arabic, Noto Kufi Arabic).
