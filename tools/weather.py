#!/usr/bin/env python3
# Chameleon · tools/weather.py — current weather + 12 h + 7 days from Open-Meteo (no API key) as one JSON line
# for services/WeatherService.qml.  Usage: weather.py <place|lat,lon|""> <metric|imperial> <timezone>
# An empty place uses the city of the system timezone (Europe/Madrid -> Madrid). Geocoding is cached per place in
# $XDG_CACHE_HOME/chameleon/weather-geo.json so a refresh is one request. A request that fails for a moment is tried
# three times. Errors come back as {"ok":false,"error":<for people>,"detail":<for the log>}.
import http.client, importlib.util, json, os, re, sys, time, urllib.error, urllib.parse

_web_spec = importlib.util.spec_from_file_location("web", os.path.join(os.path.dirname(os.path.abspath(__file__)), "web.py"))
web = importlib.util.module_from_spec(_web_spec)
_web_spec.loader.exec_module(web)

UA = {"User-Agent": "chameleon-shell-weather"}

def get(url, params):
    for wait in (2, 5, None):
        try:
            return json.loads(web.read(url + "?" + urllib.parse.urlencode(params), UA, timeout=12).decode("utf-8"))
        except (OSError, ValueError, http.client.HTTPException) as e:
            refused = isinstance(e, urllib.error.HTTPError) and e.code < 500 and e.code != 429
            if refused or wait is None:
                raise
            time.sleep(wait)

def cache_path():
    base = os.environ.get("XDG_CACHE_HOME") or os.path.join(os.path.expanduser("~"), ".cache")
    return os.path.join(base, "chameleon", "weather-geo.json")

def geocode(place):
    m = re.fullmatch(r"\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*", place)
    if m:
        return {"name": place.strip(), "lat": float(m.group(1)), "lon": float(m.group(2))}
    path, key = cache_path(), place.strip().lower()
    try:
        with open(path) as f:
            cache = json.load(f)
    except (OSError, ValueError):
        cache = {}
    if key in cache:
        return cache[key]
    res = (get("https://geocoding-api.open-meteo.com/v1/search", {"name": place, "count": 1, "language": "en", "format": "json"}).get("results") or [])
    if not res:
        return None
    hit = res[0]
    geo = {"name": hit.get("name") or place, "country": hit.get("country_code") or "", "lat": hit["latitude"], "lon": hit["longitude"]}
    cache[key] = geo
    try:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path + ".tmp", "w") as f:
            json.dump(cache, f)
        os.replace(path + ".tmp", path)
    except OSError:
        pass
    return geo

def main():
    place = sys.argv[1] if len(sys.argv) > 1 else ""
    units = "imperial" if len(sys.argv) > 2 and sys.argv[2] == "imperial" else "metric"
    tz = sys.argv[3] if len(sys.argv) > 3 else ""
    if not tz:
        try:
            tz = os.readlink("/etc/localtime").split("zoneinfo/")[-1]
        except OSError:
            tz = ""
    if not place.strip():
        place = (tz.split("/")[-1] if "/" in tz else "").replace("_", " ")
    if not place.strip():
        return {"ok": False, "error": "no place set"}
    geo = geocode(place)
    if not geo:
        return {"ok": False, "error": "place not found: " + place}
    p = {
        "latitude": geo["lat"], "longitude": geo["lon"], "timezone": "auto", "forecast_days": 7, "forecast_hours": 12,
        "current": "temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,is_day,wind_speed_10m,precipitation",
        "hourly": "temperature_2m,weather_code,precipitation_probability,is_day",
        "daily": "weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,precipitation_probability_max,uv_index_max",
    }
    if units == "imperial":
        p.update({"temperature_unit": "fahrenheit", "wind_speed_unit": "mph", "precipitation_unit": "inch"})
    d = get("https://api.open-meteo.com/v1/forecast", p)
    c, h, dy = d.get("current") or {}, d.get("hourly") or {}, d.get("daily") or {}
    col = lambda src, k, i: (src.get(k) or [None] * (i + 1))[i]
    return {
        "ok": True, "place": geo["name"], "units": units,
        "current": {"temp": c.get("temperature_2m"), "feels": c.get("apparent_temperature"), "humidity": c.get("relative_humidity_2m"),
                    "code": c.get("weather_code"), "day": c.get("is_day") == 1, "wind": c.get("wind_speed_10m"), "precip": c.get("precipitation")},
        "hourly": [{"time": t, "temp": col(h, "temperature_2m", i), "code": col(h, "weather_code", i),
                    "pop": col(h, "precipitation_probability", i), "day": col(h, "is_day", i) == 1} for i, t in enumerate(h.get("time") or [])],
        "daily": [{"date": t, "code": col(dy, "weather_code", i), "max": col(dy, "temperature_2m_max", i), "min": col(dy, "temperature_2m_min", i),
                   "sunrise": col(dy, "sunrise", i), "sunset": col(dy, "sunset", i), "pop": col(dy, "precipitation_probability_max", i),
                   "uv": col(dy, "uv_index_max", i)} for i, t in enumerate(dy.get("time") or [])],
    }

try:
    out = main()
except Exception as e:  # network down, bad JSON, timeout
    offline = isinstance(e, OSError) and not isinstance(e, urllib.error.HTTPError)
    out = {"ok": False, "error": "Can't reach the weather service" if offline else "The weather service has a problem",
           "detail": type(e).__name__ + ": " + str(e)[:120]}
print(json.dumps(out))
