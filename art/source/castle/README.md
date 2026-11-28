# Castle art

`<area>/background.png` is a 720x1280 portrait page. `<area>/item_1.png` … `item_6.png` are transparent layers placed by `data/castle.json`.

- `x`, `y`: item centre as a fraction of the 720x1280 page. Keep `y` between 0.19 and 0.83, because the header and the build panel cover the rest.
- `scale`: the item fits inside a square box `scale × 720` px wide, keeping its aspect ratio.
- `z` (optional, default 0): higher layers draw in front. In the Throne Hall the order is carpet 0, window 1, banners 2, throne and candles 3, chandelier 4.
- Pairs such as banners and candle stands are one wide layer with the two halves spread apart.
- New art: render items on solid #00FF00 (use #FF00FF for green objects like plants), key them with `tools/key_green.py`, and import them Lossy (WebP 0.8) with mipmaps off.
