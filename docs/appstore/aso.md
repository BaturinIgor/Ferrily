# What people search for, and who else is there (24 December 2026)

Data: App Store search suggestions and top results in 25 countries, collected by `tools/aso/collect.py`
(branch `aso-data`, `collect.json`). A suggestion exists only when enough people type the phrase, so an empty
list means "almost nobody searches this".

## Demand

- English, direct: suggestions exist for `iron tracker`, `ferritin`, `anemia`, `low iron`, `hemoglobin`.
  Nothing for `iron supplement`, `iron pill`, `iron tablet`, `iron deficiency`, `iron infusion`.
- Local languages, direct: nothing for Eisenmangel, anémie, carence en fer, anemia (ES/IT), ijzertekort,
  järnbrist, 貧血, 鉄剤, 빈혈. Only `鉄分` (JP) and `철분` (KR) return suggestions, and those are competitor names.
- The volume is in the general phrases, in every language: pill reminder, medication reminder, supplement
  tracker, supplement reminder, vitamin tracker, vitamin reminder (and their translations). Those results are
  led by apps with 10,000+ ratings, but apps with 0–20 ratings sit in places 4–10, so a new app can show up.

Conclusion: search for iron by name is a small stream. The listing has to catch the wider "supplement / vitamin /
pill reminder" phrases in each language and use iron as the reason to pick this app over a general one.

## Direct competitors (all new, almost no ratings)

| App | Since | Ratings (US) | Price | What it is |
| --- | --- | --- | --- | --- |
| Iron & Ferritin Tracker (55 languages) | Aug 2026 | 0 | $3.99/wk, $14.99/yr, $19.99 once | Food and supplement log, estimates absorbed iron, ferritin log. No reminders or widgets listed. |
| Iron Tracker: Iron Intake Log (44 languages) | Nov 2026 | 0 | $4.99/mo, $19.99 once, paid to use | Photo food diary. |
| Ferritin: Iron Optimizer (6 languages) | Nov 2026 | 1 | $49 / 3 months, $99/yr | The richest: lab report reading, coffee timing, widgets, Watch, recipes, a "program" with targets. |
| FerroLady: Iron & Ferritin Log | Oct 2026 | 0 | $24.99 once | Pill log, one daily reminder, labs, period diary, doctor report. |
| Iron Panda, Iron: Daily Supplement Tracker, My Iron Health, Feratrack, Iron Counter | 2014–2026 | 0–7 | free–$3.99 | Food counters or pharma companion apps. |

Five apps appeared since August 2026 and none has ratings. The niche is being tried by several people at once
and nobody has won it; it also means nobody has shown that it brings many downloads.

## Where Ferrily is different

- The only one built around the clock: a dial that answers "iron now?" and "coffee now?", a live countdown on
  the Lock Screen, widgets, "I took it" from the notification. Only Ferritin: Iron Optimizer has coffee timing,
  at $99 a year.
- Everything needed day to day is free; no account.
- Does not estimate absorbed milligrams or set ferritin targets (medical claims the others make).

## Decisions

- Name `Ferrily: Iron Tracker & Anemia`, subtitle `Supplement reminder, ferritin`: together with the keyword
  field they cover iron tracker, anemia tracker, ferritin, low iron, hemoglobin, supplement reminder/tracker,
  pill reminder/tracker, vitamin reminder/tracker, medication reminder.
- In other languages the name and subtitle carry the local words for iron and for "tablet/supplement
  reminder"; English words go to the keyword field where the local field has room.
- Screenshots lead with the coffee countdown, the one thing no cheap competitor shows.
