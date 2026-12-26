#!/usr/bin/env python3
"""Makes the emoji and the words that the iPhone keyboard offers, in Keyboard/Data."""

import bz2
import html
import re
import urllib.request
from collections import Counter, defaultdict
from pathlib import Path


EMOJI_URL = "https://unicode.org/Public/emoji/16.0/emoji-test.txt"
KEYWORDS_URL = (
    "https://raw.githubusercontent.com/unicode-org/cldr/release-46/common/{}/en.xml"
)
SENTENCES_URL = (
    "https://downloads.tatoeba.org/exports/per_language/eng/eng_sentences.tsv.bz2"
)

EMOJI_NOTICE = """\
# From the emoji data and CLDR of Unicode, under the Unicode License V3.
# Copyright © 1991-2024 Unicode, Inc. https://www.unicode.org/license.txt
"""
WORDS_NOTICE = """\
# Counted in the English sentences of https://tatoeba.org, which are under CC BY 2.0.
"""

# In the order of iOS, which shows the first two as one.
GROUPS = {
    "Smileys & Emotion": "Smileys & People",
    "People & Body": "Smileys & People",
    "Animals & Nature": "Animals & Nature",
    "Food & Drink": "Food & Drink",
    "Activities": "Activity",
    "Travel & Places": "Travel & Places",
    "Objects": "Objects",
    "Symbols": "Symbols",
    "Flags": "Flags",
}
SKIN_TONES = [chr(code) for code in range(0x1F3FB, 0x1F400)]

# Other names say more about the sentences than about what people write.
NAMES = """
    I I'm I've I'll I'd OK TV Mr Mrs Dr Internet
    Monday Tuesday Wednesday Thursday Friday Saturday Sunday
    January February April June July August September October November December
    Christmas Halloween Easter English French German Spanish Italian Japanese Chinese
    Australia Sydney Melbourne Brisbane America American London Paris Europe
    Japan China France Germany Italy Spain Canada India
""".split()

# The start of words that a keyboard should not bring up by itself.
UNWANTED = tuple(
    """
    fuck shit bullshit cunt bitch whore slut nigg negro fag rape rapi dick cock penis
    vagina porn sex suicid kill murder gay lesbian homosexual prostitut nazi terroris
    bastard asshole
    """.split()
)
UNWANTED_WORDS = {"ass", "die", "dying", "dead", "hell", "tits", "retarded"}

LEAST_WORD_COUNT = 10
LEAST_PAIR_COUNT = 100
SENTENCE_START = "^"


def main():
    folder = Path(__file__).parent.parent / "Keyboard" / "Data"
    folder.mkdir(exist_ok=True)
    (folder / "Emoji.txt").write_text(EMOJI_NOTICE + make_emoji())
    (folder / "Words.txt").write_text(WORDS_NOTICE + make_words())


def download(url: str) -> bytes:
    with urllib.request.urlopen(url, timeout=120) as response:
        return response.read()


def make_emoji() -> str:
    """Returns a line for each emoji, with what it can be found by. A + marks those that
    come in skin tones, and a line with = starts a group."""
    keywords = defaultdict(list)

    for folder in ("annotations", "annotationsDerived"):
        text = download(KEYWORDS_URL.format(folder)).decode()

        for emoji, words in re.findall(r'<annotation cp="([^"]+)"[^>]*>([^<]+)<', text):
            keywords[emoji] += re.findall(r"[\w'-]+", html.unescape(words).lower())

    group = ""
    names = {}

    for line in download(EMOJI_URL).decode().splitlines():
        if line.startswith("# group: "):
            group = GROUPS.get(line.removeprefix("# group: "), "")
        elif match := re.match(r"([0-9A-F ]+?) *; fully-qualified *# \S+ E\S+ (.+)", line):
            emoji = "".join(chr(int(code, 16)) for code in match[1].split())
            names[emoji] = (group, match[2])

    lines = {group: [f"={group}"] for group in GROUPS.values()}

    for emoji, (group, name) in names.items():
        if any(tone in emoji for tone in SKIN_TONES):
            continue

        # Unicode puts the tone after the first person and drops the variation selector.
        toned = emoji[0] + SKIN_TONES[0] + emoji[1:].removeprefix("\ufe0f")
        words = re.findall(r"[\w'-]+", name.lower()) + keywords[emoji.replace("\ufe0f", "")]
        line = f"{emoji}{'+' * (toned in names)}\t{' '.join(dict.fromkeys(words))}"
        lines[group].append(line)

    return "\n".join(line for group in lines.values() for line in group) + "\n"


def make_words() -> str:
    """Returns the words from the most to the least common, then pairs of words. After
    each is what most often follows it."""
    lines = bz2.decompress(download(SENTENCES_URL)).decode().splitlines()
    sentences = [
        re.findall(r"[A-Za-z]+(?:'[A-Za-z]+)*|[^A-Za-z\s]", line.split("\t")[2].replace("’", "'"))
        for line in lines
        if line.count("\t") == 2
    ]
    small, capital = Counter(), Counter()

    for sentence in sentences:
        for word in sentence[1:]:
            (small if word[0].islower() else capital)[word.lower()] += 1

    names = {name.lower(): name for name in NAMES}

    def read(token: str) -> str | None:
        word = token.lower()

        if token in ".!?":
            return SENTENCE_START
        if word in names and capital[word] > small[word]:
            return names[word]
        if not word[0].isalpha() or small[word] <= capital[word]:
            return None
        if word.startswith(UNWANTED) or word in UNWANTED_WORDS:
            return None
        return word

    counts = Counter()
    followers = defaultdict(Counter)

    for sentence in sentences:
        words = [SENTENCE_START, *map(read, sentence)]
        counts.update(word for word in words if word and word != SENTENCE_START)

        for index in range(1, len(words)):
            word, previous = words[index], words[index - 1]

            if word and word != SENTENCE_START and previous:
                followers[previous][word] += 1

                if index > 1 and words[index - 2] and previous != SENTENCE_START:
                    followers[f"{words[index - 2]} {previous}"][word] += 1

    known = [word for word, count in counts.most_common() if count >= LEAST_WORD_COUNT]
    pairs = [
        pair
        for pair, counter in followers.items()
        if " " in pair and counter.total() >= LEAST_PAIR_COUNT
    ]

    def find_followers(text: str) -> str:
        return " ".join(word for word, count in followers[text].most_common(3) if count >= 4)

    result = []

    for text in [*known, SENTENCE_START, *sorted(pairs)]:
        next_words = find_followers(text)

        # A pair only helps when it says more than its last word.
        if " " not in text or next_words != find_followers(text.split()[1]):
            result.append(f"{text}\t{next_words}")

    return "\n".join(result) + "\n"


if __name__ == "__main__":
    main()
