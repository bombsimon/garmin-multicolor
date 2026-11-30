# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow>=11"]
# ///
"""Render the static background layer of the watch face and its launcher icon.

Run with `uv run tools/generate_background.py`. Positions come from each
`resources-round-<size>x<size>/layout/layout.json` and colours from
`resources/palette/palette.json`, the same files the watch face reads. One
background is rendered per resolution folder.
"""

import json
import math
import re
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageDraw

type Color = tuple[int, int, int]


@dataclass(frozen=True)
class GradientStop:
    """A colour at a given angle of the conic gradient."""

    degrees_clockwise_from_top: float
    color: Color


class ConicGradient:
    """A colour sweep around a centre point, like the rainbow in the design."""

    def __init__(self, stops: list[GradientStop]) -> None:
        """Store the colour stops ordered by angle."""
        self.stops = sorted(stops, key=lambda stop: stop.degrees_clockwise_from_top)

    def color_at(self, degrees: float) -> Color:
        """Return the interpolated colour at an angle measured clockwise from 12 o'clock."""
        for lower, upper in zip(self.stops, self.stops[1:], strict=False):
            if (
                lower.degrees_clockwise_from_top
                <= degrees
                <= upper.degrees_clockwise_from_top
            ):
                span = (
                    upper.degrees_clockwise_from_top - lower.degrees_clockwise_from_top
                )
                progress = (degrees - lower.degrees_clockwise_from_top) / span

                red, green, blue = (
                    round(start + (end - start) * progress)
                    for start, end in zip(lower.color, upper.color, strict=True)
                )

                return (red, green, blue)

        return self.stops[-1].color

    def render(self, size: int) -> Image.Image:
        """Render the gradient around the centre of a square image."""
        image = Image.new("RGB", (size, size))
        pixels = image.load()
        assert pixels is not None
        center = (size - 1) / 2
        # Precompute one color per tenth of a degree, the per-pixel lookup is then cheap.
        lookup = [self.color_at(step / 10) for step in range(3601)]

        for y in range(size):
            for x in range(size):
                degrees = math.degrees(math.atan2(x - center, center - y)) % 360
                pixels[x, y] = lookup[round(degrees * 10)]

        return image


@dataclass(frozen=True)
class ScreenLayout:
    """The parts of a resolution's layout file the background depends on."""

    size: int
    banner_top_at_center: float
    banner_bottom_at_center: float
    banner_slope: float
    battery_box: tuple[int, int, int, int]
    steps_band_top: int
    steps_band_bottom: int

    @classmethod
    def from_resource_folder(cls, folder: Path) -> "ScreenLayout":
        """Load the layout of a `resources-round-<size>x<size>` folder."""
        match = re.fullmatch(r"resources-round-(\d+)x\1", folder.name)

        if match is None:
            raise ValueError(f"{folder.name} is not a round resource folder")

        layout = json.loads((folder / "layout" / "layout.json").read_text())
        banner = layout["banner"]
        battery = layout["battery"]
        steps = layout["steps"]

        return cls(
            size=int(match.group(1)),
            banner_top_at_center=banner["topAtCenter"],
            banner_bottom_at_center=banner["bottomAtCenter"],
            banner_slope=banner["slope"],
            battery_box=(
                battery["boxX"],
                battery["boxY"],
                battery["boxX"] + battery["boxWidth"],
                battery["boxY"] + battery["boxHeight"],
            ),
            steps_band_top=steps["bandTop"],
            steps_band_bottom=steps["bandBottom"],
        )

    @property
    def center(self) -> float:
        """Return the screen centre coordinate, the same on both axes."""
        return self.size / 2


@dataclass(frozen=True)
class Palette:
    """The background colours from the shared palette file."""

    rainbow: ConicGradient
    banner: Color
    battery_box: Color
    steps_band: Color

    @classmethod
    def from_file(cls, path: Path) -> "Palette":
        """Load the colours the background needs from the palette JSON."""
        palette = json.loads(path.read_text())

        return cls(
            rainbow=ConicGradient(
                [
                    GradientStop(degrees, cls.parse_hex(color))
                    for degrees, color in palette["rainbow"]
                ]
            ),
            banner=cls.parse_hex(palette["banner"]["fill"]),
            battery_box=cls.parse_hex(palette["battery"]["box"]),
            steps_band=cls.parse_hex(palette["steps"]["band"]),
        )

    @staticmethod
    def parse_hex(color: str) -> Color:
        """Convert a "#RRGGBB" string to an RGB tuple."""
        value = int(color.removeprefix("#"), 16)

        return ((value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF)


class BackgroundRenderer:
    """Draws the static parts of the watch face into a bitmap the size of the screen."""

    def __init__(self, layout: ScreenLayout, palette: Palette) -> None:
        """Render for the given resolution layout and colours."""
        self.layout = layout
        self.palette = palette

    def render(self) -> Image.Image:
        """Render the full background: rainbow, date banner, battery box and steps band."""
        layout = self.layout
        image = self.palette.rainbow.render(layout.size)
        draw = ImageDraw.Draw(image)
        draw.polygon(self._banner_corners(), fill=self.palette.banner)
        draw.rectangle(layout.battery_box, fill=self.palette.battery_box)
        draw.rectangle(
            (0, layout.steps_band_top, layout.size, layout.steps_band_bottom),
            fill=self.palette.steps_band,
        )

        return image

    def _banner_corners(self) -> list[tuple[float, float]]:
        """Return the banner polygon corners, extended to the image edges."""
        layout = self.layout

        def y_at(x: int, y_at_center: float) -> float:
            return y_at_center + (x - layout.center) * layout.banner_slope

        left, right = 0, layout.size

        return [
            (left, y_at(left, layout.banner_top_at_center)),
            (right, y_at(right, layout.banner_top_at_center)),
            (right, y_at(right, layout.banner_bottom_at_center)),
            (left, y_at(left, layout.banner_bottom_at_center)),
        ]


class LauncherIconRenderer:
    """Draws the background as a vector so it stays crisp at every launcher icon size.

    Every shape is cut to the watch circle up front, since the resource compiler
    may not support SVG clip paths.
    """

    WEDGE_COUNT = 120
    # Overlapping wedges hide the hairline seams anti-aliasing leaves between neighbours.
    WEDGE_OVERLAP_DEGREES = 0.6

    def __init__(self, layout: ScreenLayout, palette: Palette) -> None:
        """Set up the icon geometry and colours to match the background of the given layout."""
        self.layout = layout
        self.palette = palette
        self.size = layout.size
        self.center = layout.center
        self.radius = layout.center

    def render(self) -> str:
        """Return the launcher icon as SVG markup."""
        layout = self.layout
        elements = [self._wedge(index) for index in range(self.WEDGE_COUNT)]
        elements.append(
            self._band(
                layout.banner_top_at_center,
                layout.banner_bottom_at_center,
                layout.banner_slope,
                self.palette.banner,
            )
        )
        left, top, right, bottom = layout.battery_box
        elements.append(
            f'<rect x="{left}" y="{top}" width="{right - left}" height="{bottom - top}" '
            f'fill="{self._hex(self.palette.battery_box)}"/>'
        )
        elements.append(
            self._band(
                layout.steps_band_top,
                layout.steps_band_bottom,
                0,
                self.palette.steps_band,
            )
        )
        body = "\n  ".join(elements)

        return (
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.size}" height="{self.size}" '
            f'viewBox="0 0 {self.size} {self.size}">\n  {body}\n</svg>\n'
        )

    def _wedge(self, index: int) -> str:
        """Return one rainbow slice as an SVG pie sector path."""
        step = 360 / self.WEDGE_COUNT
        start_x, start_y = self._point_on_circle(
            index * step - self.WEDGE_OVERLAP_DEGREES
        )
        end_x, end_y = self._point_on_circle(
            (index + 1) * step + self.WEDGE_OVERLAP_DEGREES
        )
        color = self.palette.rainbow.color_at((index + 0.5) * step)

        return (
            f'<path d="M{self.center} {self.center}L{start_x:.2f} {start_y:.2f}'
            f'A{self.radius} {self.radius} 0 0 1 {end_x:.2f} {end_y:.2f}Z" fill="{self._hex(color)}"/>'
        )

    def _band(
        self, top_at_center: float, bottom_at_center: float, slope: float, color: Color
    ) -> str:
        """A strip between two parallel lines, with its ends following the circle edge."""
        top_left, top_right = self._line_circle_intersections(top_at_center, slope)
        bottom_left, bottom_right = self._line_circle_intersections(
            bottom_at_center, slope
        )
        arc = f"A{self.radius} {self.radius} 0 0 1"

        return (
            f'<path d="M{top_left[0]:.2f} {top_left[1]:.2f}L{top_right[0]:.2f} {top_right[1]:.2f}'
            f"{arc} {bottom_right[0]:.2f} {bottom_right[1]:.2f}"
            f"L{bottom_left[0]:.2f} {bottom_left[1]:.2f}"
            f'{arc} {top_left[0]:.2f} {top_left[1]:.2f}Z" fill="{self._hex(color)}"/>'
        )

    def _line_circle_intersections(
        self, y_at_center: float, slope: float
    ) -> tuple[tuple[float, float], tuple[float, float]]:
        """Return where a line crosses the watch circle, left point first."""
        # With u = x - center the line is y - center = offset + slope * u, solved against u² + (y - center)² = r².
        offset = y_at_center - self.center
        quadratic_a = 1 + slope**2
        quadratic_b = 2 * offset * slope
        quadratic_c = offset**2 - self.radius**2
        root = math.sqrt(quadratic_b**2 - 4 * quadratic_a * quadratic_c)
        points = [
            (self.center + u, self.center + offset + slope * u)
            for u in sorted(
                (
                    (-quadratic_b - root) / (2 * quadratic_a),
                    (-quadratic_b + root) / (2 * quadratic_a),
                )
            )
        ]

        return points[0], points[1]

    def _point_on_circle(
        self, degrees_clockwise_from_top: float
    ) -> tuple[float, float]:
        """Return the point on the watch circle at an angle clockwise from 12 o'clock."""
        radians = math.radians(degrees_clockwise_from_top)

        return (
            self.center + math.sin(radians) * self.radius,
            self.center - math.cos(radians) * self.radius,
        )

    @staticmethod
    def _hex(color: Color) -> str:
        """Format an RGB colour as an SVG hex colour."""
        red, green, blue = color

        return f"#{red:02x}{green:02x}{blue:02x}"


def main() -> None:
    """Write a background PNG per resolution folder and the shared launcher icon SVG."""
    project_root = Path(__file__).resolve().parent.parent
    palette = Palette.from_file(project_root / "resources" / "palette" / "palette.json")
    layouts = [
        ScreenLayout.from_resource_folder(layout_file.parent.parent)
        for layout_file in sorted(
            project_root.glob("resources-round-*/layout/layout.json")
        )
    ]

    for layout in layouts:
        background_output = (
            project_root
            / f"resources-round-{layout.size}x{layout.size}"
            / "drawables"
            / "background.png"
        )
        BackgroundRenderer(layout, palette).render().save(background_output)
        print(f"Wrote {background_output}")

    # One icon serves every device, so draw it from the most detailed layout.
    largest_layout = max(layouts, key=lambda layout: layout.size)
    icon_output = project_root / "resources" / "drawables" / "launcher_icon.svg"
    icon_output.write_text(LauncherIconRenderer(largest_layout, palette).render())
    print(f"Wrote {icon_output}")


if __name__ == "__main__":
    main()
