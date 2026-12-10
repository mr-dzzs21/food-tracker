# Simple foods (`build_simple_foods.py`)

The search shows **simple foods** first: about 400 everyday foods with short names ("Skyr natur",
"Reis gekocht", "Döner Kebab"), the words people type for them and a typical portion. The app bundles
them in two files, one per licence:

| File | Values from | Licence |
|---|---|---|
| `assets/data/simple_foods_bls.tsv` | the BLS 4.0 (`assets/data/bls_4_0.tsv`) | CC BY 4.0, Max Rubner-Institut |
| `assets/data/simple_foods_usda.tsv` | USDA FoodData Central (FNDDS), for dishes the BLS lacks | public domain (CC0 1.0) |
| `assets/data/simple_foods_off.tsv` | medians of Open Food Facts products sold in Germany | ODbL 1.0, Open Food Facts |

Both are generated – change the list here and build them again. Source, licences and changes are in
`assets/data/README.md`.

## The files in this folder

| File | What it is |
|---|---|
| `foods.tsv` | **The list. Edit this one** (by hand or in a spreadsheet, saved as tab-separated UTF-8). |
| `off_averages.py` | Downloads the Open Food Facts products for the few foods the BLS does not have and writes `off_products.tsv`. Needs the internet; run it rarely. |
| `off_products.tsv` | Every Open Food Facts product that goes into a median, with its values (generated, ODbL). It records which and how many products each average comes from. |
| `usda_foods.py` | Takes the values of every `usda:` food from the USDA FNDDS download and writes `usda_foods.tsv`. Run it after adding a `usda:` food. |
| `usda_foods.tsv` | Those values (generated, public domain). |
| `recipes.tsv` | Typical recipes for dishes no source has ("Menemen", "Käsebrot"): ingredients in grams and the weight after cooking. Edit by hand. |
| `build_simple_foods.py` | Builds the two asset files from `foods.tsv`, the BLS file and `off_products.tsv`. No internet. |

## Change the list

1. Edit `foods.tsv`. Columns:

   | Column | Meaning |
   |---|---|
   | `key` | Stable id, lower case with `-` (`skyr-natur`). Never change it for an existing food: the app stores every simple food under it (favourites, recents). |
   | `name_de`, `name_en` | Short everyday name. No two foods with the same name. |
   | `synonyms_de`, `synonyms_en` | Other words people type, separated by `\|` (`Nudel\|Pasta\|Spaghetti`). Umlauts and upper/lower case do not matter; plural endings (-n, -e, -en, -er, -s) are ignored by the search. |
   | `source` | `bls:<code>` (a code from `assets/data/bls_4_0.tsv`; each code only once), `usda:<code>` (an FNDDS food code, see below), `recipe:<key>` (a row of `recipes.tsv`, see below) or `off:<key>` (an entry in `AVERAGES` in `off_averages.py`). |
   | `portion_g`, `portion_de`, `portion_en` | A typical portion: grams (ml for drinks) and its name (`120`, `1 Banane`, `1 banana`). Shown as "1 Banane (120 g)". Empty = none. |
   | `liquid` | Empty = as the source says, `1` = drink (values per 100 ml), `0` = food. |

   The order of the lines matters: when several foods fit a search equally well, the one higher up
   comes first. Keep basic foods (bread, rice, milk) above dishes.

2. Pick BLS codes carefully: "Reis gekocht" must be a cooked rice, not raw rice. Search the BLS file,
   for example `grep -i "reis" assets/data/bls_4_0.tsv`.
3. Build:

   ```sh
   python3 tool/simple_foods/build_simple_foods.py
   ```

   It stops with a message when something is wrong (unknown BLS code, a code or name used twice,
   impossible values such as more saturated fat than fat).
4. Run `flutter test` (the tests read the real files: consistency, values equal to the BLS, search
   order for "skyr", "reis", "nudeln" …) and look at `git diff assets/data/`.

## A dish the BLS does not have: USDA FoodData Central

Many international dishes ("Ramen", "Pad Thai", "Bibimbap", "Tacos", "Bubble Tea") are in the US
Food and Nutrient Database for Dietary Studies (FNDDS), which is public domain. Prefer the BLS when it
has the food; use FNDDS for dishes, not for packaged products.

1. Download the "Survey (FNDDS)" CSV zip from <https://fdc.nal.usda.gov/download-datasets> and find the
   food code in its `food.csv` + `survey_fndds_food.csv` (description → `food_code`). Take a plain,
   typical version ("Ramen bowl, NFS", "Pad Thai, NFS"); NFS means "not further specified".
2. Add the food to `foods.tsv` with `source` `usda:<code>` (and `liquid` `1` for drinks – FNDDS does not
   say).
3. Run

   ```sh
   python3 tool/simple_foods/usda_foods.py FoodData_Central_survey_food_csv_2024-10-31.zip
   python3 tool/simple_foods/build_simple_foods.py
   ```

   `usda_foods.py` keeps only the foods `foods.tsv` uses, takes carbohydrates without fibre (as on EU
   labels and in the BLS) and salt = sodium × 2.5.

## A dish no source has: calculate it from a recipe

Many everyday dishes are in no open database ("Menemen", "Pide mit Käse", "Overnight Oats",
"Käsebrot"). Calculate them from a typical recipe, the way the BLS calculates its own dishes:

1. Add a row to `recipes.tsv`: `key`, `ingredients` and `yield`.
   - `ingredients`: `<key>:<grams>` of foods in `foods.tsv` whose source is `bls:` (for example
     `tomate:150|ei:110|olivenoel:10`), or `bls:<code>:<grams>` for a BLS food that is not in the list.
     Take the ingredients as eaten: cooked pasta, fried minced meat (`bls:U010182`).
     Only BLS values, so the dish stays under the BLS licence.
   - `yield`: weight after cooking ÷ weight of the ingredients (`1` when nothing cooks off, `0.85` for a
     pan dish that loses some water).
2. Add the dish to `foods.tsv` with `source` `recipe:<key>` and a portion (about the total weight).
3. Build as above. Values per 100 g = sum of the ingredients' values ÷ (total grams × yield); a value
   stays empty when an ingredient does not have it. Every recipe must be used by a food.

## A food the BLS does not have

Only when the BLS has nothing fitting (it has no "Skyr Vanille", no protein bar, no energy drink):

1. Add an entry to `AVERAGES` in `off_averages.py`: the Open Food Facts category (it must also be in
   `CATEGORIES` with the number of pages to download), words the product name must contain
   (`include`) or must not contain (`exclude`), and wide value ranges that drop other kinds of product.
2. Run it (Python 3.9+, no packages needed):

   ```sh
   python3 tool/simple_foods/off_averages.py --cache /tmp/off-pages
   ```

   It uses the old search API (`world.openfoodfacts.org/api/v2/search?categories_tags_en=…&
   countries_tags_en=germany&fields=…,nutriments`), because the new search service
   (`search.openfoodfacts.org`, used by the app) no longer returns nutrition values. It sends at most
   8 requests per minute with our User-Agent and waits 90 s after a "503 temporarily unavailable"
   (common – then simply run it again; with `--cache` the pages already downloaded are not asked for
   again). It keeps only products with all of kcal, fat, saturated fat, carbohydrates, sugars,
   protein and salt (fibre is optional) and plausible values, and stops when fewer than 5 are left.
3. Add the food to `foods.tsv` with `source` `off:<key>` and build as above.

The average is the **median** of each value (half of the products have more, half less), so a few
unusual products do not move it. Fibre is left empty when fewer than half of the products state it.
Rounding as in the BLS file: kcal whole numbers, grams 0.1 g, salt 0.01 g.
