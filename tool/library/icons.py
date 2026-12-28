"""Makes assets/library/icons.json, the icons of the studio's library.

They are Microsoft's Fluent Emoji in their one-colour version (MIT licence, see
assets/library/LICENSE.txt), as packed by Iconify:

    npm pack @iconify-json/fluent-emoji-high-contrast@1.2.6
    tar xzf iconify-json-fluent-emoji-high-contrast-1.2.6.tgz
    python tool/library/icons.py package
"""

import json
import re
import sys
from pathlib import Path

PLANTS = """blossom bouquet cactus cherry-blossom coral deciduous-tree evergreen-tree
fallen-leaf four-leaf-clover herb hibiscus hyacinth leaf-fluttering-in-wind lotus
maple-leaf palm-tree potted-plant rose rosette seedling shamrock sheaf-of-rice
sunflower tulip white-flower wilted-flower mushroom""".split()

SKY = """cloud cloud-with-lightning cloud-with-lightning-and-rain cloud-with-rain
cloud-with-snow comet crescent-moon cyclone desert desert-island droplet fire
first-quarter-moon first-quarter-moon-face full-moon full-moon-face
globe-showing-americas globe-showing-asia-australia globe-showing-europe-africa
glowing-star high-voltage milky-way mount-fuji mountain national-park new-moon-face
night-with-stars rainbow ringed-planet rock shooting-star snow-capped-mountain
snowflake snowman snowman-without-snow star sun sun-behind-cloud
sun-behind-rain-cloud sun-with-face sunrise sunrise-over-mountains sunset tornado
umbrella umbrella-with-rain-drops volcano waning-gibbous-moon water-wave
wind-face""".split()

PEOPLE = """anatomical-heart astronaut backhand-index-pointing-down
backhand-index-pointing-left backhand-index-pointing-up bone brain call-me-hand
clapping-hands crossed-fingers eye eyes flexed-biceps folded-hands footprints
hand-with-fingers-splayed hand-with-index-finger-and-thumb-crossed handshake
heart-hands index-pointing-up love-you-gesture mouth ninja oncoming-fist
open-hands person-biking person-cartwheeling person-climbing person-in-lotus-position
person-lifting-weights person-mountain-biking person-playing-handball
person-rowing-boat person-running person-superhero person-surfing person-swimming
raised-fist raised-hand raising-hands santa-claus sign-of-the-horns skier
snowboarder thumbs-down thumbs-up tongue tooth victory-hand vulcan-salute
waving-hand writing-hand""".split()

SYMBOLS = """aquarius aries atom-symbol biohazard cancer capricorn check-mark copyright
cross-mark curly-loop dotted-six-pointed-star double-exclamation-mark
eight-pointed-star eight-spoked-asterisk exclamation-question-mark
fast-forward-button female-sign fleur-de-lis gemini heavy-dollar-sign infinity
keycap-0 keycap-1 keycap-2 keycap-3 keycap-4 keycap-5 keycap-6 keycap-7 keycap-8
keycap-9 leo libra male-sign no-entry pause-button peace-symbol pisces play-button
plus prohibited radioactive recycling-symbol red-exclamation-mark red-question-mark
registered repeat-button right-arrow sagittarius scorpio shuffle-tracks-button
sparkle taurus trade-mark up-arrow virgo warning wavy-dash wireless
yin-yang""".split()

LEFT_OUT = re.compile(
    r"(oclock|thirty)$|heart$(?<!heart-hands)|cigarette|coffin|funeral|headstone|mailbox|"
    r"banknote|yen|pager|syringe|bikini|swimsuit|briefs|toilet|plunger|petri|urinal|"
    r"wheelchair$|hotel|kaaba|card-index|white-cane|crutch|x-ray|breast|vomiting|"
    r"nauseated|pile-of-poo|sake$|page-|tray$|worn|postbox|receipt|fax"
)
HEARTS = "red-heart beating-heart broken-heart growing-heart sparkling-heart two-hearts mending-heart".split()

BASE = {
    "Animals": ("Animals & Nature", lambda n: n not in PLANTS),
    "Nature": (None, PLANTS + SKY),
    "Food": ("Food & Drink", lambda n: n not in PLANTS),
    "Fun and sports": ("Activities", lambda n: True),
    "Faces and hearts": ("Smileys & Emotion", lambda n: True),
    "People": (None, PEOPLE),
    "Travel": ("Travel & Places", lambda n: n not in SKY),
    "Things": ("Objects", lambda n: True),
    "Symbols": (None, SYMBOLS),
}


def in_black(body):
    # Black is what SVG uses anyway, unless a group around it says otherwise.
    black = ' fill="#000"' if 'fill="none"' in body else ""
    return body.replace(' fill="currentColor"', black)


def main(package):
    icons = json.loads((package / "icons.json").read_text())["icons"]
    groups = json.loads((package / "metadata.json").read_text())["categories"]
    result = {}
    for category, (group, chosen) in BASE.items():
        names = chosen if group is None else [n for n in groups[group] if chosen(n)]
        result[category] = {
            name: in_black(icons[name]["body"])
            for name in names
            if name in HEARTS or not LEFT_OUT.search(name)
        }
    count = sum(len(names) for names in result.values())
    out = Path(__file__).parents[2] / "assets/library/icons.json"
    out.write_text(json.dumps(result, separators=(",", ":")) + "\n")
    print(f"{count} icons, {out.stat().st_size // 1024} KB")


main(Path(sys.argv[1]))
