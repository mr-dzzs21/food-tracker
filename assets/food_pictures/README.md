# Bilder der einfachen Lebensmittel

Ein Bild je einfachem Lebensmittel, Dateiname = Schlüssel aus
`tool/simple_foods/foods.tsv` (z. B. `broetchen.jpg`). Fehlt ein Bild, zeigt die
App einen ruhigen Platzhalter (`lib/features/products/food_picture.dart`).

- **Stil A:** ein Lebensmittel, mittig, schräg von oben (ca. 30°), auf
  nahtlosem, warmgrauem Papier, weiches Tageslicht von links oben, kleiner
  weicher Schatten, kein Teller, keine Deko, kein Text. Quadratisch.
- **Gemacht mit KI** (Diyars Entscheidung 2026-12-12): ElevenLabs,
  Modell `gpt-image-2.5-sunburst` (2K, Qualität medium). Je 9 Lebensmittel als
  ein 3×3-Raster mit weißen Fugen erzeugt und danach in Einzelbilder
  geschnitten. Im Vollbild steht „Beispielbild, mit KI erstellt“.
- **Format:** JPEG, 512 × 512 px, Qualität 0,6 (ca. 40 KB je Bild).
- **Neues Lebensmittel:** Bild im selben Stil erzeugen und als `<key>.jpg`
  hier ablegen; ohne Bild zeigt die App den Platzhalter.
