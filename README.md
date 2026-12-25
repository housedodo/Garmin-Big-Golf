# Swing Sim for Garmin Forerunner 965

Swing with the watch on and see an estimated carry distance.
**Compiles for the fr965, but not yet run on a watch.**

## Build and install
1. Install the Connect IQ SDK Manager from developer.garmin.com/connect-iq, sign in,
   and download the latest SDK and the Forerunner 965 device.
2. In VS Code, install the "Monkey C" extension and open this folder.
3. Run "Monkey C: Generate a Developer Key".
4. Run "Monkey C: Build for Device" and pick fr965.
5. Connect the watch by USB and copy the .prg file to GARMIN/APPS.
   On a Mac you need an MTP file transfer app, such as OpenMTP.

## Use
- Wear the watch on your lead wrist (left if you are right-handed).
- UP/DOWN picks Range or Course, START opens it.
- UP/DOWN picks the club, START arms, then swing. It buzzes when it has a result.
- On the result screen, UP/DOWN nudges the estimate by 2% of clubhead speed per press
  towards your real distance. This is saved per club.
- START swings again, BACK returns to the club list.

## Limits
- No wind, slice or hook. The roll is a fixed share of carry for each club.
- A swing counts when you stand still for a moment, turn back and swing through:
  a peak of 600 deg/s, 120 degrees back and 90 through (wedge: 350, 60 and 45).
  The backswing has to stay below 60% of the peak speed, which rules out waving.
- To rule out racket-style swings, the arm has to hang down at the start and be within
  60 degrees of that direction again at impact. "arm" on the result screen is that angle.
- The watch delivers motion data once a second, so the result can lag by up to about 1 s.
- Each shot plays as a 3D flight seen from a chase camera, with an impact flash
  and a bounce and roll on landing.
- Course: one straight par 4. No aiming; two putts are added once you reach the green.
- Launch angle, spin and strike quality are assumed for each club.
