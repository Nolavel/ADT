# Gusts: what the wind behind a hover takes

Why: Stan's board has it as the plain cruelty of the street. A gust turns the bag over, the food goes down past the edge, and the cook, who
does not look down, says "Next". It costs less to lose a meal than to save it. The world does not stop for anybody, and it does not explain itself.

`Gusts` (`world/gusts/gusts.gd`) is a world system after `CrowdSystem`. What it takes flies as a `Takeaway`; who comes over is a `LowPass`.

## A meal is in one's hand

At a stall one no longer is fed on the spot. One pays and has a hot pouch (`MealComponent`, a child of the player): it is eaten in 9 s, standing or
walking, and fills bit by bit. At a run or with his fists up he does not eat. What he has eaten he has eaten; the rest can be lost:

- to the wind, if he faces it;
- to whoever strikes him (`Player.be_struck()`).

It warms at the first bite. It is not saved. Nobody gives the money back. Dinners in the halls and tins out of a machine are as they were.

## Somebody comes over

| | |
|---|---|
| When | 60 to 130 s on foot within 24 m of a stall that serves, where somebody eats; never two within 90 s |
| While he eats | 4 times in 10, and only if he has seen it happen to somebody else before |
| How | 36 m/s, down over the place before the stall to 4.6, 6.0 or 7.6 m and up again, clear of everything (`LowPass.is_free()`, a line a tick) |
| Takes | what is within 11 m of it, on the same floor |

**The warning is the street itself.** One hears it from four seconds away, the stall rattles for 2.5 s (`Stall.rattle()`), and those who have eaten
here before turn their back to it. One of them always has not. No text, no mark.

**Who has their back to it keeps the food.** The same for everybody: which way the body looks when the wind is there, against the way it blows. His body
looks where the camera looks, so whoever turns to watch the hover come has lost his meal. A wall behind one or a roof above will do as well.

**What is lost** flies down the wind: into the face of somebody 3.5 to 16 m off, who stands still, lets it fall and goes on without a word, or to the floor,
or over the edge of the deck. Whoever lost it looks after it for a moment and leaves. The cook calls the next one (`cook_next`).

**He himself at the wheel** does the same to others: faster than 12 m/s, within 8 m of somebody who eats.

Passes are drawn by a `HoverFleet` of their own and have no body: nothing is solid that low.

The numbers are an agent's. From the board are the gust, the word, the bag in the face and that nobody reacts. That one's back saves the food and that he eats
out of his hand are an agent's too.

## Not built

Birds on the cables, umbrellas and hats, the chair that is tipped over. They hang on `Gusts.blow()` when they come.
