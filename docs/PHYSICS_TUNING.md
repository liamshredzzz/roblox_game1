# Tuning the ride

Everything is in `src/shared/Config/PhysicsConfig.luau`. Change one number at a
time, by 10 to 20 percent, and run `scripts/test.sh` afterwards: it notices if
the track can no longer be finished.

| If the bike feels... | Change |
|---|---|
| Too quick or too slow altogether | `pace`. Jumps go just as far, but star times need setting again |
| Slow to get going | `acceleration` up |
| Too fast to react to | `maxSpeed` down |
| Floaty in the air | `gravity` up. Jumps get shorter, so check the gaps |
| Slow to flip | `airSpinSpeed` or `airSpinAcceleration` up |
| Twitchy in the air | `airSpinAcceleration` down |
| Not rewarded for flips | `flipBoost` up, and `boostedSpeed` with it |
| Weak on the brakes | Less `gravity` means less grip: `brakeDeceleration` and `tireGrip` up |
| Rearing up in the air on GO | `throttleLift` down, but then GO alone may finish a level |
| Hard to stop spinning | `airSpinDamping` up |
| Reluctant to wheelie | `groundLeanTorque` up |
| Too easy to loop over backwards | `groundLeanTorque` or `groundLeanSpeed` down |
| Too easy to tip when standing still | `standingLeanShare` down |
| Hard to lean at a crawl | `fullLeanSpeed` down |
| Bouncy on landing | `reboundDamping` up |
| Stiff over bumps, or the shocks hardly move | `springStiffness` down |
| Losing speed on ramps and at the end of the travel | `springRise` up |
| Slowed by curves and ramps | `compressionDamping` down |
| Weak on hills | `hillAssist` up |
| Unfair about crashes | `helmetCrashSpeed` up |
| Quick to give up on a stuck bike | `strandedSeconds` up |

The bike and rider are drawn, and collide, `size` times as big as their shapes in
`BikeParts` and `RiderParts`. Changing it moves everything with it, but the levels
have to be test-ridden again: saws, lifts and pendulums leave little room.

Two limits:

- `suspensionTravel` must stay well below `wheelRadius`, or fast wheels could
  sink through thin platforms.
- Every bike in the finished game uses these same numbers, so no bike can be
  faster than another.

Camera distance, look-ahead and button size are in `GameConfig.luau`.
