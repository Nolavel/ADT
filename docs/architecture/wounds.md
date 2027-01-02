# Wounds, blood and what mends them

What a fight leaves on him, who minds it, and where it is set right. Why: `docs/core_loop.md` §5, an act has two
results, and this is the one he carries on him.

## On him (`WoundsComponent`, a child of the player)

- **Blood on the clothes**, 0 to 1. His blows on people, a shot from nearer than 3.5 m, a death, and every blow he takes. From 0.25 on it
  shows (`is_bloody()`). It does not go by itself. Robots do not bleed. The shader lays it on the cloth (`person.gdshader`, instance uniform `blood`).
- **Clothes are no mask.** `core_loop.md` says no disguise, so nothing hides a face. They are a trace: blood is seen from 16 m, a face from 6. Somebody else's: `clothes.md`.
- **An open wound** (`HealthComponent.Condition.BLEEDING`): the blow that brings him into the last third. It soaks the clothes and leaves drops on the ground (`BloodDrops`).
- **A broken bone** (`FRACTURE`): a fall. Half the pace, swaying from leg to leg, no running. Neither goes by itself and a night does not mend them.
- Saved with the player. The card on his Votive says `BLOOD ON YOU`.

## Who minds (`PriceOnHim`)

| | Blood | Cannot run |
|---|---|---|
| Glare | A clerk or a resident calls, others step back, the BRPD takes him (`BroughtIn`). Halls do not serve him, no lift takes him up there | nobody |
| Manifold | People step back, or call. Shops do not serve him, save those that mend and clean | nobody |
| Doggerland | nobody | A thug comes for what he has on him, one in 90 s at most (`OnAir.may_rob()`). The same for whoever has no strength left, see `nerves.md` |

What a machine refuses him for says `NOT LIKE THAT`.

## Where it is set right

It is the thirtieth century (Stan, 2027-01-01): nobody bandages and nobody washes. What differs is who may have it, and what the city gets to know.

| | What | Costs | But |
|---|---|---|---|
| Glare, `Veil` | A curtain of light in both doorways of a hall. One walks through it, clean and whole | 14 | It has read whose blood that was: as good as being read beside a deed (`EyeLog.note_blood()`) |
| Manifold, `ShopCounter` under red signs | `LUNGS`, `TEETH`, `NEW HANDS` print skin and set bones. `LAUNDRY`, `CLEAN AIR` clean with light. A ring goes over him (`Sweep`), 2 s | 9 and 3 | The eye is read |
| The clinic at CALDERA PATH | The same box beside its door. Nobody is in there | 9 | The eye is read, and a shut one is refused |
| Behind the door with the eye, `NewEyes` | Foam and staples, as for hulls. Two hours | 10 coupons | Two thirds of himself, and the blood stays on him. Nobody reads anything |

## Skin Seal

Found in flats or sold by metro machines. Seal foam stops BLEEDING and restores up to 15 HP below half health. It leaves FRACTURE and blood intact. See [clothes](clothes.md) for exchanging clothes and [field kit](../planned_scope.md#field-kit-in-play) for the spare jacket.
