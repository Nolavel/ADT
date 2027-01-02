"""Everything that is said in Blackrock, by id: who says it, and what.

make_voices.py turns it into assets/voices/ and data/voice_bank.tres. The text is what the
subtitles show, so it is written to be read as well. What the police say keeps to
docs/blackrock_authorities.md: BRPD goes to a PLACE and never has a name, people see faces,
machines read eyes. `Text|How it is spoken` where the two differ.
"""

STATIONS = {
    "EAST ICE": "East Ice", "SOUTH-EAST": "South East", "SOUTH-WEST": "South West", "OPEN BAY": "Open Bay",
    "NORTH-WEST": "North West", "AXIS GATE": "Axis Gate", "CALDERA": "Caldera", "TANGE": "Tange",
    "BRANCH ROW": "Branch Row", "MIDWAY": "Midway", "OUTER ICE": "Outer Ice", "SEA END": "Sea End",
    "SKY EAST ICE": "Sky East Ice", "SKY SOUTH-WEST": "Sky South West", "SKY AXIS GATE": "Sky Axis Gate",
}
DOCKS = {
    "METRO CALDERA": "Metro Caldera", "EAST FOOT": "East Foot", "SUMP HILL": "Sump Hill", "SOUTH FOOT": "South Foot",
    "DRY DOCK": "Dry Dock", "WEST FOOT": "West Foot", "NORTH FOOT": "North Foot",
    "MARUYAMA SOUTH": "Maruyama South", "MARUYAMA WEST": "Maruyama West", "MARUYAMA NORTH": "Maruyama North",
    "DARWIN'S GATE": "Darwin's Gate", "THE SLOT": "The Slot", "THE BATHS": "The Baths", "THE PASS": "The Pass",
    "WARM TERRACES": "Warm Terraces", "QUIET ROCK": "Quiet Rock", "SUNSET STEPS": "Sunset Steps", "HEAT WORKS": "Heat Works",
    "THE WALL": "The Wall", "THE RAMPART": "The Rampart", "THE SHELF": "The Shelf",
}
LINES_OF = {
    "M1": ["EAST ICE", "SOUTH-EAST", "SOUTH-WEST", "OPEN BAY", "NORTH-WEST", "AXIS GATE"],
    "M2": ["CALDERA", "AXIS GATE", "TANGE", "BRANCH ROW", "MIDWAY", "OUTER ICE", "SEA END"],
    "M3": ["SKY EAST ICE", "SKY SOUTH-WEST", "SKY AXIS GATE"],
}
BUSES = {
    "low": list(DOCKS)[:7] + LINES_OF["M1"] + list(DOCKS)[10:],
    "sky": LINES_OF["M3"] + list(DOCKS)[7:10],
}
## What there is to know about a stop before one gets there.
REMARKS = {
    ("M1", "AXIS GATE"): "Change there for the Axis Express.",
    ("M2", "AXIS GATE"): "Change there for the Ice Ring.",
    ("M2", "CALDERA"): "This train ends there.",
    ("M2", "SEA END"): "The line ends there. The ice does not.",
}
SECTORS = {
    "north": "north of Maruyama", "north_east": "north east of Maruyama", "east": "east of Maruyama",
    "south_east": "south east of Maruyama", "south": "south of Maruyama", "south_west": "south west of Maruyama",
    "west": "west of Maruyama", "north_west": "north west of Maruyama", "middle": "on Maruyama itself",
}
## Whom the subtitles name.
SPEAKERS_SAID = {
    "line_low": "LINE", "line_sky": "LINE", "desk_low": "DESK", "desk_sky": "DESK", "desk_glare": "DESK",
    "cruiser": "CRUISER", "walker": "PATROL", "robot": "PATROL", "robot_near": "INSPECTOR", "drone": "DRONE",
    "drone_net": "DRONE", "hailer": "CRUISER", "inspector": "INSPECTOR", "lender": "LENDER", "cook": "COOK",
}
DESKS = {"low": "Doggerland", "sky": "The Manifold", "glare": "The Glare"}


def slug(title: str) -> str:
    return title.lower().replace(" ", "_").replace("-", "_").replace("'", "")


def _pa() -> dict[str, tuple[str, str]]:
    said = {}
    for line, stops in LINES_OF.items():
        voice = "line_sky" if line == "M3" else "line_low"
        for stop in stops:
            remark = REMARKS.get((line, stop), "")
            said["next_%s_%s" % (line.lower(), slug(stop))] = (voice, ("Next stop, %s. %s" % (STATIONS[stop], remark)).strip())
            said["here_%s" % slug(stop)] = (voice, "%s." % STATIONS[stop])
            if line != "M2" or stop in ("CALDERA", "SEA END"):
                said["comes_%s_%s" % (line.lower(), slug(stop))] = (voice,
                        "The train to %s is coming in. Stay behind the glass." % STATIONS[stop])
    for where, stops in BUSES.items():
        for stop in stops:
            said["dock_%s" % slug(stop)] = ("line_" + where, "Next stop, %s." % {**STATIONS, **DOCKS}[stop])
    for where in ("low", "sky"):
        said["closing_%s_0" % where] = ("line_" + where, "Stand clear. The doors are closing.")
        said["closing_%s_1" % where] = ("line_" + where, "Please let the doors close.")
    for i, text in enumerate((
            "Look into the reader. Your eye is your ticket.",
            "A ride that is not paid for is not forgotten. It is added.",
            "If you see something, call it in. We need the place, not the person.",
            "Do not walk under the decks. Nobody looks after the ice.",
            "Coupons are changed at the machine. Coupons do not remember you.",
            "There is wind on the platform. Keep hold of what is yours.",
            "Inspectors ride this line. They come in pairs.")):
        said["notice_low_%d" % i] = ("line_low", text)
    for i, text in enumerate((
            "Welcome to the Manifold. Fares are higher here, and so is the view.",
            "Please keep the squares clear for those who live here.",
            "Your eye has been read. Have a good evening.",
            "The clouds are below you. Please do not lean over the rail.")):
        said["notice_sky_%d" % i] = ("line_sky", text)
    return said


def _radio() -> dict[str, tuple[str, str]]:
    said = {}
    for where, name in DESKS.items():
        desk = "desk_" + where
        said["%s_assault" % desk] = (desk, "All units. Somebody has been attacked.")
        said["%s_theft" % desk] = (desk, "All units. Something has been stolen.")
        for sector, words in SECTORS.items():
            said["%s_at_%s" % (desk, sector)] = (desk, "%s, %s. Go to the place." % (name, words))
        said["%s_told" % desk] = (desk, "Somebody called it in. A face, no name.")
        said["%s_seen" % desk] = (desk, "One of ours was near it.")
    said["desk_low_nobody"] = ("desk_low", "Nobody is free. It goes on the list.")
    said["desk_sky_nobody"] = ("desk_sky", "Nobody is free. Give it two minutes.")
    said["desk_glare_nobody"] = ("desk_glare", "Everybody is busy. That is new.")
    said["desk_low_empty"] = ("desk_low", "Then it stays open. Like the others.")
    said["desk_sky_empty"] = ("desk_sky", "Understood. The report stays open.")
    said["desk_glare_empty"] = ("desk_glare", "Thank you. We have the eye anyway.")
    for i, text in enumerate(("Cruiser here. I have it, on my way.", "Cruiser. Coming down to the place.",
            "Copy that. The cruiser is moving.")):
        said["cruiser_go_%d" % i] = ("cruiser", text)
    for i, text in enumerate(("Cruiser. I am over the place now.", "I am there. My lights are on.")):
        said["cruiser_there_%d" % i] = ("cruiser", text)
    for i, text in enumerate(("Nobody stayed for us. Going back.", "The place is quiet. I am leaving it.",
            "Nothing here but ice. Back to the ring.")):
        said["cruiser_leaves_%d" % i] = ("cruiser", text)
    for i, text in enumerate(("This is B.R.P.D. This place has been reported.|This is B, R, P, D. This place has been reported.",
            "Stay calm. We came for the place, not for you.", "Move along. This place is being looked at.")):
        said["hailer_%d" % i] = ("hailer", text)
    for i, text in enumerate(("Drone nine. I am going to the place.", "Drone nine again. I am on my way to it.")):
        said["drone_go_%d" % i] = ("drone_net", text)
    for i, text in enumerate(("Lower your hands, please.", "I can see your hands. Lower them.",
            "Hands down. Nobody has reported you yet.")):
        said["drone_watches_%d" % i] = ("drone", text)
    for i, text in enumerate(("You there. Stay where you are.", "Stand still. This place was reported.")):
        said["drone_sees_%d" % i] = ("drone", text)
    for i, text in enumerate(("There is nobody here. Back to the round.", "Search is over. Nobody found.")):
        said["drone_leaves_%d" % i] = ("drone_net", text)
    return said


## What they talk about when nothing happens, a line after a line. By stratum.
TALK = {
    "low": [
        [("desk_low", "Pair one, say something."), ("walker", "It is quiet. He reads, I look.")],
        [("walker", "How many so far?"), ("robot", "Sixty one eyes. Nobody owes.")],
        [("desk_low", "Doggerland desk. Fourteen reports are open. No hurry.")],
        [("walker", "Pair two is stopping for noodles."), ("desk_low", "You stopped an hour ago.")],
        [("desk_low", "There is wind on the ice. Keep to the decks tonight.")],
        [("walker", "Somebody is up on the gallery."), ("robot", "That is a clerk. The clerk has paid.")],
        [("walker", "Did anybody see who it was?"), ("desk_low", "Somebody saw a face. That is all.")],
        [("robot", "My partner is cold."), ("walker", "Your partner is fine.")],
    ],
    "sky": [
        [("desk_sky", "Manifold desk. Two reports today, both answered.")],
        [("walker", "The square is full. Nobody looks up."), ("desk_sky", "Nobody has to.")],
        [("cruiser", "The ring is clear. Pretty lights tonight."), ("desk_sky", "Keep the channel free, please.")],
        [("desk_sky", "Tickets are being checked on the M three.|Tickets are being checked on the M 3.")],
    ],
    "glare": [
        [("desk_glare", "Good evening. Nothing is open in the Glare.")],
        [("cruiser", "Glare ring. Nothing moves that should not."), ("desk_glare", "Thank you. We know.")],
        [("desk_glare", "Every eye up here is known to us.")],
    ],
}


def _talk() -> dict[str, tuple[str, str]]:
    return {"talk_%s_%d_%d" % (where, i, k): line
            for where, talks in TALK.items() for i, talk in enumerate(talks) for k, line in enumerate(talk)}


def _inspectors() -> dict[str, tuple[str, str]]:
    said = {}
    for i, text in enumerate(("Tickets, please. Look at him, not at me.", "Ticket check. My partner will read your eye.")):
        said["inspector_asks_%d" % i] = ("inspector", text)
    for i, text in enumerate(("You have paid. Thank you.", "Clear. Have a good ride.")):
        said["inspector_passes_%d" % i] = ("robot_near", text)
    for i, text in enumerate(("Not paid. It goes on your eye. Out, please.", "This eye has not paid. Leave the train.")):
        said["inspector_throws_%d" % i] = ("robot_near", text)
    return said


def _lender() -> dict[str, tuple[str, str]]:
    """Close to his ear, and always friendly (world/trade/loan/lenders.gd)."""
    said = {
        "soon": ("It is nearly time. We thought you would like to know.",),
        "late": ("You are late. We are not angry.", "It is later now.", "You still have your legs. We know somebody who pays for legs.",
                 "Smile. You owe us.", "Half was the easy part."),
        "busy": ("Are you busy? This will not take long.", "He is hurting you. We can lend you something for that.",
                 "We see this is a bad moment."),
        "free": ("All paid. We will miss you.",),
    }
    return {"lender_%s_%d" % (when, i): ("lender", text) for when, texts in said.items() for i, text in enumerate(texts)}


def _cooks() -> dict[str, tuple[str, str]]:
    """Somebody's food is gone. The cook does not look down (world/gusts/gusts.gd)."""
    return {"cook_next_%d" % i: ("cook", text) for i, text in enumerate(("Next.", "Next one.", "Who is next?"))}


SAID: dict[str, tuple[str, str]] = {**_pa(), **_radio(), **_talk(), **_inspectors(), **_lender(), **_cooks()}
