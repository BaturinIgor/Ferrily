# Ferrily

An iPhone app for people taking iron. Its main screen answers two questions: can I take my iron now, and can I have
coffee now.

- **Today**: a 24-hour dial with the time to keep clear around iron, dose logging, coffee, dairy and medicine checks
- **Blood tests**: ferritin and hemoglobin over time, in any lab's units
- **For my doctor**: a 30-day summary to share
- **Plan**: every day, every other day or chosen days, up to three times a day, with gaps the user can change

Data stays on the phone. There is no account and no server.

```bash
swift test                             # logic only, works on Linux
cd ios && xcodegen generate            # then open Ferrily.xcodeproj
```
