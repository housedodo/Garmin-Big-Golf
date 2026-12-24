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
- Any fast wrist movement above 600 deg/s (350 for the wedge) counts as a swing.
- Each shot plays as a 3D flight seen from a chase camera, with an impact flash,
  slow motion at the top and a bounce and roll on landing.
- Course: one straight par 4. No aiming; two putts are added once you reach the green.
- Launch angle, spin and strike quality are assumed for each club.
