import numpy as np
import xgboost as xgb

from . import db

# Documented assumption: fair_wage_rate approximates a skilled-artisan daily
# wage (₹1600) divided across an 8-hour day. Swap this constant for a real
# state minimum-wage feed in production.
FAIR_WAGE_RATE_PER_HOUR = 200

CRAFT_ESTIMATED_HOURS = {
    "block printing": 6,
    "phulkari embroidery": 20,
    "madhubani painting": 15,
    "chikankari": 25,
    "pashmina weaving": 40,
    "terracotta pottery": 5,
    "dhokra casting": 12,
    "bamboo craft": 8,
}
DEFAULT_ESTIMATED_HOURS = 10

MATERIAL_COST_KEYWORDS = {
    "pashmina": 1200,
    "silk": 500,
    "wool": 400,
    "brass": 350,
    "cotton": 120,
    "terracotta": 80,
    "clay": 80,
    "bamboo": 100,
}
DEFAULT_MATERIALS_COST = 150

_regressor: xgb.XGBRegressor | None = None


def fair_floor(craft_type: str, material: str) -> float:
    hours = CRAFT_ESTIMATED_HOURS.get((craft_type or "").lower(), DEFAULT_ESTIMATED_HOURS)
    materials_cost = DEFAULT_MATERIALS_COST
    for keyword, cost in MATERIAL_COST_KEYWORDS.items():
        if keyword in (material or "").lower():
            materials_cost = cost
            break
    return round(materials_cost + hours * FAIR_WAGE_RATE_PER_HOUR, 2)


def _get_regressor() -> xgb.XGBRegressor:
    global _regressor
    if _regressor is None:
        rows = db.all_market_comparables()
        if len(rows) < 5:
            raise RuntimeError("market_comparables is empty — run seed_comparables.py first.")
        X = np.array([r["embedding"] for r in rows])
        y = np.array([float(r["price"]) for r in rows])
        model = xgb.XGBRegressor(n_estimators=80, max_depth=4, learning_rate=0.1)
        model.fit(X, y)
        _regressor = model
    return _regressor


def market_band(embedding: list[float], comparables: list[dict]) -> dict:
    model = _get_regressor()
    prediction = float(model.predict(np.array([embedding]))[0])
    band_low = round(prediction * 0.85, 2)
    band_high = round(prediction * 1.15, 2)

    # Confidence: tighter nearby-comparable distances -> higher confidence.
    if comparables:
        avg_distance = sum(c["distance"] for c in comparables) / len(comparables)
        confidence = max(0.3, min(0.97, 1 - avg_distance))
    else:
        confidence = 0.3

    return {
        "prediction": round(prediction, 2),
        "market_band_low": band_low,
        "market_band_high": band_high,
        "confidence": round(confidence, 2),
    }


def build_rationale(craft_type: str, band_low: float, band_high: float, final_price: float) -> dict:
    craft = craft_type or "similar handmade items"
    en = (f"Similar {craft} items sell for ₹{band_low:.0f}–₹{band_high:.0f}. "
          f"Your fair price is ₹{final_price:.0f}.")
    hi = (f"समान {craft} ₹{band_low:.0f}–₹{band_high:.0f} में बिकते हैं। "
          f"आपका उचित मूल्य ₹{final_price:.0f} है।")
    return {"en": en, "hi": hi}
