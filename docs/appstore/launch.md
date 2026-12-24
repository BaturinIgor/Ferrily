# Getting downloads: what we do, in order

Nothing here is switched on. Prices, the submission and any spending wait for Igor.

## Before release

1. **Listing in 24 locales** built on the phrases people type (`aso.md`, `metadata.json`). A native reader checks
   German, Japanese and French before release: those are the markets where a wrong word costs the most.
2. **Screenshots that sell one thing first.** Order: (1) "Coffee in 1 h 20 min" countdown on the dial,
   (2) Lock Screen countdown and widget, (3) "I took it" from the notification, (4) schedule incl. every other
   day, (5) ferritin and hemoglobin over time, (6) summary for the doctor, (7) "No account. Free for daily use."
   Captions are localized; the first three decide whether the page is opened.
3. **In-app events** (App Store feature, free, shown in search): "Iron and coffee: set your gap" at launch.
4. **Custom product pages** for three intents: iron/anemia, supplement reminder, ferritin tracking. Each shows
   its own first screenshots and is linked from the matching place (posts, ads if ever).
5. **Ratings**: the app already asks after the 14th and 60th logged dose, never after a problem. The first 20
   ratings matter most because every direct competitor has none.

## At release

6. **Free where the people are**: answer real questions with the app as a footnote, not an advert, in
   r/Anemic (≈60k members), r/irondeficiency, r/Menorrhagia, r/pregnant, r/bloodDonors, Facebook groups
   "The Iron Protocol" and "Iron Deficiency / Anaemia Support". One honest "I built this because…" post per
   community, where its rules allow it. Igor posts under his own name; drafts are prepared for him.
7. **A web page that ranks**: `ferrily` site (GitHub Pages) with plain pages "How long after iron can I drink
   coffee?", "Iron every other day: how to remember", each citing the public leaflets, with the App Store badge.
   Google and AI assistants answer these questions daily and both link sources.
8. **Product Hunt and Hacker News "Show HN"** on a weekday; small, but brings the first ratings.
9. **Short videos** (15 s, the dial counting down to coffee) for TikTok/Reels/Shorts under #anemia
   #irondeficiency; this is where the audience (women 18–45) talks about it.

## After release

10. **Apple Ads only on exact phrases** (`iron tracker`, `ferritin`, `anemia tracker`), a small daily cap, and
    only if a download costs under about $1.50. Dawnwell's campaign cost $16.77 per download on broad terms;
    that mistake is not repeated.
11. **Every two weeks**: re-run `tools/aso/collect.py`, see where the app stands for each phrase, change the
    keyword field with the next version.
12. **Next features that widen the audience** (each is also a new keyword set): Apple Watch complication,
    heavy-period diary, blood-donor mode, B12/vitamin D alongside iron.

## What limits the result

Search for iron by name is small in every country, and five similar apps launched since August without
visible traction. The realistic source of downloads is (a) general "supplement / pill reminder" searches in 19
languages and (b) communities and web pages, not App Store browsing.
