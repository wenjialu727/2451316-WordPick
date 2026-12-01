"""Generate the WordPick synthetic reading-page dataset and its ground truth.

The renderer lays out every word itself, so the word-level ground truth is
recorded at layout time (no manual annotation, no post-hoc estimation).

Usage (Windows or any OS with Pillow installed):
    python scripts/dataset/generate_dataset.py

Outputs:
    dataset/images/page-XX.png
    dataset/ground-truth.json

Annotation convention for real photographs:
    A line or word whose text is not human-verified must use the marker
    `unknown` (see UNKNOWN_TEXT). The evaluator skips `unknown` truth entries:
    they count neither in the recall denominator nor in the CER denominator,
    and they never participate in word matching. Entries for non-generated
    images (for example `real-01.jpg`) are preserved when this script re-runs.
"""

import json
import os
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
DATASET_DIR = ROOT / "dataset"
IMAGE_DIR = DATASET_DIR / "images"

# Marker for human-unverified ground truth; the evaluator skips these entries.
UNKNOWN_TEXT = "unknown"

PAGE_WIDTH = 1200
PAGE_HEIGHT = 1600
MARGIN_X = 100
MARGIN_TOP = 96
MARGIN_BOTTOM = 96
BODY_SIZE = 28
BODY_LINE_HEIGHT = 44
TITLE_SIZE = 42
TITLE_LINE_HEIGHT = 58
PARAGRAPH_GAP = 18

FONT_CANDIDATES = [
    r"C:\Windows\Fonts\arial.ttf",
    r"C:\Windows\Fonts\calibri.ttf",
    "/System/Library/Fonts/Supplemental/Arial.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
]

PASSAGES = [
    {
        "title": "Why Cities Need Trees",
        "paragraphs": [
            "A city street without trees is more than a dull place to walk. On a hot afternoon, paved roads and concrete walls hold heat long after sunset. Trees cool the air by releasing water through their leaves, and their shade can lower surface temperatures by several degrees.",
            "Trees also help with water. When heavy rain falls on bare ground, it runs quickly into drains and can cause flooding. Roots and soil slow that water down and let it sink in. A single large tree can hold hundreds of litres of rain during a storm.",
            "Yet planting a tree is only the first step. Young trees need water, space and care for many years. Cities that plan for this early spend less money later, and their streets stay cooler, quieter and more pleasant for everyone.",
        ],
    },
    {
        "title": "The Science of Sleep",
        "paragraphs": [
            "For a long time, sleep looked like wasted time. Today researchers know that the brain stays busy at night. While we sleep, it sorts memories, clears waste products and prepares the body for another day.",
            "Most adults need seven to nine hours of sleep. Short sleep is linked to poorer attention, weaker memory and a higher risk of illness. The problem is not only the number of hours but also their regularity. Going to bed at the same time each night helps the body clock work properly.",
            "Simple habits make a difference. Dim light in the evening, a cool bedroom and a fixed waking time all support good sleep. Coffee after lunch and bright screens late at night work against it.",
        ],
    },
    {
        "title": "Learning a Language as an Adult",
        "paragraphs": [
            "Many adults believe that only children can learn a new language well. Research tells a more hopeful story. Adults are often faster at learning grammar and vocabulary, while children may develop a more natural accent over time.",
            "Progress depends less on age than on practice. Short daily sessions beat long weekly ones, because the brain remembers what it meets often. Speaking from the first week is uncomfortable but useful, since mistakes show what needs work.",
            "Reading also helps. A page of simple English every day builds both vocabulary and confidence. Over a year, that habit can add up to hundreds of new words without any special effort.",
        ],
    },
    {
        "title": "The Cost of Fast Fashion",
        "paragraphs": [
            "Clothes are cheaper than ever, and wardrobes are fuller than ever. A shirt may be worn a few times and then forgotten. Behind that low price are long supply chains, large amounts of water and piles of waste.",
            "Making one cotton shirt can take thousands of litres of water. Synthetic fabrics are lighter on water but shed tiny plastic fibres when washed. These fibres end up in rivers and oceans, where they are hard to remove.",
            "Buying less and wearing clothes longer is the simplest response. Repairing a jacket or resoling a pair of shoes saves money and materials at the same time. Small habits, repeated by many people, change what factories decide to make.",
        ],
    },
    {
        "title": "How Maps Shape Our World",
        "paragraphs": [
            "A map is never a simple copy of the land. Every map chooses what to show and what to leave out. That choice shapes how we understand distance, borders and risk.",
            "Flat maps stretch a round planet, so some areas always look larger than they are. A map used for driving hides hills that matter to a walker. A map of rainfall can warn a farmer about a dry month ahead.",
            "Digital maps add another layer. They record where we go and suggest where to go next. Useful as they are, they can also narrow our view, because we tend to visit the places a map already puts in front of us.",
        ],
    },
    {
        "title": "The Return of the Wolves",
        "paragraphs": [
            "In the mid twentieth century, wolves disappeared from a large national park in the United States. Without them, deer grew in number and stayed in one place, eating young trees along the rivers.",
            "When wolves were brought back in 1995, the effect spread through the whole landscape. Deer moved more often and avoided open valleys. Trees and bushes returned, birds nested again, and even the shape of the rivers changed as banks held their soil.",
            "Scientists now call this a trophic cascade: a change at the top of the food chain that reaches every level below. The story is still debated in detail, but it shows how tightly connected an ecosystem can be.",
        ],
    },
    {
        "title": "Reading on Paper and on Screen",
        "paragraphs": [
            "Screens now carry much of what we read. They are convenient, searchable and always at hand. Yet studies of reading comprehension often find a small advantage for paper, especially for long and complex texts.",
            "One reason may be physical. A paper page gives clear clues about where we are in a text, and turning back to check something is easy. On a screen, notifications and links invite us to leave the page before we finish it.",
            "The lesson is not that one medium is always better. Short news is fine on a phone; a difficult report may deserve paper or a distraction free device. Matching the tool to the task is the real skill.",
        ],
    },
    {
        "title": "The Value of Public Libraries",
        "paragraphs": [
            "A public library offers more than shelves of books. It provides a warm room, a quiet desk and a reliable internet connection to anyone who walks in. For students without space at home, that can decide whether homework gets done.",
            "Libraries also teach. Free classes in computing, language and job skills reach people who would never pay for a course. Staff help visitors find official forms and understand them, which saves time for everyone involved.",
            "Running a library costs money, and budgets are always tight. But the return is broad: better reading, stronger skills and a shared place where neighbours meet. Few public services reach so many people for so little.",
        ],
    },
    {
        "title": "Why We Forget",
        "paragraphs": [
            "Forgetting feels like a failure, but it is part of how memory works. The brain receives far more information than it can keep, so it filters constantly. Most of what we see and hear is dropped within minutes.",
            "What survives depends on attention and meaning. A name heard once in a noisy room fades quickly, while a fact connected to something we already know stays longer. Sleep then helps to fix the important parts.",
            "This is why good study habits work. Spacing practice over days, testing yourself and explaining ideas in your own words all signal to the brain that a fact matters. Memory is less a bucket than a system of priorities.",
        ],
    },
    {
        "title": "Small Steps Toward Cleaner Air",
        "paragraphs": [
            "Air pollution is often pictured as a problem of distant factories. In many cities, however, much of it comes from traffic, heating and the daily choices of millions of people.",
            "Cleaner air rarely arrives in one large step. It comes from many small ones: buses that run on time, safe paths for bicycles, trees along busy roads and buildings that waste less heat. Each change is modest; together they add up.",
            "Individuals matter too, but they need support. A person who leaves the car at home needs a bus that arrives, and a family that sorts waste needs a service that collects it. Good rules make the greener choice the easier one.",
        ],
    },
]


def load_font(size):
    for candidate in FONT_CANDIDATES:
        if os.path.exists(candidate):
            return ImageFont.truetype(candidate, size)
    raise SystemExit("No TrueType font found. Install Arial or DejaVu Sans.")


def wrap_words(words, font, max_width):
    lines = []
    current = []
    current_width = 0.0
    space_width = font.getlength(" ")
    for word in words:
        width = font.getlength(word)
        if current and current_width + space_width + width > max_width:
            lines.append(current)
            current = [word]
            current_width = width
        else:
            if current:
                current_width += space_width
            current.append(word)
            current_width += width
    if current:
        lines.append(current)
    return lines


def normalized_box(left, top, right, bottom):
    return {
        "x": round(left / PAGE_WIDTH, 5),
        "y": round(top / PAGE_HEIGHT, 5),
        "width": round((right - left) / PAGE_WIDTH, 5),
        "height": round((bottom - top) / PAGE_HEIGHT, 5),
    }


def render_page(page_number, passage, body_font, title_font):
    image = Image.new("L", (PAGE_WIDTH, PAGE_HEIGHT), color=255)
    draw = ImageDraw.Draw(image)
    max_width = PAGE_WIDTH - 2 * MARGIN_X
    words_gt = []
    lines_gt = []
    y = MARGIN_TOP

    def draw_line(words, font, line_height):
        nonlocal y
        if y + line_height > PAGE_HEIGHT - MARGIN_BOTTOM:
            return False
        x = MARGIN_X
        space_width = font.getlength(" ")
        for word in words:
            draw.text((x, y), word, font=font, fill=0)
            # 以 ink bbox 记录真值框（贴合实际笔画，而非整行行高）
            bbox = font.getbbox(word)
            words_gt.append(
                {
                    "text": word,
                    "box": normalized_box(x + bbox[0], y + bbox[1], x + bbox[2], y + bbox[3]),
                }
            )
            x += font.getlength(word) + space_width
        lines_gt.append(
            {
                "text": " ".join(words),
                "box": normalized_box(MARGIN_X, y, min(x, PAGE_WIDTH - MARGIN_X), y + line_height),
            }
        )
        y += line_height
        return True

    for line in wrap_words(passage["title"].split(), title_font, max_width):
        if not draw_line(line, title_font, TITLE_LINE_HEIGHT):
            break
    y += PARAGRAPH_GAP

    for paragraph in passage["paragraphs"]:
        for line in wrap_words(paragraph.split(), body_font, max_width):
            if not draw_line(line, body_font, BODY_LINE_HEIGHT):
                break
        y += PARAGRAPH_GAP

    filename = f"page-{page_number:02d}.png"
    image.save(IMAGE_DIR / filename, optimize=True)
    return {
        "image": filename,
        "width": PAGE_WIDTH,
        "height": PAGE_HEIGHT,
        "lines": lines_gt,
        "words": words_gt,
    }


def is_generated_page(image_name):
    return image_name.startswith("page-") and image_name.endswith(".png")


def load_preserved_images(ground_truth_path):
    """读回既有 ground-truth 中非本脚本生成的真实照片条目，避免重跑时被覆盖。"""
    if not ground_truth_path.exists():
        return []
    try:
        with open(ground_truth_path, encoding="utf-8") as handle:
            existing = json.load(handle)
    except (OSError, ValueError) as error:
        print(f"warning: cannot read existing ground truth ({error}); starting fresh")
        return []
    return [item for item in existing.get("images", []) if not is_generated_page(item.get("image", ""))]


def unknown_annotation(box):
    """人工未核对的真值条目；评估器会跳过它，只用于保留版面位置。"""
    return {"text": UNKNOWN_TEXT, "box": box}


def main():
    IMAGE_DIR.mkdir(parents=True, exist_ok=True)
    body_font = load_font(BODY_SIZE)
    title_font = load_font(TITLE_SIZE)

    ground_truth_path = DATASET_DIR / "ground-truth.json"
    preserved = load_preserved_images(ground_truth_path)

    images = []
    for offset, passage in enumerate(PASSAGES):
        images.append(render_page(offset + 1, passage, body_font, title_font))

    images.extend(preserved)

    ground_truth = {
        "version": 1,
        "pageSize": {"width": PAGE_WIDTH, "height": PAGE_HEIGHT},
        "images": images,
    }
    with open(ground_truth_path, "w", encoding="utf-8") as handle:
        json.dump(ground_truth, handle, ensure_ascii=False, indent=2)

    total_words = sum(
        sum(1 for word in item["words"] if word["text"] != UNKNOWN_TEXT) for item in images
    )
    print(f"Generated {len(PASSAGES)} pages, {total_words} verified words -> {DATASET_DIR}")
    if preserved:
        names = ", ".join(item["image"] for item in preserved)
        print(f"Preserved {len(preserved)} real-photo entries: {names}")


if __name__ == "__main__":
    main()
