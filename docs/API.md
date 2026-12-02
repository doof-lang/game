# std/game Guide And API Reference

`std/game` provides native game and app hosts for Windows and macOS, with
support for Doof's `ios-app` target. It owns the native app loop, surface lifetime,
frame callbacks, input state, rendering passes, basic meshes, textures, bitmap
text, retained UI controls, controller input, screen gestures, and reusable
sound playback.

The public API is exported from [`index.do`](../index.do). Complete programs
are available in [`samples/`](../samples/).

Run the module tests with:

```bash
doof test game
```

## Quick Start

Create the app, build resources for `app.surface`, register callbacks, and call
`run()`.

```doof
import {
  Blend,
  Camera,
  Clear,
  Color,
  Depth,
  GameEventKind,
  GameSurface,
  Key,
  Point3,
  RenderPassDescriptor,
  SimpleMesh,
  SimpleMeshBuilder,
  drawSimpleMesh,
  initGameApp,
} from "std/game"

function createMesh(surface: GameSurface): SimpleMesh {
  builder := SimpleMeshBuilder()
  builder.quad{
    a: Point3(80.0, 80.0, 0.0),
    b: Point3(300.0, 80.0, 0.0),
    c: Point3(300.0, 220.0, 0.0),
    d: Point3(80.0, 220.0, 0.0),
    color: Color(0.9, 0.2, 0.1),
  }
  return builder.build(surface)
}

function main(): int {
  app := initGameApp{ title: "Doof Game" }
  mesh := createMesh(app.surface)

  app.key(Key.Escape).onPressed((): none => app.stop())

  app.onEvent((event): none => {
    if event.kind() == GameEventKind.CloseRequested {
      app.stop()
    }
  })

  app.onRender((renderer): none => {
    renderer.pass(
      RenderPassDescriptor {
        camera: Camera.screen(),
        clear: Clear.colorDepth(Color(0.02, 0.03, 0.04), 1.0),
        depth: Depth.readWrite(),
        blend: Blend.opaque(),
      },
      (pass): none => drawSimpleMesh(pass, mesh),
    )
  })

  result := app.run()
  case result {
    s: Success -> return 0,
    f: Failure -> {
      println(f.error)
      return 1
    },
  }
}
```

## Mental Model

- The `GameApp` owns the native app loop and a current `GameSurface`.
- Resources that depend on the graphics device, such as textures, meshes, fonts,
  shader buffers, and shader pipelines, are created for a `GameSurface`.
- `onRender` receives a `Renderer`. Use it to begin one or more render passes.
- Built-in draw helpers use the active pass camera and blend/depth state.
- Event callbacks deliver app-level events. Binary input edges are modeled with
  `InputButton`, and current state is queried through `app.input`.
- `GameRenderMode.Continuous` redraws each display tick. `Requested` redraws
  after `app.requestRender()`.

## Samples

| Sample | Shows |
| --- | --- |
| [`samples/minimal`](../samples/minimal) | App startup and a screen-space mesh |
| [`samples/cube`](../samples/cube) | A timer-driven 3D cube |
| [`samples/text`](../samples/text) | Intrinsic and custom bitmap fonts |
| [`samples/ui`](../samples/ui) | Retained UI panels, labels, and buttons |
| [`samples/sound`](../samples/sound) | Generated sound effects and playback options |
| [`samples/controller`](../samples/controller) | Gamepad connection, buttons, sticks, and triggers |
| [`samples/cards`](../samples/cards) | Texture atlases and instanced model batches |
| [`samples/skymap`](../samples/skymap) | Sky maps, spheres, OBJ meshes, and camera steering |
| [`samples/asteroids-shader`](../samples/asteroids-shader) | Custom Metal and HLSL shaders and instanced buffers |
| [`samples/custom-shader-web`](../samples/custom-shader-web) | A consumer-supplied GLSL ES shader on WebGL 2/Wasm |
| [`samples/jigsaw`](../samples/jigsaw) | A larger app with UI, input, rendering, and storage |

## App Host

### `initGameApp`

```doof
app := initGameApp{ title: "Game" }
tools := initGameApp{ title: "Tools", renderMode: GameRenderMode.Requested }
windowed := initGameApp{
  title: "Board Game",
  renderMode: GameRenderMode.Requested,
  options: GameAppOptions {
    windowMode: GameWindowMode.Windowed,
    windowWidth: 1280,
    windowHeight: 900,
  },
}
```

Creates a `GameApp`. The default render mode is
`GameRenderMode.Continuous`. In requested mode, call `app.requestRender()` after
state changes. The macOS host defaults to full-screen. Use
`GameWindowMode.Windowed` with `windowWidth` and `windowHeight` to create a
normal resizable window.

On macOS, `run()` installs the standard menu bar unless the program has already
set one: the app menu (About, Hide, Hide Others, Show All, Quit ⌘Q) and a Window
menu (Minimize, Zoom, Enter Full Screen, Bring All to Front). The menu is named
after the bundle's display name, falling back to the app title. Quit ends the
game the way the window's close button does: a `CloseRequested` event, then
`run()` returns normally. A program that wants its own menu sets it before
calling `run()`.

### `GameApp`

| Member | Description |
| --- | --- |
| `title: string` | Native app title. |
| `renderMode: GameRenderMode` | Continuous or requested rendering. |
| `options: GameAppOptions` | Host options such as macOS window mode and requested window size. |
| `input: InputState` | Current queryable input state. Updated before event and render callbacks. |
| `surface: GameSurface` | Current Metal-backed surface. Updated before render callbacks. |

| Method | Return | Description |
| --- | --- | --- |
| `onEvent(handler)` | `GameApp` | Register app-level event callback. Key and mouse button edges are routed to input helpers instead. |
| `onRender(handler)` | `GameApp` | Register render callback. |
| `run()` | `Result<none, string>` | Enter the native app loop. |
| `stop()` | `none` | Request app shutdown. |
| `requestRender()` | `none` | Schedule a render in requested mode. |
| `fps()` | `double` | Recent completed render callback rate. |
| `clock()` | `FrameClock` | Frame time, advanced just before each render callback. See [Time And Pacing](#time-and-pacing). |
| `seconds()` | `double` | Seconds since the app was created, read from the system clock when called. |
| `key(key)` | `InputButton` | Create a binary input helper for a keyboard key. |
| `mouseButton(button)` | `InputButton` | Create a binary input helper for a mouse button. |
| `controllerButton(slot, button)` | `InputButton` | Create a binary input helper for a controller button. |
| `controllerAxis(slot, axis)` | `InputAxis` | Create an analog axis reader. |
| `controllerStick(slot, stick)` | `InputStick` | Create a two-axis stick reader. |
| `screenPointer()` | `ScreenPointer` | Create a primary screen pointer helper. |
| `gestures()` | `ScreenGestures` | Create a screen gesture dispatcher. |
| `loadTexture(path)` | `Result<Texture, string>` | Decode and upload an image file. |
| `loadTextureResource(path)` | `Result<Texture, string>` | Decode and upload an image from package resources. |
| `createTexture(image)` | `Result<Texture, string>` | Upload a `std/image` image. |
| `createTextureFromPixels(pixels)` | `Result<Texture, string>` | Upload `PixelBytes` directly. |
| `loadBitmapFont(path)` | `Result<BitmapFont, string>` | Load AngelCode BMFont text metrics and its texture page. |
| `loadBitmapFontResource(path)` | `Result<BitmapFont, string>` | Load AngelCode BMFont text metrics and its texture page from package resources. |
| `loadIntrinsicFont()` | `Result<BitmapFont, string>` | Load the small embedded bitmap font. |
| `loadSound(path)` | `Result<Sound, string>` | Load platform-supported audio. |
| `loadSoundResource(path)` | `Result<Sound, string>` | Load platform-supported audio from package resources. |
| `beginPanGesture(x, y)` | `none` | Begin an app-declared pan gesture. |
| `updatePanGesture(x, y)` | `none` | Emit pan deltas from an app-declared pan gesture. |
| `endPanGesture()` | `none` | End a pan gesture, possibly starting inertia. |
| `cancelPanGesture()` | `none` | Cancel the active app-declared pan gesture. |
| `cancelPanInertia()` | `none` | Stop inertial pan events. |

### Time And Pacing

Animate and pace a game in seconds, not frames. Something counted in frames
runs twice as fast on a 120 Hz display and slows down when frames drop.

`app.clock()` is a `FrameClock` that the app advances just before each
`onRender`:

| Method | Return | Description |
| --- | --- | --- |
| `seconds()` | `double` | Game time since the first frame. |
| `delta()` | `double` | Seconds since the previous frame, at most `maxDelta` (default 0.25). |
| `frames()` | `int` | Frames rendered so far. |
| `ticks(rate = 60.0)` | `int` | Game time in steps of `1 / rate` seconds: a 60 Hz frame counter that keeps that pace at any refresh rate. |
| `ease(fraction, rate = 60.0)` | `double` | For motion that moves `fraction` of the remaining way every `1 / rate` seconds: the share to move this frame. `x += (target - x) * clock.ease(0.2)` looks the same at any refresh rate. |

No single frame adds more than `maxDelta`, so a stall or a sleeping laptop
pauses the game instead of skipping it ahead. Event handlers run between
frames: use `app.seconds()` there for the current time.

A `Pacer` fires every `interval` seconds, for example a bot taking its turns
at a readable speed. `step(delta)` returns true at most once per call.
Overshoot carries into the next wait, so the average rate is exact at any
refresh rate. After a frame long enough to fall a whole interval behind, it
fires once and then waits a whole interval, so it never catches up in a
burst. `restart()` waits a whole interval before firing again, and
`interval` can be changed at any time.

```doof
clock := app.clock()
bot := Pacer { interval: 0.3 }
app.onRender((renderer): none => {
  if botsTurn && bot.step(clock.delta()) {
    takeBotStep()
  }
  glow := 0.5 + 0.5 * sin(clock.seconds() * 6.0)
  // ...draw
})
```

`onEvent` receives close, resize, scroll, pan, magnify, double tap, and
controller connection events. It does not deliver key down/up or mouse
down/up events; use `InputButton`, `ScreenPointer`, and `ScreenGestures` for
those interactions.

### `GameSurface`

| Method | Return | Description |
| --- | --- | --- |
| `width()` / `height()` | `double` | Logical size. This matches `Camera.screen()`, text, UI, pointer, and touch coordinates. |
| `pixelWidth()` / `pixelHeight()` | `int` | Physical drawable size. |
| `scale()` | `double` | Native backing scale. |
| `metalDeviceHandle()` | `long` | Metal device pointer for native interop. |
| `metalCommandQueueHandle()` | `long` | Metal command queue pointer. |
| `metalLayerHandle()` | `long` | Metal layer pointer. |

## Events And Input

### Event Types

`GameEventKind` members are `CloseRequested`, `Resized`, `KeyDown`, `KeyUp`,
`MouseDown`, `MouseUp`, `MouseMove`, `Scroll`, `DoubleTap`, `Magnify`, `Pan`,
`ControllerConnected`, and `ControllerDisconnected`.

`GameRenderMode` members are `Continuous` and `Requested`.

`Key` includes letters `A` through `Z`, digits `Digit0` through `Digit9`,
arrows, `Escape`, `Enter`, `Space`, `Backspace`, `Tab`, `Shift`, `Control`,
`Option`, `Command`, and `F1` through `F12`.

`MouseButton` members are `Left`, `Right`, `Middle`, and `Other`.

Controller enums:

- `ControllerSlot`: `One`, `Two`, `Three`, `Four`
- `ControllerButton`: `South`, `East`, `West`, `North`, shoulders, triggers,
  menu/options, stick buttons, and D-pad directions
- `ControllerAxis`: `LeftX`, `LeftY`, `RightX`, `RightY`, `LeftTrigger`,
  `RightTrigger`
- `ControllerStick`: `Left`, `Right`, `DPad`

### `GameEvent`

| Method | Return | Description |
| --- | --- | --- |
| `kind()` | `GameEventKind` | Event kind. |
| `controller()` | `ControllerEvent` | Controller event details. |
| `key()` | `Key` | Key for key events. |
| `mouseButton()` | `MouseButton` | Button for mouse button events. |
| `x()` / `y()` | `double` | Screen-space event position. |
| `deltaX()` / `deltaY()` | `double` | Generic movement delta. |
| `panDeltaX()` / `panDeltaY()` | `double` | Pan delta. |
| `scrollDeltaX()` / `scrollDeltaY()` | `double` | Wheel delta in lines; positive moves content down (see [Scrolling Lists By Rows](#scrolling-lists-by-rows)). |
| `magnificationDelta()` | `double` | Relative pinch/zoom delta. |
| `pixelWidth()` / `pixelHeight()` | `int` | Size on resize events. |

`ControllerEvent` exposes `slot()`, `connected()`, and `name()`.

### `InputState`

| Method | Return | Description |
| --- | --- | --- |
| `isKeyDown(key)` | `bool` | Current key state. |
| `isMouseButtonDown(button)` | `bool` | Current mouse button state. |
| `mouseX()` / `mouseY()` | `double` | Current pointer position. |
| `mouseDeltaX()` / `mouseDeltaY()` | `double` | Frame-relative mouse movement. |
| `panDeltaX()` / `panDeltaY()` | `double` | Frame-relative pan movement. |
| `scrollDeltaX()` / `scrollDeltaY()` | `double` | Frame-relative scroll movement. |
| `magnificationDelta()` | `double` | Frame-relative magnify value. |
| `controllers()` | `ControllerQuery` | Query controller availability and names. |
| `isControllerConnected(slot)` | `bool` | Current controller connection state. |
| `isControllerButtonDown(slot, button)` | `bool` | Current controller button state. |
| `controllerAxis(slot, axis)` | `double` | Current analog axis value. |

`ControllerQuery` exposes `connected(slot)` and `name(slot)`.

### `InputButton`

```doof
jump := InputButton.any([
  app.key(Key.Space),
  app.controllerButton(.One, .South),
])

jump.onPressed((): none => println("jump"))
if jump.pressed() {
  // held this frame
}
```

| Method | Return | Description |
| --- | --- | --- |
| `InputButton.source(reader)` | `InputButton` | Create a button from a boolean reader. |
| `InputButton.any(buttons)` | `InputButton` | Pressed while any source button is pressed. |
| `pressed()` / `released()` | `bool` | Current held/up state. |
| `onPressed(handler)` | `InputButton` | Register rising-edge handler. |
| `onReleased(handler)` | `InputButton` | Register falling-edge handler. |

### `InputAxis` And `InputStick`

`InputAxis` exposes `value()`, `withDeadzone(deadzone)`, `inverted()`, and
`clamped(min, max)`.

`InputStick` exposes `x()`, `y()`, `length()`, `withDeadzone(deadzone)`, and
`invertedY()`.

### `ScreenPointer`

The primary screen pointer is backed by the primary mouse button on macOS and
single-touch translation on iOS.

| Method | Return | Description |
| --- | --- | --- |
| `x()` / `y()` | `double` | Screen-space pointer position. |
| `pressed()` / `released()` | `bool` | Current primary pointer state. |
| `onPressed(handler)` | `ScreenPointer` | Register pointer-down handler. |
| `onReleased(handler)` | `ScreenPointer` | Register pointer-up handler. |
| `onMoved(handler)` | `ScreenPointer` | Register move handler. |

### `ScreenGestures`

```doof
gestures := app.gestures()
gestures.onPan((g): none => panCamera(g.deltaX, g.deltaY))
gestures.onScroll((g): none => zoomAt(g.point, g.deltaY))
gestures.onMagnify((g): none => pinchZoom(g.point, g.magnificationDelta))
gestures.onDoubleTap((g): none => toggleZoomAt(g.point))
```

`ScreenGesture` has `point`, `deltaX`, `deltaY`, and `magnificationDelta`.
`ScreenGestures` exposes `onPan`, `onScroll`, `onMagnify`, and `onDoubleTap`.

### Scrolling Lists By Rows

Scroll deltas follow the macOS and Windows convention on every platform: a
positive `deltaY` means the content should move down, revealing what is above
it. The system has already applied the user's natural-scrolling setting. A
mouse wheel arrives through `onScroll` in lines (about one per notch). On macOS
a trackpad or Magic Mouse swipe arrives through `onPan` in points, followed by
momentum.

`ScrollStepper` turns both into whole rows of a list. `wheel(deltaY, now)`
takes `onScroll` deltas and `swipe(deltaY, now)` takes `onPan` deltas. Both
return the rows to move toward the end of the list, so add the result to the
number of rows hidden above the view. The first event after a pause of more
than `gap` moves one row at once. The rest of the gesture moves one row per
`linesPerRow` (default 1) or `pointsPerRow` (default 28). `now` is the time in seconds, usually
`app.seconds()` (`gap` defaults to 0.2). `reset()` drops a
partial row. `scrollBy(offset, rows, max)` adds and clamps to `0...max`.

```doof
stepper := ScrollStepper {}
scrollList := (point: Point, rows: int): none => {
  if listRect.contains(point) {
    listScroll = scrollBy(listScroll, rows, items.length - visibleRows)
  }
}
gestures.onScroll((g): none => scrollList(g.point, stepper.wheel(g.deltaY, app.seconds())))
gestures.onPan((g): none => scrollList(g.point, stepper.swipe(g.deltaY, app.seconds())))
```

## Rendering

Rendering happens inside `app.onRender`. A `Renderer` owns one native frame.
Create passes with `renderer.pass(desc, draw)`. The frame is committed after
the render callback returns.

### Core Types

| Type | Purpose |
| --- | --- |
| `Color` | RGBA color. Static values include `black`, `white`, `red`, `green`, `blue`, and `transparent`. |
| `Point` / `Point3` / `ClipPoint` | 2D, 3D, and homogeneous projected points. |
| `Rect` | `x`, `y`, `width`, and `height`. |
| `Texture` | Uploaded Metal texture with pixel dimensions and native handle. |
| `DepthTexture` | Renderable depth texture with pixel dimensions and native handle. |
| `Atlas` | Texture grid helper with `cellRect(column, row)`. |

### `Renderer`

| Method | Return | Description |
| --- | --- | --- |
| `surface()` | `GameSurface` | Active surface. |
| `pass(desc, draw)` | `none` | Begin a render pass and invoke `draw(pass)`. |
| `depthPass(texture, desc, draw)` | `none` | Begin a depth-only pass into a `DepthTexture`. |
| `loadTexture(path)` | `Result<Texture, string>` | Load a texture for the active surface. |
| `createTexture(image)` | `Result<Texture, string>` | Upload a `std/image` image. |
| `createTextureFromPixels(pixels)` | `Result<Texture, string>` | Upload raw pixel bytes. |
| `createDepthTexture(width, height)` | `Result<DepthTexture, string>` | Create a reusable depth texture for shadow maps and depth pre-passes. |
| `createRenderTexture(width, height, scale)` | `Result<Texture, string>` | Create a texture passes can draw into (`RenderTarget.into`). |

### `RenderPassDescriptor`

Defaults: `Camera.screen()`, `Clear.disabled()`, `Depth.disabled()`,
`Blend.opaque()`, `WindingMode.CounterClockwise`, and `CullMode.None`.

| Field | Type | Description |
| --- | --- | --- |
| `camera` | `Camera` | Camera used by built-in draw helpers. |
| `clear` | `Clear` | Color/depth clear behavior. |
| `depth` | `Depth` | Depth attachment and write behavior. |
| `blend` | `Blend` | Pipeline blend mode for helpers. |
| `winding` | `WindingMode` | Front-face winding. |
| `cull` | `CullMode` | Face culling mode. |
| `target` | `RenderTarget` | `RenderTarget.surface()` (default) or `RenderTarget.into(renderTexture)`. |

Passes into a render texture report the texture's size from `pass.surface()`,
so cameras and helpers lay out against the target. Read a render texture back
with `app.snapshot(texture)` or `texture.snapshot(surface)`. See
[Run headless](cookbook/headless.md) for render textures, `renderOffscreen`,
and headless apps.

`Clear` factories are `none()`, `color(color)`, `depth(depthValue)`, and
`colorDepth(color, depthValue)`. `Depth` factories are `disabled()`,
`readOnly()`, and `readWrite()`. `Blend` factories are `opaque()` and
`alpha()`.

### `RenderPass`

| Method | Return | Description |
| --- | --- | --- |
| `surface()` | `GameSurface` | Pass surface. |
| `camera()` | `Camera` | Pass camera. |
| `metalRenderCommandEncoderHandle()` | `long` | Native encoder pointer. |
| `metalCommandBufferHandle()` | `long` | Native command buffer pointer. |
| `metalDeviceHandle()` | `long` | Native device pointer. |
| `hasColorAttachment()` | `bool` | Whether the pass has a color attachment. |
| `hasDepthAttachment()` | `bool` | Whether the pass has a depth attachment. |

Depth textures can be rendered with `renderer.depthPass(...)` and then sampled
from custom shaders by declaring a `ShaderTextureSlot` and binding
`ShaderTextureBinding { name, depthTexture }`.
The `game/samples/shadows` package demonstrates a directional-light shadow map.

### Cameras And Matrices

```doof
screen := Camera.screen()
world := Camera.orthographic(-400.0, 400.0, -225.0, 225.0, -10.0, 10.0)
camera := Camera.perspective(1.0471975512, 0.1, 100.0)
  .withPosition(Point3(0.0, 0.0, 6.0))
  .lookAt(Point3(0.0, 0.0, 0.0))
```

`Camera.screen()` uses logical screen coordinates with `(0, 0)` at the top
left. `Camera.identity()` uses clip space. `Camera.orthographic(...)` accepts
explicit world bounds. `Camera.perspective(...)` derives aspect ratio from the
surface and uses a right-handed view where objects in front of the camera are
on negative Z.

Camera transform helpers mirror `Transform`: `withPosition`, `withRotation`,
`withScale`, `lookAt`, `moveWorldBy`, `moveLocalBy`, `rotateLocalX/Y/Z`,
`rotateWorldX/Y/Z`, `scaleBy`, and `scaleByVec`. Use `project(surface, point)`
to project a point through the camera.

`Mat4` exposes `identity`, `translation`, `scale`, `rotationX`, `rotationY`,
`rotationZ`, `orthographic`, `perspective`, `multiply`, and `transformPoint`.

## Transforms

`Vec3` provides common constants (`zero`, `one`, axes, `forward`, `back`,
`up`, `down`, `left`, `right`), constructors (`xyz`, `fromPoint`,
`toNormalized`), and vector math (`plus`, `minus`, `times`, `dividedBy`,
`dot`, `cross`, `length`, `lengthSquared`, `normalized`).

`Rotation` is quaternion-backed. Use `Rotation.identity`, `x`, `y`, `z`,
`axisAngle`, `euler`, `lookAt`, `slerp`, `multiply`, `andThen`, `inverse`,
`apply`, `toMat3`, and `toMat4`.

`Transform` combines `position`, `rotation`, and `scale`. Use `identity`,
`withPosition`, `withRotation`, `withScale`, `movedWorldBy`, `movedLocalBy`,
`rotatedLocalX/Y/Z`, `rotatedWorldX/Y/Z`, `scaledBy`, `scaledByVec`,
`applyPoint`, `applyVector`, `toMat4`, `toInverseMat4`, and `toNormalMat3`.

## Collision

`std/game` includes simple world-space overlap tests for common 3D collision
primitives. Touching counts as intersecting.

| API | Description |
| --- | --- |
| `CollisionSphere(center, radius)` | Sphere collider. Radius must be zero or greater. |
| `CollisionCapsule(a, b, radius)` | Capsule collider from segment endpoints and radius. Identical endpoints behave like a sphere. |
| `CollisionAabb(min, max)` | Axis-aligned box. `min` must be less than or equal to `max` on each axis. |
| `CollisionAabb.fromCenterHalfExtents(center, halfExtents)` | Build an AABB from a center and non-negative half extents. |
| `CollisionAabb.fromCenterSize(center, size)` | Build an AABB from a center and non-negative full size. |
| `containsPoint(point)` | Available on spheres, capsules, and AABBs. |
| `sphereIntersectsSphere(a, b)` | Test two spheres. |
| `sphereIntersectsAabb(sphere, box)` | Test a sphere and AABB. |
| `aabbIntersectsAabb(a, b)` | Test two AABBs. |
| `capsuleIntersectsSphere(capsule, sphere)` | Test a capsule and sphere. |
| `capsuleIntersectsCapsule(a, b)` | Test two capsules. |
| `capsuleIntersectsAabb(capsule, box)` | Test a capsule and AABB. |

## Meshes, Models, And Batches

### `SimpleMeshSpec`

Raw mesh data:

- `positions: Point3[]`
- `indices: int[]`
- `colors: Color[]`
- `uvs: Point[]`
- `normals: Point3[]`

`vertexCount()` and `indexCount()` report array sizes. `SimpleMesh(surface,
spec)` validates the spec and uploads it to the surface device.

### `SimpleMeshBuilder`

| Method | Return | Description |
| --- | --- | --- |
| `SimpleMeshBuilder()` | `SimpleMeshBuilder` | Create an empty builder. |
| `vertex{ position, color, uv, normal }` | `int` | Add one vertex and return its index. |
| `triangle(a, b, c)` | `SimpleMeshBuilder` | Add an indexed triangle. |
| `quad{ a, b, c, d, color, normal, uvA, uvB, uvC, uvD }` | `SimpleMeshBuilder` | Add two triangles for a quad. |
| `quadUv{ a, b, c, d, color, normal, uv }` | `SimpleMeshBuilder` | Add a quad using a reusable `MeshUv` mapping. |
| `box{ center, size, color, uv = MeshUv.unit() }` | `SimpleMeshBuilder` | Add a cuboid from a center point and size. |
| `boxFromBounds{ min, max, color, uv = MeshUv.unit() }` | `SimpleMeshBuilder` | Add a cuboid from minimum and maximum corners. |
| `append(spec)` | `SimpleMeshBuilder` | Append another `SimpleMeshSpec`, offsetting its indices. |
| `appendTranslated(spec, offset)` | `SimpleMeshBuilder` | Append another spec with a position offset. |
| `buildSpec()` | `SimpleMeshSpec` | Return a copy of the raw spec. |
| `build(surface)` | `SimpleMesh` | Upload to the surface device. |

Triangles are emitted in the order supplied. Use counter-clockwise vertices
when viewed from the front to match the default pass winding.

`MeshUv.zero()` maps all four quad corners to `(0, 0)`, matching untextured
legacy defaults. `MeshUv.unit()` maps a face to `(0, 0)` through `(1, 1)`, and
`MeshUv.rect(u0, v0, u1, v1)` maps a face to a texture or atlas sub-rectangle.

### Drawing Helpers

| Function | Description |
| --- | --- |
| `drawSimpleMesh(pass, mesh, model = Mat4.identity, material = SimpleMaterial {}, lighting = SimpleMeshLighting {})` | Draw an untextured mesh with built-in material and lighting. |
| `drawTexturedSimpleMesh(pass, mesh, texture, model = Mat4.identity, material = SimpleMaterial {}, lighting = SimpleMeshLighting {})` | Draw a mesh using material UVs and a texture. |
| `drawSimpleModel(pass, model, lighting = SimpleMeshLighting {})` | Draw a `SimpleModel`, using its texture when present. |

`SimpleMeshLighting` controls the built-in mesh lighting. `ambient` defaults
to `0.25`, `directional` defaults to `0.75`, and `direction` defaults to
`Point3(0.35, 0.60, 0.72)`. Negative light levels are clamped to zero by the
renderer; values above `1.0` are allowed. `lightColor` tints the directional
light and its specular highlight, and `ambientColor` tints the ambient term;
both default to white and ignore alpha.

`SimpleMaterial` controls tint, atlas UV transform, white blend, specular,
Fresnel, and alpha cutoff. Defaults are white tint, no white blend, full UVs,
no specular or Fresnel contribution, and an `alphaCutoff` of `0.005`.
Fragments whose final alpha is below `alphaCutoff` are discarded; raise it to
around `0.5` for hard-edged cutouts such as foliage. Specular highlights only
appear on surfaces facing the light and scale with `directional`; Fresnel rim
light is independent of the light.

### `SimpleModel`

`SimpleModel` wraps a mesh, optional texture, and `Transform`. It exposes
`setTransform`, `setTexture`, `clearTexture`, `setPosition`, `setRotation`,
`setScale`, movement, rotation, and scale helpers.

### `SimpleModelBatch`

Use a batch for many instances of one mesh and optional shared texture. The
batch keeps live instances packed and draws them with one instanced draw call.
`drawSimpleModelBatch(pass, batch, lighting = SimpleMeshLighting {})` applies
one lighting value to the whole batch. The Wasm backend uses WebGL 2 instance
attributes and `drawElementsInstanced` for this path.

```doof
batch := SimpleModelBatch {
  surface: app.surface,
  mesh: cardMesh,
  texture: atlas.texture,
  capacity: 100,
}

card := batch.add{
  transform: Transform.identity().withPosition(Point3(64.0, 64.0, 0.0)),
  material: SimpleMaterial {
    uvOffset: Vec2.xy(0.0, 0.0),
    uvScale: Vec2.xy(1.0 / 14.0, 1.0 / 4.0),
  },
}
```

`SimpleModelBatch` fields are `surface`, `mesh`, optional `texture`, and
`capacity`. Methods are `count()` and `add(...)`. `SimpleModelInstance` exposes
`isLive`, getters and setters for `transform` and `material`, transform helpers,
and `remove()`.

`Vec2` provides `zero`, `one`, and `xy(x, y)`.

### Screen-Space Particles

`ParticleLayer(surface, ParticleLayerConfig { capacity })` manages a reusable
screen-space particle batch. Emit particles with `emit(ParticleConfig { ... })`,
advance them with `update(deltaTime)`, draw them with `draw(pass)`, and use
`isActive()` or `activeCount()` to decide whether requested-mode apps should
schedule another frame.

```doof
particles := ParticleLayer(app.surface, ParticleLayerConfig { capacity: 128 })
particles.emit(
  ParticleConfig {
    count: 48,
    x: 320.0,
    y: 180.0,
    minSpeed: 60.0,
    maxSpeed: 180.0,
    accelerationY: 180.0,
    lifetime: 1.2,
    size: 6.0,
    color: Color(1.0, 0.75, 0.25, 1.0),
  },
)
```

`ParticleConfig` includes position, optional position jitter, speed and angle
ranges, acceleration, lifetime, size, color, fade, seed, and count. Emission is
deterministic for a given seed.

`Fireworks(surface, FireworksConfig {})` builds on `ParticleLayer` for
celebration effects with staggered bursts, sparkles, and a closing finale. Call
`start(width, height)`, then `update(deltaTime)` and `draw(pass)` from
`onRender`.

```doof
fireworks := Fireworks(app.surface)

app.onRender((renderer): none => {
  active := fireworks.update(1.0 / 60.0)
  renderer.pass(
    RenderPassDescriptor {
      camera: Camera.screen(),
      depth: Depth.disabled(),
      blend: Blend.alpha(),
    },
    (pass): none => fireworks.draw(pass),
  )
  if active {
    app.requestRender()
  }
})
```

## Geometry And Assets

| API | Description |
| --- | --- |
| `createSphereMeshSpec{ radius = 1.0, tessellation = 24, color = Color.white }` | Create a UV sphere. Longitude segments are twice the latitude tessellation. |
| `createIcosphereMeshSpec{ radius = 1.0, subdivisions = 2, color = Color.white }` | Create an icosphere with evenly distributed triangles. |
| `parseObjMeshSpec(text, source = "input", color = Color.white)` | Parse Wavefront OBJ text into a `SimpleMeshSpec`. |
| `loadObjMeshSpec(path, color = Color.white)` | Load and parse a Wavefront OBJ file. |
| `loadObjMeshSpecResource(path, color = Color.white)` | Load and parse a Wavefront OBJ file from package resources. |
| `parseGlb(data, source = "input")` | Parse an embedded GLB v2 file into a `GltfAsset`. |
| `loadGlb(path)` | Load and parse an embedded GLB v2 file. |
| `loadGlbResource(path)` | Load and parse an embedded GLB v2 file from package resources. |
| `parseGltf(text, source = "input", bin = [])` | Parse a glTF JSON document with optional supplied binary buffer data. |
| `loadGltf(path)` | Load a `.gltf` file and its single local `.bin` buffer. |
| `loadGltfResource(path)` | Load a `.gltf` resource and its single local `.bin` resource. |
| `GltfAsset.createPose()` | Create an asset-bound `GltfPose` initialized from node defaults. |
| `GltfAnimation.apply(time, pose)` | Sample node TRS and morph weights into a pose. |
| `glbAssetToSimpleMeshSpecs(asset, color = Color.white)` | Extract supported static triangle primitives into `GltfSimpleMeshSpec[]`. |

The OBJ parser supports `v`, `vt`, `vn`, and polygonal `f` records, including
negative relative face indices. Polygons are triangulated with a fan. Missing
UVs use `(0, 1)`, and missing normals use generated face normals. OBJ's
bottom-origin texture coordinates are converted to std/game's top-origin
texture coordinates.

The glTF loader supports embedded GLB v2 files and `.gltf` JSON files that
reference a single local `.bin` buffer. `GltfAsset` preserves the parsed JSON
root, resolved BIN data, buffers, buffer views, accessors, meshes, nodes,
scenes, samplers, images, textures, materials, animations, skin counts, and warnings.
Material records include common PBR factors and texture links. Animation
records include sampler input/output accessors, interpolation, channel targets,
and computed duration. `GltfPose` samples `STEP` and `LINEAR` translation,
rotation, scale, and morph weight channels, then resolves local transforms into
world matrices. The `SimpleMeshSpec`
conversion path supports static triangle primitives with float `POSITION`,
optional float `NORMAL`, optional float `TEXCOORD_0`, optional float `COLOR_0`,
and optional unsigned byte/short/int indices. Unsupported future-facing features
such as skins, multiple buffers, data URI buffers, sparse accessors, and
non-triangle primitives are reported through warnings or errors where possible.

## Textures And Atlases

`Texture` exposes `pixelWidth()`, `pixelHeight()`, and
`metalTextureHandle()`.

Load package-resource textures with `app.loadTextureResource(path)`. Use
`app.loadTexture(path)` or `renderer.loadTexture(path)` when you already have a
filesystem path.
Create generated textures with `app.createTexture(image)`,
`renderer.createTexture(image)`, `app.createTextureFromPixels(pixels)`, or
`renderer.createTextureFromPixels(pixels)`.

`Atlas { texture, columns, rows }` divides a texture into a grid.
`cellRect(column, row)` returns the pixel rectangle for a cell.

## Text

`std/game` supports AngelCode BMFont text files with one texture page, plus a
small embedded intrinsic font.

```doof
font := app.loadIntrinsicFont()!
model := createTextModel(
  app.surface,
  font,
  "Score 1200",
  TextLayoutOptions {
    position: Point(24.0, 32.0),
    maxWidth: 320.0,
    align: TextAlign.Left,
  },
)
```

| Type Or Function | Description |
| --- | --- |
| `TextAlign` | `Left`, `Center`, or `Right`. |
| `BitmapGlyph` | BMFont glyph metrics and atlas rectangle. |
| `BitmapKerning` | Kerning pair. |
| `BitmapFontMetrics` | Interface with metrics plus `glyph` and `kerning`. |
| `BitmapFontData` | Parsed metrics before texture loading. |
| `BitmapFont` | Metrics plus uploaded texture. |
| `TextLayoutOptions` | Color, position, z, wrapping width, alignment, letter/line spacing, fallback codepoint. |
| `TextBounds` | Measured width, height, and line count. |
| `parseBitmapFontData(text, source)` | Parse BMFont text metrics. |
| `measureText(font, text, options)` | Measure laid-out text. |
| `createTextMeshSpec(font, text, options)` | Build a text mesh spec. |
| `createTextMesh(surface, font, text, options)` | Upload a text mesh. |
| `createTextModel(surface, font, text, options)` | Create a textured `SimpleModel` for text. |
| `intrinsicBitmapFontData()` | Parse embedded intrinsic font metrics. |
| `loadIntrinsicBitmapFontForSurface(surface)` | Load embedded font texture for a surface. |

Text layout handles newlines, UTF-8 codepoints, kerning, optional word wrapping,
letter spacing, line spacing, and left/center/right alignment. Missing glyphs
fall back to `fallbackCodepoint`, which defaults to `?`.

Fonts record the atlas `spacing=x,y` from the BMFont `info` line as
`spacingX`/`spacingY`. When the atlas has spacing, glyph quads extend up to one
texel (half the spacing) past each glyph so scaled text fades out at its edges
instead of being clipped, without sampling neighbouring glyphs. Generate atlases
with at least 2px spacing for text that will be scaled; the intrinsic font uses
2px, and `game/tools/repack_intrinsic_font.do` rebuilds it.

## Retained UI

`UiLayer` is a small retained UI system for panels, labels, and buttons. Bounds
are in UI-local top-left coordinates; `setTransform` maps that UI space into the
screen-space render pass and is also inverted for hit testing.

```doof
ui := UiLayer(app)
status := ui.addLabel("Ready", Rect(24.0, 24.0, 260.0, 40.0), UiStyle {})
ui.addButton("Start", Rect(24.0, 80.0, 160.0, 44.0), UiButtonStyle {}, (): none => {
  status.setText("Started")
})
```

| `UiLayer` Method | Return | Description |
| --- | --- | --- |
| `UiLayer(appOrSurfaceOrNull)` | `UiLayer` | Construct for a `GameApp`, `GameSurface`, or tests. |
| `setTransform(transform)` | `UiLayer` | Set UI-to-screen transform. |
| `registerPointer(pointer)` | `UiLayer` | Wire a pointer into the layer. |
| `registerApp(app)` | `UiLayer` | Create/register an app pointer and request renders when hover/press state changes. |
| `addPanel(bounds, style)` | `UiPanel` | Add a panel. |
| `addLabel(text, bounds, style)` | `UiLabel` | Add a label. |
| `addButton(text, bounds, style, onClick)` | `UiButton` | Add a button. |
| `hitTest(point)` | `UiHit \| none` | Find the topmost visible element at a screen-space point. |
| `handleEvent(event)` | `none` | Feed mouse and double-tap events manually. |
| `draw(pass)` | `none` | Draw visible elements. |

Later-added elements are topmost. Styles default to the intrinsic font when
`font` is `none`.

`UiPanel`, `UiLabel`, and `UiButton` expose `id()`, `bounds()`, `isVisible()`,
`setBounds`, and `setVisible`. Labels also expose `setText`, `setColor`, and
`setAlign`. Buttons also expose `isHovered`, `isPressed`, `setText`,
`setEnabled`, and `setOnClick`.

`UiPanelStyle`, `UiStyle`, and `UiButtonStyle` hold colors, padding, z, font,
and alignment fields. `rectContains(rect, point)` is exported for hit testing.

## Canvas

`Canvas` is immediate-mode 2D drawing for board games, tools and HUDs: each
frame you draw what the screen needs and record what can be clicked, with no
widget tree to keep in step with the game state. Shapes, images and text are
batched into as few meshes as the paint order allows. Coordinates are logical
screen points, so draw inside a pass with `Camera.screen()` and alpha blending.

```doof
canvas := Canvas {}
body := canvas.font(app.loadBitmapFontResource("fonts/body.fnt")!, 40.0)
board := canvas.register(app.loadTextureResource("board.png")!)

app.onRender((renderer): none => {
  renderer.pass(RenderPassDescriptor {
    camera: Camera.screen(),
    clear: Clear.color(Color(0.05, 0.05, 0.06)),
    blend: Blend.alpha(),
  }, (pass): none => {
    canvas.begin(pass)
    button := Rect(24.0, 24.0, 160.0, 40.0)
    hot := canvas.hovering(button, pointer)
    canvas.shadow(button, 8.0, 6.0)
    canvas.round(button, 8.0, if hot then Color(0.25, 0.27, 0.3) else Color(0.18, 0.19, 0.21))
    canvas.text(body, "New game", button.x, button.y + 11.0, 16.0, Color.white, button.width, TextAlign.Center)
    canvas.onClick(button, (): none => newGame())
    canvas.end()
  })
})
app.screenPointer().onReleased((point): none => {
  if !canvas.click(point) {
    // Nothing on the canvas was hit: handle the click on the board.
  }
})
```

| `Canvas` Method | Description |
| --- | --- |
| `register(texture)` | Register a texture; returns the slot `image` takes. |
| `font(bitmapFont, pixels)` | Register a bitmap font rasterised at `pixels` (the `size` in its .fnt `info` line); returns a `CanvasFont`. |
| `begin(pass)` / `end()` | Start and finish a frame. `end` also makes this frame's click targets live. |
| `replay(pass)` | Draw the last frame's meshes again without rebuilding them. |
| `rect`, `gradient`, `gradientH` | Filled rectangle, vertical or horizontal gradient. |
| `round`, `roundGradient` | Rounded rectangle, plain or with a vertical gradient. |
| `stroke(r, radius, width, color)` | Border inside a (rounded) rectangle's edge. |
| `glow`, `shadow` | Feathered halo around a rounded rectangle; soft drop shadow under one. |
| `circle`, `ring`, `halo` | Filled circle, circle outline, feathered halo. |
| `pie(center, radius, from, to, color)` | Filled wedge, angles in radians clockwise from 3 o'clock. |
| `arc(center, radius, width, from, to, color)` | Partial ring, for meters and timers. |
| `line`, `dashed`, `triangle`, `polygon`, `star` | Thick line, dashed line, triangle, convex polygon, five-pointed star. |
| `image(slot, r, uv, radius, tint, turns)` | Draw the `uv` region (0..1) of a registered texture into a (rounded) rectangle, turned `turns` quarter turns clockwise (1 or 3 lays a portrait picture into a landscape rectangle). |
| `text(font, value, x, y, size, color, maxWidth, align)` | Text with its top-left at `(x, y)`, wrapped at `maxWidth` when given. |
| `measure(font, value, size, maxWidth)` | `TextBounds` of text at that size. |
| `lineHeight`, `paragraph`, `textClipped`, `clip` | Line height; wrapped text returning its height; one line cut with an ellipsis to fit. |
| `push(transform)` / `pop()` | Draw through a `CanvasTransform` (nested inside the current one). |
| `transform()`, `toCanvas(point)`, `toScreen(rect)` | The current transform; map the pointer into canvas space; map a rect to screen space. |
| `pushClip(r)` / `popClip()` | Clip drawing, click targets and `hovering` to `r` (canvas space), nested inside the current clip. |
| `clipRect()` | The clip in effect in screen space, or `none`. |
| `onClick(r, action)` | Make `r` clickable. Later targets are on top. |
| `blockClicks(r)` | Swallow clicks over `r` so targets drawn earlier under it can't be reached. |
| `modal()` | Start a modal layer (dialog, menu) over everything drawn so far: targets under it are dropped and unhandled clicks are swallowed. |
| `click(point)` | Run the topmost target of the last frame under a screen point; `false` when none (always handled under a modal layer). |
| `hovering(r, point)` | Whether `r` (canvas space) is under the point and not under last frame's modal layer. Use it for hover highlights and tooltips. |
| `isUnderModal()` | Whether what is being drawn now is under last frame's modal layer. |
| `covers(point)` | Whether any target or blocker of the last frame is under a point. |

A dialog calls `modal()` before drawing itself. Nothing drawn earlier in the
frame can then be clicked, and from the next frame `hovering` is false for
anything drawn before the dialog, so the game underneath doesn't light up or
show tooltips. `click` reports every click as handled while a modal layer is
up, so a click outside the dialog doesn't fall through to the game's own
handling. To close a menu by clicking outside it, record a full-screen
`onClick` right after `modal()`.

`CanvasTransform` is a uniform scale then offset. `CanvasTransform.fit(size, bounds)`
fits a `size`-sized space (a board image, say) into `bounds`, letterboxed and
centred; draw the board inside `push(fit)` / `pop()` in its own pixel
coordinates, and use `toCanvas(pointer)` to find what the pointer is over.
`compose`, `apply`, `applyRect` and `invert` combine and apply transforms.

`intersectRects(a, b)` returns the overlap of two rects (zero-sized when they
don't overlap).

`placeTooltip(anchor, size, bounds)` returns where to draw a tooltip near the
pointer: below and to the right, flipped left at the right edge, and kept inside
`bounds`.

`Color.fade(amount)` multiplies a colour's alpha and `Color.mix(other, t)`
blends two colours. `Rect` has `right()`, `bottom()`, `center()`, `inset(by)`
and `contains(point)`.

## Custom Shaders

Custom shaders compile a consumer-selected platform program and draw with
explicit vertex buffers plus named uniform and texture slots. Use this path for
custom vertex formats, indexed draws, instancing, normal maps, and material
effects beyond `SimpleMesh`.

```doof
pipeline := ShaderPipeline(
  app.surface,
  ShaderPipelineDescriptor {
    program: ShaderProgram { vertexSource: source, vertexFunction: "vertex_main", fragmentFunction: "fragment_main" },
    attributes: [
      ShaderVertexAttribute { attribute: 0, offset: 0, format: ShaderVertexFormat.Float2 },
      ShaderVertexAttribute { attribute: 1, offset: 8, format: ShaderVertexFormat.Float4 },
    ],
    layouts: [ShaderVertexLayout { stride: 24 }],
    uniforms: [ShaderUniformSlot { name: "Scene", index: 1 }],
    textures: [ShaderTextureSlot { name: "albedo", index: 0 }],
  },
)!

drawShader(
  pass,
  ShaderDraw {
    pipeline,
    vertexBuffers: [ShaderVertexBufferBinding { index: 0, buffer: vertices }],
    vertexCount: 3,
    uniforms: [ShaderUniformBinding { name: "Scene", bytes: sceneBytes }],
    textures: [ShaderTextureBinding { name: "albedo", texture }],
  },
)!
```

| API | Description |
| --- | --- |
| `ShaderProgram` | Vertex/fragment source and entry points for the consumer-selected backend. |
| `ShaderVertexFormat` | `Float`, `Float2`, `Float3`, `Float4`, `UInt`, `UChar4Normalized`. |
| `ShaderVertexStepFunction` | `PerVertex` or `PerInstance`. |
| `ShaderVertexAttribute` | Attribute index, buffer index, byte offset, and format. |
| `ShaderVertexLayout` | Buffer index, stride, step function, and step rate. |
| `ShaderStages` | `Vertex`, `Fragment`, or `VertexAndFragment`. |
| `ShaderUniformSlot` | Uniform block `name`, backend `index`, and `stages` (default both). |
| `ShaderTextureSlot` | Sampled texture `name`, backend `index`, and `stages` (default fragment). |
| `ShaderPipelineDescriptor` | Program, attributes, layouts, uniform slots, and texture slots. |
| `ShaderPipeline(surface, desc)` | Compile a pipeline. |
| `ShaderBuffer.create(surface, data)` | Upload bytes to a backend-native GPU buffer. |
| `ShaderBuffer.allocate(surface, byteLength)` | Create a zero-filled buffer. |
| `buffer.update(data, offset = 0)` | Overwrite part of a buffer in place. |
| `ShaderVertexBufferBinding` | Bind a vertex buffer at a layout buffer index and offset. |
| `ShaderUniformBinding` | Supply a uniform slot by name from inline `bytes` or a `buffer` range. |
| `ShaderTextureBinding` | Supply a texture slot by name with a color or depth texture. |
| `ShaderDraw` | Pipeline, vertex buffers, counts, optional index buffer, uniforms, textures, and instance count. |
| `drawShader(pass, draw)` | Validate and issue the draw. |
| `SHADER_UNIFORM_BUFFER_OFFSET_ALIGNMENT` | `256`, the required alignment for uniform buffer offsets. |

Slots are declared once on the pipeline and bound by name on every draw. The
`name` is the GLSL uniform block or sampler name; the `index` is the Metal
buffer/texture index or HLSL register. A portable program uses the same slot
name and index in each backend's source. Every declared slot must be bound on
every draw, and unknown or repeated names fail with an error naming the slot.
Metal shares one buffer table between vertex buffers and vertex-visible
uniforms, so a uniform slot visible to the vertex stage must not reuse a
`ShaderVertexLayout` buffer index.

Uniform data comes from one of two places:

- `bytes` are copied into the draw. Use this for per-draw data such as
  matrices; nothing is allocated per frame on Metal for blocks up to 4 KiB.
- `buffer` plus `offset` binds a range of a persistent `ShaderBuffer`, which
  `update(...)` can rewrite. Offsets must be multiples of
  `SHADER_UNIFORM_BUFFER_OFFSET_ALIGNMENT`. Updates are visible to draws
  encoded afterwards; avoid rewriting a range a frame still in flight reads.

Pack uniform bytes with `ShaderBytesBuilder` using GLSL `std140` rules, which
Metal and HLSL also accept for `float4`/`float4x4`-aligned structs: keep
`vec3` members padded to 16 bytes and matrices as four 16-byte rows or columns.

Indexed draws use a `uint32` index buffer. Non-indexed draws use `vertexCount`.
`instanceCount` defaults to `1`.

Platform variant selection belongs entirely to the consumer. A target-specific
module can load its shader resources and return one `ShaderProgram`; shared
render code then passes that program to `ShaderPipelineDescriptor`. When
`fragmentSource` is omitted it reuses `vertexSource`. Metal custom pipelines are
implemented on macOS and iOS. Wasm supports GLSL ES programs with vertex and
index buffers, instancing, `std140` uniform blocks, and 2D textures; entry
points must be named `main`. Windows compiles HLSL programs with `vs_5_0` and
`ps_5_0` using the given entry points: vertex attribute `N` is read through the
`TEXCOORDN` semantic, uniform slot `index` is the `b#` constant-buffer register,
and texture slot `index` is both the `t#` texture and `s#` sampler register
(linear filtering, clamped). Uniform buffer ranges at a nonzero offset need a
Direct3D 11.1 runtime. Depth textures cannot be sampled by Windows custom
shaders yet.

On Wasm, custom GLSL ES programs may declare optional `float doofTime`,
`vec2 doofViewport`, and `vec2 doofPointer` uniforms. The host updates them on
every draw with elapsed seconds, physical viewport pixels, and normalized
bottom-left pointer coordinates respectively.

## Sky And Space Effects

`SkyMap { texture }` wraps an equirectangular panorama texture. Draw it with
`drawEquirectangularSkyMap(pass, skyMap, fovYRadians = 1.0471975512,
exposure = 1.0)`. The helper uses the active camera rotation and ignores camera
position, treating the sky as infinitely far away.

`SpaceDustConfig` controls particle count, seed, field size, particle size,
fade range, opacity, and color. `SpaceDust(surface, config)` creates the
native particle field. Draw it with `drawSpaceDust(pass, dust)`.

## Sound

```doof
pickup := pickupSound()!
laser := synthSound(SfxrSoundConfig.laser())!
musicSting := app.loadSoundResource("audio/sting.wav")!

pickup.play()!
laser.play(SoundPlayOptions { volume: 0.35, pan: -0.25 })!
musicSting.play(SoundPlayOptions { volume: 0.8 })!
```

| API | Description |
| --- | --- |
| `Sound.load(path)` / `loadSound(path)` | Decode a platform-supported audio file. |
| `Sound.loadResource(path)` / `loadSoundResource(path)` | Decode a platform-supported audio file from package resources. |
| `Sound.fromSamples(samples)` | Create a reusable sound from mono samples. |
| `Sound.play(options = SoundPlayOptions {})` | Start playback. Repeated calls can overlap. |
| `Sound.stop()` | Stop active voices for this sound. |
| `Sound.duration()` | Duration in seconds. |
| `Sound.isPlaying()` | Whether any voice for this sound is active. |
| `SoundPlayOptions` | `volume` defaults to `1.0`; `pan` defaults to `0.0`. |
| `SoundSamples` | `sampleRate`, `samples`, and `duration()`. |

`SfxrSoundConfig` generates short game effects. Use presets
`pickup()`, `laser()`, `explosion()`, `jump()`, and `hit()`, or edit fields for
waveform, frequency slide, vibrato, square duty, envelope, and filters.

Helper functions:

- `generateSoundSamples(config)`
- `synthSound(config)`
- `pickupSound()`
- `laserSound()`
- `explosionSound()`
- `jumpSound()`
- `hitSound()`

`SoundWave` members are `Square`, `Saw`, `Sine`, `Noise`, and `Triangle`.

## Platform Notes

- Windows uses a Win32 app loop and D3D11 surface, with keyboard/mouse input,
  resizing, built-in colored/textured meshes, model batches, sky maps, space
  dust, WIC textures, Radiance HDR textures, WAV/generated sound, and custom
  HLSL shader pipelines. Metal shader source and native gestures are not
  available on Windows.
- Wasm uses WebGL 2 for built-in colored/textured meshes, model batches, sky
  maps, and space dust. Model batches use core WebGL 2 instancing and 32-bit
  element indices.
- Doof's `ios-app` target attaches the same Metal-backed surface to the
  generated UIKit shell.
- iOS single-touch input is reported through the mouse/screen pointer APIs.
- Hardware keyboard events are not exposed on iOS yet.
- Headless apps, render textures and texture readback are macOS-only for now;
  other platforms return an error.

Build and run an iOS simulator sample with:

```bash
doof build --target ios-app --ios-destination simulator game/samples/jigsaw
doof run --target ios-app --ios-destination simulator game/samples/jigsaw
```

## Source Map

| Area | Files |
| --- | --- |
| App, surface, events | [`app.do`](../app.do), [`clock.do`](../clock.do), [`surface.do`](../surface.do), [`event.do`](../event.do), [`types.do`](../types.do) |
| Rendering and transforms | [`render.do`](../render.do), [`transform.do`](../transform.do) |
| Meshes and models | [`mesh.do`](../mesh.do), [`model.do`](../model.do), [`model_batch.do`](../model_batch.do) |
| Geometry and assets | [`sphere.do`](../sphere.do), [`icosphere.do`](../icosphere.do), [`obj.do`](../obj.do), [`sky.do`](../sky.do), [`dust.do`](../dust.do) |
| Text and UI | [`canvas.do`](../canvas.do), [`text.do`](../text.do), [`intrinsic_font.do`](../intrinsic_font.do), [`ui.do`](../ui.do), [`ui_controls.do`](../ui_controls.do), [`ui_types.do`](../ui_types.do), [`ui_draw.do`](../ui_draw.do) |
| Input | [`input.do`](../input.do), [`input_button.do`](../input_button.do), [`input_axis.do`](../input_axis.do), [`screen_pointer.do`](../screen_pointer.do), [`screen_gestures.do`](../screen_gestures.do), [`scroll.do`](../scroll.do), [`controller.do`](../controller.do), [`keys.do`](../keys.do), [`mouse.do`](../mouse.do) |
| Shaders | [`shader.do`](../shader.do) |
| Sound | [`sound.do`](../sound.do), [`sound_synth.do`](../sound_synth.do), [`sound_synth_types.do`](../sound_synth_types.do), [`sound_native.do`](../sound_native.do) |
| Native bridge | [`native.do`](../native.do) |
