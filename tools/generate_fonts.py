# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow>=11"]
# ///
"""Render the bitmap fonts of the watch face for every resolution.

Run with `uv run tools/generate_fonts.py`. Sizes are tuned for 454x454 and
scaled to each `resources-round-<size>x<size>` folder. Every folder gets a
BMFont `.fnt` and `.png` per font plus the `fonts.xml` that declares them.
"""

import math
import re
from dataclasses import dataclass, field
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

REFERENCE_SCREEN_SIZE = 454
# Keeps neighbouring glyphs from bleeding into each other when the atlas is sampled.
GLYPH_SPACING = 1
FONTS_XML_HEADER = (
    '<fonts xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
    'xsi:noNamespaceSchemaLocation="https://developer.garmin.com/downloads/connect-iq/resources.xsd">'
)


@dataclass(frozen=True)
class BorrowedGlyph:
    """A character taken from another typeface, such as an icon the main typeface lacks."""

    typeface: str
    codepoint: str
    size: int
    # Space between the glyph and whatever follows it.
    gap: int


@dataclass(frozen=True)
class FontSpec:
    """One bitmap font as it should look on a 454x454 screen."""

    resource_id: str
    file_stem: str
    typeface: str
    size: int
    characters: str
    stroke: int = 0
    # Glyph advances and line metrics are taken from this font instead, so the two line up.
    metrics_from: str | None = None
    # Glyphs from other typefaces, keyed by the character that draws them.
    borrowed_glyphs: dict[str, BorrowedGlyph] = field(default_factory=dict)
    comment: str | None = None

    @property
    def all_characters(self) -> str:
        """Return every character in the font, typeface glyphs first."""
        return self.characters + "".join(self.borrowed_glyphs)


FONT_SPECS = [
    FontSpec(
        resource_id="Time",
        file_stem="comic_relief_time",
        typeface="ComicRelief-Regular.ttf",
        size=110,
        characters="0123456789:",
    ),
    FontSpec(
        resource_id="TimeOutline",
        file_stem="comic_relief_time_outline",
        typeface="ComicRelief-Regular.ttf",
        size=110,
        characters="0123456789:",
        stroke=4,
        metrics_from="Time",
        comment="Same metrics as Time with a stroke, drawn underneath it as the outline and shadow.",
    ),
    FontSpec(
        resource_id="Date",
        file_stem="comic_relief_date",
        typeface="ComicRelief-Regular.ttf",
        size=36,
        characters="ADEFHIMNORSTUW0123456789! ",
        stroke=1,
    ),
    FontSpec(
        resource_id="HeartRate",
        file_stem="comic_relief_heart_rate",
        typeface="ComicRelief-Regular.ttf",
        size=34,
        characters="0123456789-",
        borrowed_glyphs={
            # The solid heart icon from Font Awesome Free.
            "#": BorrowedGlyph(
                typeface="FontAwesome7Free-Solid-900.otf",
                codepoint="\uf004",
                size=29,
                gap=4,
            ),
        },
        comment="The heart icon is drawn with the # character.",
    ),
    FontSpec(
        resource_id="BatterySteps",
        file_stem="courier_prime_battery_steps",
        typeface="CourierPrime-Regular.ttf",
        size=24,
        characters="ABEPST0123456789%,/ ",
    ),
]


@dataclass(frozen=True)
class LineMetrics:
    """The vertical metrics shared by every glyph of a font."""

    line_height: int
    base: int


@dataclass(frozen=True)
class Glyph:
    """A rendered character with its placement relative to the pen position."""

    character: str
    image: Image.Image
    x_offset: int
    y_offset: int
    x_advance: int


@dataclass(frozen=True)
class PlacedGlyph:
    """A glyph and where it ended up in the atlas."""

    glyph: Glyph
    x: int
    y: int


class GlyphRenderer:
    """Renders characters of a typeface at one pixel size and stroke."""

    # Advances are measured at this multiple of the size, to get them without hinting rounding.
    ADVANCE_PRECISION = 64

    def __init__(self, typeface: Path, size: int, stroke: int) -> None:
        """Load the typeface at the given pixel size."""
        self.typeface = typeface
        self.size = size
        self.stroke = stroke
        self.font = ImageFont.truetype(typeface, size)

    def line_metrics(self) -> LineMetrics:
        """Return the line height and baseline of the unstroked font."""
        ascent, descent = self.font.getmetrics()

        return LineMetrics(line_height=ascent + descent, base=ascent)

    def advance(self, character: str) -> int:
        """Return how far the pen moves after the character, rounded up like snowb does."""
        precise_font = ImageFont.truetype(
            self.typeface, self.size * self.ADVANCE_PRECISION
        )

        return math.ceil(precise_font.getlength(character) / self.ADVANCE_PRECISION)

    def adopt(self, character: str, glyph: Glyph, gap: int) -> Glyph:
        """Stand a glyph rendered by another typeface on this font's baseline."""
        return Glyph(
            character=character,
            image=glyph.image,
            x_offset=0,
            y_offset=self.line_metrics().base - glyph.image.height,
            x_advance=glyph.image.width + gap,
        )

    def render(self, character: str, advance: int) -> Glyph:
        """Render a character white on black, cropped to its ink."""
        metrics = self.line_metrics()
        padding = self.stroke + self.size // 4
        canvas = Image.new(
            "L",
            (advance + 2 * padding, metrics.line_height + 2 * padding),
        )
        ImageDraw.Draw(canvas).text(
            (padding, padding),
            character,
            font=self.font,
            fill=255,
            anchor="la",
            stroke_width=self.stroke,
            stroke_fill=255,
        )
        ink = canvas.getbbox()

        if ink is None:
            return Glyph(character, Image.new("L", (0, 0)), 0, 0, advance)

        left, top, _, _ = ink

        return Glyph(
            character=character,
            image=canvas.crop(ink),
            x_offset=left - padding,
            y_offset=top - padding,
            x_advance=advance,
        )


class AtlasPacker:
    """Packs glyphs into rows of a roughly square texture."""

    def pack(self, glyphs: list[Glyph]) -> tuple[list[PlacedGlyph], int, int]:
        """Return the glyph positions and the atlas width and height."""
        area = sum(
            (glyph.image.width + GLYPH_SPACING) * (glyph.image.height + GLYPH_SPACING)
            for glyph in glyphs
        )
        widest = max(glyph.image.width for glyph in glyphs)
        row_limit = max(widest, math.ceil(math.sqrt(area) * 1.1))
        placed = []
        x, y, row_height, atlas_width = 0, 0, 0, 0

        for glyph in sorted(glyphs, key=lambda glyph: -glyph.image.height):
            if x + glyph.image.width > row_limit:
                x, y, row_height = 0, y + row_height + GLYPH_SPACING, 0

            placed.append(PlacedGlyph(glyph, x, y))
            atlas_width = max(atlas_width, x + glyph.image.width)
            row_height = max(row_height, glyph.image.height)
            x += glyph.image.width + GLYPH_SPACING

        return placed, max(atlas_width, 1), max(y + row_height, 1)


class BitmapFontWriter:
    """Writes a font as an AngelCode BMFont text file and its PNG page."""

    def __init__(self, spec: FontSpec, scaled_size: int, scaled_stroke: int) -> None:
        """Describe the font being written for the header."""
        self.spec = spec
        self.scaled_size = scaled_size
        self.scaled_stroke = scaled_stroke

    def write(
        self, folder: Path, glyphs: list[Glyph], metrics: LineMetrics, face: str
    ) -> None:
        """Write the `.fnt` and `.png` into a fonts folder."""
        placed, width, height = AtlasPacker().pack(glyphs)
        # The compiler reads coverage from brightness rather than alpha, so the page is opaque.
        atlas = Image.new("L", (width, height))

        for item in placed:
            atlas.paste(item.glyph.image, (item.x, item.y))

        page_name = f"{self.spec.file_stem}.png"
        opaque = Image.new("L", (width, height), 255)
        Image.merge("RGBA", (atlas, atlas, atlas, opaque)).save(folder / page_name)
        lines = [
            (
                f'info face="{face}" size={self.scaled_size} bold=0 italic=0 charset="" '
                "unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 "
                f"spacing={GLYPH_SPACING},{GLYPH_SPACING} outline={self.scaled_stroke}"
            ),
            (
                f"common lineHeight={metrics.line_height} base={metrics.base} "
                f"scaleW={width} scaleH={height} pages=1 packed=0 "
                "alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4"
            ),
            f'page id=0 file="{page_name}"',
            f"chars count={len(placed)}",
        ]
        lines.extend(
            f"char id={ord(item.glyph.character)} x={item.x} y={item.y} "
            f"width={item.glyph.image.width} height={item.glyph.image.height} "
            f"xoffset={item.glyph.x_offset} yoffset={item.glyph.y_offset} "
            f"xadvance={item.glyph.x_advance} page=0 chnl=15"
            for item in sorted(placed, key=lambda item: ord(item.glyph.character))
        )
        (folder / f"{self.spec.file_stem}.fnt").write_text("\n".join(lines) + "\n")


class ResolutionFonts:
    """Generates every font for one resolution folder."""

    def __init__(self, folder: Path, typeface_folder: Path) -> None:
        """Work out the scale of the folder relative to the reference screen."""
        match = re.fullmatch(r"resources-round-(\d+)x\1", folder.name)

        if match is None:
            raise ValueError(f"{folder.name} is not a round resource folder")

        self.folder = folder
        self.typeface_folder = typeface_folder
        self.scale = int(match.group(1)) / REFERENCE_SCREEN_SIZE

    @staticmethod
    def scale_stroke(stroke: int, scale: float) -> int:
        """Scale a stroke but never drop it entirely, a missing outline changes the look."""
        return 0 if stroke == 0 else max(1, round(stroke * scale))

    def generate(self) -> None:
        """Write all fonts and the `fonts.xml` declaring them."""
        fonts_folder = self.folder / "fonts"
        fonts_folder.mkdir(exist_ok=True)
        renderers = {spec.resource_id: self._renderer(spec) for spec in FONT_SPECS}

        for spec in FONT_SPECS:
            renderer = renderers[spec.resource_id]
            metrics_renderer = renderers[spec.metrics_from or spec.resource_id]
            glyphs = [
                renderer.render(character, metrics_renderer.advance(character))
                for character in spec.characters
            ]
            glyphs.extend(
                self._render_borrowed(character, borrowed, renderer)
                for character, borrowed in spec.borrowed_glyphs.items()
            )
            face = " ".join(part for part in renderer.font.getname() if part)
            BitmapFontWriter(spec, renderer.size, renderer.stroke).write(
                fonts_folder, glyphs, metrics_renderer.line_metrics(), face
            )

        (fonts_folder / "fonts.xml").write_text(self._fonts_xml())
        print(f"Wrote fonts for {self.folder.name}")

    def _render_borrowed(
        self, character: str, borrowed: BorrowedGlyph, renderer: GlyphRenderer
    ) -> Glyph:
        borrowed_renderer = GlyphRenderer(
            self.typeface_folder / borrowed.typeface,
            round(borrowed.size * self.scale),
            0,
        )
        glyph = borrowed_renderer.render(
            borrowed.codepoint, borrowed_renderer.advance(borrowed.codepoint)
        )

        return renderer.adopt(
            character, glyph, max(1, round(borrowed.gap * self.scale))
        )

    def _renderer(self, spec: FontSpec) -> GlyphRenderer:
        return GlyphRenderer(
            self.typeface_folder / spec.typeface,
            round(spec.size * self.scale),
            self.scale_stroke(spec.stroke, self.scale),
        )

    @staticmethod
    def _fonts_xml() -> str:
        lines = [
            FONTS_XML_HEADER,
            (
                "    <!-- Generated by tools/generate_fonts.py. Glyphs are white on opaque black, "
                "the compiler reads coverage from brightness rather than alpha. -->"
            ),
        ]

        for spec in FONT_SPECS:
            if spec.comment is not None:
                lines.append(f"    <!-- {spec.comment} -->")

            lines.append(
                f'    <font id="{spec.resource_id}" filename="{spec.file_stem}.fnt" '
                f'filter="{spec.all_characters}" antialias="true" />'
            )

        lines.append("</fonts>")

        return "\n".join(lines) + "\n"


def main() -> None:
    """Generate fonts for every round resolution folder."""
    project_root = Path(__file__).resolve().parent.parent
    typeface_folder = Path(__file__).resolve().parent / "fonts"

    for folder in sorted(project_root.glob("resources-round-*")):
        ResolutionFonts(folder, typeface_folder).generate()


if __name__ == "__main__":
    main()
