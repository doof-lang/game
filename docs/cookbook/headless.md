# Run Headless: Tests, Screenshots And Automation

A headless app has no window. Frames render on the GPU into an offscreen
texture, time is simulated, and input is injected. The game code is the same
code that runs in a window, so tests, scripts and agents can step it, drive it
and look at what it drew.

Headless apps currently run on macOS. Other platforms report an error from
`run()`, `step()` and `capture()`.

## Run An Unchanged Game Headless

Environment variables switch any `std/game` app to headless mode without code
changes:

```bash
DOOF_GAME_CAPTURE=/tmp/frame.png DOOF_GAME_FRAMES=120 DOOF_GAME_SIZE=800x500 doof run game/samples/shadows
```

| Variable | Effect |
| --- | --- |
| `DOOF_GAME_HEADLESS=1` | Use `GameWindowMode.Headless`. |
| `DOOF_GAME_CAPTURE=path` | Save the last frame as a PNG when `run()` ends (implies headless). |
| `DOOF_GAME_FRAMES=n` | Stop `run()` after `n` frames (default 600). |
| `DOOF_GAME_SIZE=WxH` | Frame size in points. |
| `DOOF_GAME_SCALE=n` | Pixels per point (whole number). |

`run()` returns when the app calls `stop()` or after the frame limit.

## Create A Headless App In Code

```doof
app := initGameApp{
  title: "Test",
  options: GameAppOptions {
    windowMode: GameWindowMode.Headless,
    windowWidth: 320,
    windowHeight: 200,
    headless: HeadlessOptions { scale: 2.0, frameSeconds: 1.0 / 60.0 },
  },
}
```

Register `onEvent`/`onRender` handlers as usual, then drive frames yourself:

| Method | Description |
| --- | --- |
| `step(frames = 1)` | Run frames: apply due input, drain ready `std/event` work, advance the clock, render. |
| `stepUntil(done, maxFrames = 600)` | Step until `done()` is true; returns whether it became true. |
| `run()` | Step until `stop()` or `headless.maxFrames`, then save `headless.capturePath`. |
| `frameCount()` | Frames stepped so far. |
| `seconds()` | Simulated seconds: frames times `frameSeconds`. |
| `capture()` | The last frame as premultiplied RGBA `PixelBytes`, top row first. |
| `saveCapture(path)` | Save the last frame as a PNG. |

Every frame advances the clock by exactly `frameSeconds`, so `app.clock()`,
`app.seconds()` and `Scene` updates are deterministic. `std/event` timers
still run on wall-clock time; drive game timing from the frame clock when a
test needs it to be repeatable.

In `GameRenderMode.Requested` the first frame renders, and later frames only
render after `requestRender()`.

## Inject Input

Injected input is applied at the start of a later frame. It updates
`app.input` exactly as the platform does and is then delivered to `onEvent`,
input buttons, screen pointers and gestures. `afterFrames` delays it,
counted from the next frame stepped.

```doof
app.tapKey{ key: Key.Space, holdFrames: 3 }
app.click(120.0, 80.0)
app.drag{ from: Point(10.0, 10.0), to: Point(200.0, 10.0), frames: 20 }
app.scroll(100.0, 100.0, 0.0, -3.0)
app.setControllerAxis(ControllerSlot.One, ControllerAxis.LeftX, 1.0)
app.inject{ event: GameEvent.resized(640, 400), afterFrames: 5 }
app.step(30)!
```

| Method | Description |
| --- | --- |
| `inject(event, afterFrames)` | Any event, built with `GameEvent.keyDown`, `mouseMove`, `scroll`, `pan`, `magnify`, `doubleTap`, `resized`, `closeRequested`, `controllerConnected`, ... |
| `pressKey` / `releaseKey` / `tapKey` | Keyboard. |
| `moveMouse` / `pressMouse` / `releaseMouse` / `click` / `drag` | Pointer, in points. `moveMouse` reports the delta from the last position. |
| `scroll` | Scroll wheel or trackpad scroll. |
| `connectController` / `disconnectController` | Controller connection events. |
| `setControllerButton` / `setControllerAxis` | Polled controller state. |

## Check What Was Drawn

```doof
app.step()!
frame := app.capture()!
i := (y * frame.width + x) * 4
red := frame.bytes[i]
```

`Image.fromPixelBytes(frame)` converts a capture for comparison or saving with
`std/image`. Canvas click targets can be tested without pixels at all: inject
a click and assert the action ran.

## Render Into Textures

Render textures are ordinary textures that passes can also draw into. They
work in windowed apps as well, for post-processing, minimaps, cached layers,
thumbnails and screenshots.

```doof
target := app.createRenderTexture(320.0, 180.0)!   // points; scale defaults to the surface's

renderer.pass(
  RenderPassDescriptor {
    target: RenderTarget.into(target),
    camera: Camera.screen(),               // spans the texture, not the window
    clear: Clear.colorDepth(Color.black(), 1.0),
    depth: Depth.readWrite(),               // a matching depth buffer is attached
  },
  (pass): none => drawScene(pass),
)
// A later pass in the same frame can sample `target` like any texture.
```

- `app.snapshot(texture)` reads a render texture back as `PixelBytes`. It
  includes only finished frames: call it after the `onRender` that drew it.
- `app.renderOffscreen((renderer) => ...)` draws a frame outside the display
  loop (at load time, or between `step` calls) and waits for the GPU, so the
  texture can be snapshotted straight away. In a windowed app its passes must
  target render textures.
- Inside a texture pass, `pass.surface()` reports the texture's size, so
  `Camera.screen()`, perspective aspect and draw helpers use the target's size.
  The same applies to `renderer.depthPass`, which uses the depth texture's size.

## Write A Test

```doof
export function testStartButtonStartsTheGame(): none {
  app := initGameApp{ title: "t", options: GameAppOptions { windowMode: GameWindowMode.Headless } }
  game := MyGame(app)
  app.step()!
  app.click(640.0, 400.0)
  app.step(3)!
  Assert.isTrue(game.started)
}
```

See `game/tests/headless.test.do` for pixel, input and clock checks.
