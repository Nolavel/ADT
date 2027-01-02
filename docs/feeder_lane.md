# Caldera feeder lane

The first street is walked, nothing drives there (`CLAUDE.md`, a world without wheels):
no line down the middle, no rails, gutters at the foot of the walls. It asks whether to
stay in view, step inside or get behind the pump. A person who already recognised Syd keeps that memory. Neither shadows nor the
door trigger grant anonymity. The existing perception ray against WALL decides
what a witness can see.

## At the controller

- Start on foot. Since 2027-01-02 he looks down the road (`docs/architecture/first_evening.md`): turn round and walk uphill to the Caldera terminal,
  hold F and ride to Maruyama. The hover is parked by the lower side opening.
- At the orange ROOMS sign on the left, cross the level threshold and approach
  the bunk. The sleep picker and the room ID belong to the existing LodgingRoom.
- Past the hover, slip behind the louvred enclosure. Check the far end before
  emerging. Press ] to inspect reactions and health, then hide the readouts.
- At F0, F2 or F5, request the middle stop with F in the shaft. Cross the
  bridge, board the ring, request the next stop, then cross back to a shaft.
  Hold Shift with F for descent. Maruyama has no ring bridge.

## Who can see the shortcut

Clerk2 alternates between the board and a view across the lane. The clerk can
report an incident under the existing witness rules. Commuter3 heads to the
station, pauses under cover and comes back by the pump. Vagrant6 walks between
the night desk, heat exchanger and awning. Keep all three on ordinary navigation.

For a repeatable sight check, wait for Clerk2 at the Street marker looking down
local −X. At z 21, stand at x 0.6, go around the enclosure to x −4.1 and return.
The clerk sees Syd, loses sight and sees him again. Neither position is out of
range. The observation alone does not trigger a call. Check the separate memory
and reporting tests before changing the witness rules.

The gallery above the lane hangs 5.7 m over it, and the navigation bake takes
everything from 4 m up for a passage. Commuter3 must be able to walk through to the Timetable marker at z 30.7.

## Integration

**Claude** — the lane's +Z axis runs from spawn to the feeder in 35.78 m.
Both ends run into the hill (local z −17.5 and 40.5), open edges carry a barrier.
Before that the slab was a ledge of 0.8 to 2.2 m: neither the player nor a patrol
called to the street could get onto it. Nothing may hang lower than 4 m over the
slabs (`WorldNavigationSystem.MIN_PASSAGE`), or people take the street for closed.
The feeder station looks down the street, sign and way out.
The landing occupies local z 9–13. The pump occupies x −3 to −0.7, z 17.85
to 24.15. Test witness vision across the pump and through the room door.
The walls are in place before the first navmesh bake. Preserve the 36 IDs.
Keep the reaction words and gaze visible while diagnostics are off.

**Antigravity** — keep street lighting local to the fixtures. Grade changes
should preserve the warm door, cold shutters and amber arrows up to the
station in the walking view. Check the real camera at 16:00 and dusk. The lane
uses nine batches, two signs, five local omni lights and one near-field
spot. Its shadow fades at 19–25 m. The shader uses lane-local metres to keep
wet streaks by drains, chips in painted trim and repairs on paving. Test the
day tower colours and their inspection view as well as the clock at dusk.

**Retest after a map bake** — the Caldera platform is at world y 138.7722.
If the terrain changes, align the two approach slabs to the new platform and
recheck the spawn clearance, hover, carbine, bed and every crowd start. The
street is authored in world.tscn with the stress crowd. The rest of the city
has no automatic street generation.
