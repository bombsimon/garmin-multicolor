<!-- markdownlint-disable -->
<h1 align="center">
  <img src="assets/title.svg" alt="Multicolor" width="500">
</h1>

<p align="center">
  <a href="https://github.com/bombsimon/garmin-multicolor/actions/workflows/lint.yml">
    <img src="https://github.com/bombsimon/garmin-multicolor/actions/workflows/lint.yml/badge.svg" alt="Lint">
  </a>
</p>

<p align="center">
  <img src="assets/venu3.png" alt="Multicolor on a Venu 3" width="300">
</p>
<!-- markdownlint-enable -->

---

A watch face for people who think every colour is the right colour.

As seen in [Rust in the jungle: Monkey C tooling written in Rust][rafiki-talk],
now available on your wrist whether you asked for it or not.

## Features

- Time with an outline and drop shadow on a rainbow
- Day and date on a tilted banner, with appropriate enthusiasm
- Seconds hand while you're looking
- Heart rate that fades in and out
- Battery and steps towards your daily goal
- Always-on mode that only lights the outline of the time and moves it around to
  avoid burn-in

## Supported devices

All [Connect IQ devices][devices] with a round 454x454 screen, for now. More
resolutions may follow if the rainbow demands it.

## Development

```sh
uv run tools/generate_background.py   # after changing layout.json or palette.json
uv run tools/generate_fonts.py        # after changing font sizes or characters
monkeyc -f monkey.jungle -d venu445mm -o bin/multicolor.prg -y developer_key.der
monkeydo bin/multicolor.prg venu445mm
```

[rafiki-talk]: https://youtu.be/pVqplfNHhdo?t=105
[devices]: https://developer.garmin.com/connect-iq/compatible-devices/
