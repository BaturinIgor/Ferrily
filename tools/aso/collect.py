#!/usr/bin/env python3
"""Public App Store data for the Ferrily listing: search suggestions (ordered by popularity)
and the top search results per country. Output: aso_out/collect.json"""
import html, json, os, re, time
import requests

SF = {"US": 143441, "GB": 143444, "CA": 143455, "AU": 143460, "IN": 143467, "DE": 143443, "AT": 143445,
      "CH": 143459, "FR": 143442, "ES": 143454, "MX": 143468, "IT": 143450, "NL": 143452, "SE": 143456,
      "NO": 143457, "DK": 143458, "FI": 143447, "PL": 143478, "BR": 143503, "PT": 143453, "JP": 143462,
      "KR": 143466, "TR": 143480, "TW": 143470, "UA": 143492}
LANG = {"DE": "de", "AT": "de", "CH": "de", "FR": "fr", "ES": "es", "MX": "es", "IT": "it", "NL": "nl",
        "SE": "sv", "NO": "nb", "DK": "da", "FI": "fi", "PL": "pl", "BR": "pt", "PT": "pt", "JP": "ja",
        "KR": "ko", "TR": "tr", "TW": "zh", "UA": "uk"}
EN = ["iron", "iron t", "iron s", "iron p", "iron d", "iron tracker", "iron supplement", "iron pill",
      "iron tablet", "iron deficiency", "anemia", "anaemia", "anemia t", "ferritin", "ferr", "hemoglobin",
      "low iron", "iron infusion", "supplement tracker", "supplement reminder", "pill reminder",
      "vitamin tracker", "vitamin reminder", "medication reminder", "pill tracker", "coffee after", "ferrous"]
LOCAL = {
    "de": ["eisen", "eisen t", "eisenmangel", "eisentabletten", "ferritin", "anämie", "blutarmut",
           "tabletten erinnerung", "medikamenten erinnerung", "nahrungsergänzung", "vitamin tracker"],
    "fr": ["fer", "carence en fer", "anémie", "ferritine", "comprimé de fer", "rappel médicament",
           "rappel pilule", "complément alimentaire", "suivi vitamines"],
    "es": ["hierro", "anemia", "ferritina", "falta de hierro", "pastillas de hierro",
           "recordatorio medicamentos", "recordatorio pastillas", "suplementos", "vitaminas"],
    "it": ["ferro", "anemia", "ferritina", "carenza di ferro", "promemoria farmaci", "promemoria pillola",
           "integratori", "vitamine"],
    "nl": ["ijzer", "ijzertekort", "bloedarmoede", "ferritine", "medicijn herinnering", "pil herinnering",
           "supplementen", "vitamine"],
    "sv": ["järn", "järnbrist", "blodbrist", "ferritin", "medicinpåminnelse", "piller", "kosttillskott"],
    "nb": ["jern", "jernmangel", "blodmangel", "ferritin", "medisin påminnelse", "kosttilskudd"],
    "da": ["jern", "jernmangel", "blodmangel", "ferritin", "medicin påmindelse", "kosttilskud"],
    "fi": ["rauta", "raudanpuute", "anemia", "ferritiini", "lääkemuistutus", "ravintolisä"],
    "pl": ["żelazo", "anemia", "ferrytyna", "niedobór żelaza", "przypomnienie o lekach", "suplementy"],
    "pt": ["ferro", "anemia", "ferritina", "falta de ferro", "lembrete de remédio", "lembrete medicamentos",
           "suplementos", "vitaminas"],
    "ja": ["鉄", "鉄分", "鉄剤", "貧血", "フェリチン", "鉄欠乏", "お薬", "服薬", "服薬リマインダー", "サプリ", "サプリ管理"],
    "ko": ["철분", "철분제", "빈혈", "페리틴", "약 알림", "복약", "영양제", "영양제 알림"],
    "tr": ["demir", "demir eksikliği", "kansızlık", "anemi", "ferritin", "ilaç hatırlatıcı", "takviye"],
    "zh": ["鐵", "鐵劑", "貧血", "缺鐵", "吃藥提醒", "保健品"],
    "uk": ["залізо", "анемія", "феритин", "нагадування про ліки", "вітаміни"],
}
SEARCH_EN = ["iron tracker", "iron supplement reminder", "anemia tracker", "ferritin", "iron tablet timer",
             "supplement tracker", "pill reminder"]
SEARCH_LOCAL = {"de": ["eisenmangel", "eisen tabletten", "tabletten erinnerung"], "fr": ["carence en fer", "anémie"],
                "es": ["anemia", "hierro"], "it": ["anemia", "ferro"], "nl": ["ijzertekort"], "sv": ["järnbrist"],
                "nb": ["jernmangel"], "da": ["jernmangel"], "fi": ["raudanpuute"], "pl": ["anemia", "żelazo"],
                "pt": ["anemia", "ferro"], "ja": ["貧血", "鉄分", "鉄剤"], "ko": ["빈혈", "철분"], "tr": ["anemi", "demir"],
                "zh": ["貧血"], "uk": ["анемія"]}

S = requests.Session()
S.headers["User-Agent"] = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)"
stats = {"calls": 0, "fail": 0}


def get(url, params=None, headers=None, as_json=True):
    for a in range(6):
        try:
            r = S.get(url, params=params, headers=headers, timeout=30)
            stats["calls"] += 1
            if r.status_code in (403, 429, 503):
                time.sleep(20 * (a + 1))
                continue
            if r.status_code != 200:
                stats["fail"] += 1
                return None
            return r.json() if as_json else r.text
        except Exception:
            time.sleep(5 * (a + 1))
    stats["fail"] += 1
    return None


def hints(cc, term):
    t = get("https://search.itunes.apple.com/WebObjects/MZSearchHints.woa/wa/hints",
            {"clientApplication": "Software", "term": term}, {"X-Apple-Store-Front": f"{SF[cc]},29"}, as_json=False)
    time.sleep(0.25)
    return [html.unescape(x) for x in re.findall(r"<key>term</key>\s*<string>(.*?)</string>", t or "")]


def search(cc, term):
    j = get("https://itunes.apple.com/search", {"term": term, "country": cc, "entity": "software", "limit": 15})
    time.sleep(3.2)
    if not j:
        return None
    return [{"id": r["trackId"], "n": r.get("trackName"), "r": r.get("userRatingCount", 0),
             "s": r.get("averageUserRating"), "g": r.get("primaryGenreName"), "p": r.get("price"),
             "dev": r.get("artistName"), "rel": (r.get("releaseDate") or "")[:10],
             "upd": (r.get("currentVersionReleaseDate") or "")[:10], "langs": len(r.get("languageCodesISO2A") or []),
             "shots": len(r.get("screenshotUrls") or []), "desc": (r.get("description") or "")[:400]}
            for r in j.get("results", [])]


out = {}
os.makedirs("aso_out", exist_ok=True)
for cc in SF:
    lang = LANG.get(cc, "en")
    terms = (LOCAL.get(lang, []) + EN[:12]) if lang != "en" else EN
    d = {"lang": lang, "hints": {t: hints(cc, t) for t in terms}, "search": {}}
    q = SEARCH_EN if lang == "en" else SEARCH_LOCAL.get(lang, []) + SEARCH_EN[:2]
    if cc in ("CA", "AU", "IN", "AT", "CH", "MX", "PT"):
        q = q[:2]
    for t in q:
        d["search"][t] = search(cc, t)
    out[cc] = d
    print(cc, lang, stats, flush=True)
    json.dump(out, open("aso_out/collect.json", "w"), ensure_ascii=False)
print("done", stats)
