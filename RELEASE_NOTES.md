# SmartFlight 1.0.0

Full history: [CHANGELOG.md](https://github.com/Prixzy/SmartFlight/blob/main/CHANGELOG.md) · [Report a bug](https://github.com/Prixzy/SmartFlight/issues)

### Added

- Money and time saved also show as percentages of what flying direct would have cost or taken: in the flight map tooltip and panel, on split-ticket trips in **History**, and on the all-time totals. A trip logged before 0.9.0, or with an unknown price or time, shows only the amounts; a total that can't compare every trip says how many its percentage covers, or shows no percentage where there is no room to say it.

### Changed

- Stopovers are easier to spot on the flight map: each has a circle round it in place of the soft glow, with a larger number. The line stops short of each flight master, so their icons stay visible.
- The flight map tooltip is easier to read. Everything SmartFlight adds is under its own heading with the logo, the direct price no longer shows twice, prices use coin icons, and a split says in plain words how it compares ("3m 16s (54%) longer").
- The flight map tooltip moves to another side of the flight master when it would cover the route drawn on the map.
- The green line on the flight map follows the way each ticket flies, also through flight masters where you don't land. It used to go straight from stop to stop. Only your stops are marked. It is dashed, so you can tell it from the game's own route line underneath.
- Times of an hour or more show as hours and minutes ("20h 34m" instead of "1234m 5s"), such as your total time in the air.

### Fixed

- Some flight times were too short, so SmartFlight could call a split faster when it was slower. A built-in time could be from someone who had discovered more flight masters and flew a shorter way, such as Thelsamar to Lakeshire without going through Ironforge and Stormwind. A time that doesn't fit the way your ticket flies is now added up from the flight paths on that way, and marked "(est.)".
- Taking a new split with Shift-click at a stop of another split trip kept the old trip, so Fly On at stops could fly you on toward the old destination. The split you pick now replaces the old trip.
- A split taken before the direct ticket's price had loaded wasn't tracked as a trip, so Fly On at stops didn't work for it.
- Splits no longer stop at flight masters your character hasn't discovered yet. SmartFlight counted every flight master listed on the map as known. This corrects itself the next time you open a flight map.
- Flights that are free, such as Rut'theran Village to Auberdine, show 0c instead of "unknown price", and Fly On at stops works for them.
- When you log out on the way to a stopover and land while away, Fly On at stops no longer buys the next ticket days later: you have 5 minutes after logging in, as after any landing.
- After logging out on the last flight of a split trip and landing while away, the window said "On the way to" the place you had already reached.
- **Not continuing**, or switching off Fly On at stops, now also stops a next ticket that is still waiting for its price. So do **Clear**, closing the flight map and clicking another destination: before, SmartFlight could still buy the old ticket up to 2 seconds later.
