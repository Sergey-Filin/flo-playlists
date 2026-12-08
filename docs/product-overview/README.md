# Product overview PDF

Source for `docs/FLO_Playlists_Product_Overview.pdf`: `overview.html` plus screenshots in `img/`. Rebuild (needs Google Chrome):

    bash docs/product-overview/build_pdf.sh

To retake the screenshots, serve the web build first, then run `node docs/product-overview/capture_screenshots.mjs [http://127.0.0.1:8767]` (Node 22+).
