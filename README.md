# std/game

`std/game` provides a cross-platform game/app host with Metal-backed surfaces
on Apple platforms, a D3D11-backed surface on Windows, and WebGL 2 on Wasm, neutral key and mouse
events, queryable input state, and a small
native-backed render pass API with static simple meshes and batched texture-quad
drawing, plus an immediate-mode 2D `Canvas` (rounded shapes, shadows, images,
text and click targets) for board games, tools and HUDs. It also includes a reusable native-backed `Sound` object for file and
generated audio playback, plus a compact sfxr/bfxr-inspired synth for game sound
effects.

This first version is intentionally small: it owns the native app surface, input
delivery, frame callbacks, platform surface lifetime, render pass setup, and basic
static mesh and texture-quad batch primitives. Drawing code can also build on
the opaque backend handles exposed by `RenderPass` and `GameSurface`.

The native host supports Windows, macOS, and Doof's built-in `ios-app` target. iOS apps
attach the same Metal-backed surface to the generated UIKit app shell; single
touch input is reported through the existing mouse event and mouse button APIs.
Hardware keyboard events are not exposed on iOS yet.

Wasm apps use the same `std/game` API as native apps. The Wasm target selects a
WebGL 2 host implementation behind the existing native game window, surface,
render-pass, texture, mesh, model-batch, sky-map, and space-dust boundary. Built Wasm games
are loaded with `doof-game.js`; browser DOM and WebGL objects remain backend
details.

## Documentation

- [Guide and API reference](docs/API.md) maps the app host, rendering, assets, input, UI, sound, platform targets, samples, and source modules.
- [Cookbook](docs/cookbook/README.md) breaks common tasks into small, copyable guides.
- Tests can be run with `doof test game`.
- [Samples](samples/) show complete programs built with this module.

## Usage

```doof
import {
  Blend,
  Camera,
  Clear,
  Color,
  Depth,
  GameEventKind,
  GameRenderMode,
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

  app.key(Key.Escape).onPressed() {
    app.stop()
  }

  app.onEvent((event): none => {
    if event.kind() == GameEventKind.CloseRequested {
      app.stop()
    }
  })

  app.onRender((renderer): none => {
    if app.input.isKeyDown(Key.Space) {
      println("space held")
    }

    renderer.pass(
      RenderPassDescriptor {
        camera: Camera.screen(),
        clear: Clear.colorDepth(Color(0.02, 0.03, 0.04), 1.0),
        depth: Depth.readWrite(),
        blend: Blend.opaque(),
      },
      (pass): none => {
        drawSimpleMesh(pass, mesh)
      },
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

## Exports

### `initGameApp{ ... }`

```doof
app := initGameApp{ title: "Game" }
requestedApp := initGameApp{ title: "Tools", renderMode: GameRenderMode.Requested }
windowedApp := initGameApp{
  title: "Board Game",
  renderMode: GameRenderMode.Requested,
  options: GameAppOptions {
    windowMode: GameWindowMode.Windowed,
    windowWidth: 1280,
    windowHeight: 900,
  },
}

app.onEvent((event: GameEvent): none => {})
app.onRender((renderer: Renderer): none => {})

result := app.run()
```

Creates a native app host. It defaults to full-screen; pass
`GameAppOptions { windowMode: GameWindowMode.Windowed, ... }` to use a normal
resizable window. Register event and render callbacks, set up any `std/event`
timers, then call `run()`. By default,
`GameRenderMode.Continuous` calls `onRender` on each display tick, which is the
right mode for animated games and simulations.

Use `GameRenderMode.Requested` for retained UI, editors, board games, or other
apps that only redraw after state changes. In requested mode, call
`app.requestRender()` after simulation or state changes to schedule `onRender`
on the next display tick. During render callbacks, `app.surface` holds the
current Metal-backed surface and the callback receives a `Renderer` for issuing
render passes. `app.fps()` reports the recent completed render callback rate.
Call `app.stop()` to exit the native app loop.

### Sound Effects

```doof
import { SfxrSoundConfig, SoundPlayOptions, synthSound } from "std/game"

pickup := synthSound(SfxrSoundConfig.pickup())!
laser := synthSound(SfxrSoundConfig.laser())!
musicSting := app.loadSoundResource("audio/sting.wav")!

pickup.play()!
laser.play(SoundPlayOptions { volume: 0.35, pan: -0.25 })!
musicSting.play(SoundPlayOptions { volume: 0.8 })!
```

`app.loadSoundResource(path)`, `Sound.loadResource(path)`, and
`loadSoundResource(path)` decode package-resource audio files such as WAV, MP3,
AAC, and CAF into a reusable sound object. Use `loadSound(path)` when you
already have a filesystem path. `Sound.play(...)` starts playback immediately;
repeated calls can overlap, which keeps one-shot effects simple. `Sound.prepare()`
preloads a voice silently before an interaction; macOS/iOS reuse idle voices. `Sound.stop()`
stops active voices for that sound, `duration()` reports seconds, and
`isPlaying()` reports whether any voices are still active.

`SfxrSoundConfig` generates short mono effects in Doof and feeds them through
the same `Sound` playback path. Use the presets (`pickup`, `laser`,
`explosion`, `jump`, and `hit`) as starting points, or adjust waveform,
frequency slide, envelope, vibrato, duty sweep, and simple low/high-pass filter
settings directly before calling `synthSound(config)` or
`generateSoundSamples(config)`.

### Headless Apps And Render Textures

`GameWindowMode.Headless` runs an app with no window: frames render into an
offscreen texture, time advances a fixed `frameSeconds` per frame, and input is
injected. Use it for tests, screenshots and automation:

```doof
app := initGameApp{ title: "Test", options: GameAppOptions { windowMode: GameWindowMode.Headless } }
app.onRender(draw)
app.click(100.0, 80.0)
app.step(10)!
frame := app.capture()!          // PixelBytes of the last frame
app.saveCapture("frame.png")!
```

An unchanged game can run headless from the command line with
`DOOF_GAME_CAPTURE=frame.png DOOF_GAME_FRAMES=120 doof run .`. Render
textures (`app.createRenderTexture`, `RenderTarget.into`, `app.snapshot`) also
work in windowed apps. macOS only for now. See
[docs/cookbook/headless.md](docs/cookbook/headless.md).

### iOS Builds

Projects that depend on `std/game` can be built for iOS with Doof's existing app
target support. For example, to build the jigsaw sample for the simulator:

```bash
doof build --target ios-app --ios-destination simulator game/samples/jigsaw
```

To install and launch on a booted simulator, use `doof run` with the same target
and destination:

```bash
doof run --target ios-app --ios-destination simulator game/samples/jigsaw
```

Device builds use the same `ios-app` target with `--ios-destination device` and
the standard Doof iOS signing options or environment variables for the signing
identity and provisioning profile.

### `Renderer`

```doof
renderer.pass(
  RenderPassDescriptor {
    camera: Camera.screen(),
    clear: Clear.colorDepth(Color.black(), 1.0),
    depth: Depth.readWrite(),
    blend: Blend.opaque(),
    winding: .CounterClockwise,
    cull: .Back,
  },
  (pass): none => {
    encoder := pass.metalRenderCommandEncoderHandle()
  },
)
```

Each `onRender` callback owns one native Metal frame. `renderer.pass(...)`
creates one render command encoder, applies clear, depth, winding, and cull
state, invokes the callback, ends the encoder, and commits the frame after
`onRender` returns. `Blend` is captured on the pass for draw helpers; Metal
applies blending through render pipeline state, so actual mesh/sprite helpers
will use it when they create pipelines.

`RenderPassDescriptor` defaults to the current window surface,
`Camera.screen()`, `Clear.disabled()`, `Depth.disabled()`, `Blend.opaque()`,
`WindingMode.CounterClockwise`, and `CullMode.None`. Built-in 3D mesh generators use
counter-clockwise front faces. Set `target: RenderTarget.into(texture)` to draw
into a texture from `app.createRenderTexture(...)`; see the headless section below.

### Cameras And Matrices

```doof
screenCamera := Camera.screen()
worldCamera := Camera.orthographic(-400.0, 400.0, -225.0, 225.0, -10.0, 10.0)
projection := Camera.perspective(1.0471975512, 0.1, 100.0)
camera := projection.withPosition(Point3(0.0, 0.0, 6.0))
```

`Camera.screen()` keeps the built-in helpers in logical screen coordinates with
`(0, 0)` at the top-left of the surface and `(surface.width(), surface.height())`
at the bottom-right. `Camera.identity()` treats positions as clip space.
`Camera.orthographic(...)` accepts explicit world bounds, and
`Camera.perspective(...)` builds a right-handed perspective projection suitable
for objects in front of the camera on negative Z, deriving aspect from the
render surface. Cameras carry a world-space
`Transform`; use `withPosition(...)`, `movedLocalBy(...)`, `rotatedLocalY(...)`,
`lookAt(...)`, and related helpers to place the camera. Use `withView(...)` when
you need to combine a projection camera with an explicit view matrix.

`Mat4` includes `identity()`, `translation(...)`, `scale(...)`,
`rotationX(...)`, `rotationY(...)`, `rotationZ(...)`, `orthographic(...)`,
`perspective(...)`, `multiply(...)`, and `transformPoint(...)`. Static mesh
drawing applies the active pass camera and model matrix on the GPU.

### Static Simple Meshes

```doof
builder := SimpleMeshBuilder()
i0 := builder.vertex{ position: Point3(-0.5, -0.5, 0.0), color: Color(0.0, 0.7, 1.0) }
i1 := builder.vertex{ position: Point3(0.5, -0.5, 0.0), color: Color(0.0, 0.7, 1.0) }
i2 := builder.vertex{ position: Point3(0.0, 0.5, 0.0), color: Color(0.0, 0.7, 1.0) }
builder.triangle(i0, i1, i2)

mesh := builder.build(app.surface)

renderer.pass(
  RenderPassDescriptor {
    camera: Camera.perspective(1.0471975512, 0.1, 100.0),
    clear: Clear.colorDepth(Color.black(), 1.0),
    depth: Depth.readWrite(),
    blend: Blend.opaque(),
  },
  (pass): none => {
    drawSimpleMesh(pass, mesh, Mat4.rotationY(angle))
  },
)
```

`SimpleMeshBuilder` collects vertices, triangles, and quads during setup, then
`build(surface)` uploads them into Metal buffers for that surface's device.
Vertices carry position, color, UV, and normal data. Triangles are emitted in
the order you provide; pass them counter-clockwise when viewed from the front to
match the default winding. `quad(...)` emits two counter-clockwise triangles for
the points `a`, `b`, `c`, `d`. `drawSimpleMesh(...)` uses one indexed Metal draw
for the whole mesh with simple built-in lighting, while
`drawTexturedSimpleMesh(...)` samples a `Texture` using the mesh UVs transformed
by `SimpleMaterial` before applying the same lighting. Pass
`SimpleMaterial { tint, whiteBlend, uvOffset, uvScale, specular, shininess,
fresnel, fresnelPower, alphaCutoff }` before the optional `SimpleMeshLighting`
argument to control material response. Lighting defaults are ambient `0.25`,
directional `0.75`, direction `Point3(0.35, 0.60, 0.72)`, and white
`lightColor` and `ambientColor`.

### Bitmap Font Text

```doof
font := app.loadIntrinsicFont()!
label := createTextModel(
  app.surface,
  font,
  "Score 1200",
  TextLayoutOptions {
    position: Point(24.0, 32.0),
    maxWidth: 320.0,
    align: TextAlign.Left,
  },
)

renderer.pass(
  RenderPassDescriptor {
    camera: Camera.screen(),
    blend: Blend.alpha(),
  },
  (pass): none => {
    drawSimpleModel(pass, label)
  },
)
```

`app.loadIntrinsicFont()` creates the small font embedded in `std/game`, so
basic text and UI need no external font assets. Its compressed BMFont metrics
and packed 4-bit alpha atlas add about 15 KB to the module.

For a custom font, use `app.loadBitmapFontResource("fonts/hud.fnt")`. It reads
AngelCode BMFont text `.fnt` metrics and loads its referenced single-page bitmap
atlas relative to the font file.

The returned `BitmapFont` owns that texture. `createTextMeshSpec(...)`, `createTextMesh(...)`, and
`createTextModel(...)` lay out text in logical screen coordinates for
`Camera.screen()`, including newlines, kerning, optional word wrapping, letter
spacing, left/center/right alignment, and UTF-8 text. Unicode codepoints use the
matching BMFont glyph when present and otherwise use `fallbackCodepoint`. Spaces
advance the cursor but do not emit glyph quads, and the generated UVs target the
supplied font texture.

### Retained UI

```doof
ui := UiLayer(app)

ui.addPanel(
  Rect(16.0, 16.0, 300.0, 128.0),
  UiPanelStyle {
    background: Color(0.05, 0.06, 0.08, 0.92),
    border: Color(0.45, 0.55, 0.65, 1.0),
  },
)

status := ui.addLabel(
  "Ready",
  Rect(24.0, 24.0, 260.0, 40.0),
  UiStyle {
    textColor: Color(0.95, 0.88, 0.35, 1.0),
  },
)

ui.addButton(
  "Start",
  Rect(24.0, 80.0, 160.0, 44.0),
  UiButtonStyle {},
  (): none => {
    status.setText("Started")
  },
)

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
      depth: Depth.disabled(),
      blend: Blend.alpha(),
    },
    (pass): none => {
      ui.draw(pass)
    },
  )
})
```

`UiLayer` is a small retained UI container for panels, labels, and buttons.
Bounds are in UI-local top-left coordinates, and `setTransform(...)` maps that
UI space into the screen-space render pass. Constructing `UiLayer(app)`
lets the layer create the primary screen pointer and request renders when
pointer interaction changes visual state. Pointer positions are mapped back
through the inverse transform for hit testing, so hover, press, and click
behavior stays aligned with rendering. Hit
testing walks last-added elements first, making later elements topmost. Label
and button styles default `font` to `none`, which uses the embedded intrinsic
font. Set `font` to a loaded `BitmapFont` for custom typography; one layer can
mix text atlases when needed.

### Sphere Meshes

```doof
texture := app.loadTextureResource("images/earth.png")!
spec := createSphereMeshSpec{ radius: 1.0, tessellation: 32 }
planet := SimpleModel(SimpleMesh(app.surface, spec), texture)
```

`createSphereMeshSpec(...)` creates a UV sphere as a `SimpleMeshSpec`.
`tessellation` controls the number of latitude bands; longitude bands are
twice that count for equirectangular textures. The generated UVs use `(0, 0)`
at the top-left of the texture and duplicate the seam vertices so `u` wraps
cleanly from `1` to `0`.

```doof
spec := createIcosphereMeshSpec{ radius: 1.0, subdivisions: 2 }
planet := SimpleModel(SimpleMesh(app.surface, spec))
```

`createIcosphereMeshSpec(...)` creates an icosphere as a `SimpleMeshSpec`.
`subdivisions` controls how many times each triangular face is split into four
smaller triangles. Icospheres are useful for untextured or procedurally shaded
spheres where evenly distributed triangles matter more than an equirectangular
UV seam.

### OBJ Meshes

```doof
spec := loadObjMeshSpecResource("models/ship.obj")!
mesh := SimpleMesh(app.surface, spec)
```

`loadObjMeshSpecResource(path)` reads a Wavefront `.obj` resource and converts
its faces to a `SimpleMeshSpec`. Use `loadObjMeshSpec(path)` when you already
have a filesystem path. `parseObjMeshSpec(text, source)` provides the same
parser for in-memory OBJ text. The loader supports `v`, `vt`, `vn`, and
polygonal `f` records, including negative relative face indices. Polygons are
triangulated with a fan, and missing UVs or normals fall back to `(0, 0)` and
generated face normals.

### glTF Assets

```doof
asset := loadGlbResource("models/character.glb")!
pose := asset.createPose()
animation := asset.getAnimation()!
animation.apply(timeSeconds, pose)!
pose.resolveWorldTransforms()!
```

`loadGlbResource(path)` and `loadGltfResource(path)` load package-resource model
files. `loadGlb(path)` and `parseGlb(data, source)` parse embedded GLB v2 files.
`loadGltf(path)` and `parseGltf(text, source, bin)` parse `.gltf` JSON files
that use a single local `.bin` buffer.
`glbAssetToSimpleMeshSpecs(asset)` extracts supported static triangle
primitives. `GltfAsset` also preserves nodes, materials, textures, scenes, and
animations. `GltfPose` is bound to its source asset and samples `STEP` or
`LINEAR` translation, rotation, scale, and morph weight animation channels.

### Textures And Atlases

```doof
loadedTexture := app.loadTexture("/path/to/card_atlas.png")!
atlas := Atlas { texture: loadedTexture, columns: 14, rows: 4 }

cardMesh := SimpleMeshBuilder()
  .quad{
    a: Point3(0.0, 0.0, 0.0),
    b: Point3(121.0, 0.0, 0.0),
    c: Point3(121.0, 176.0, 0.0),
    d: Point3(0.0, 176.0, 0.0),
    color: Color.white,
    uvA: Point(0.0, 0.0),
    uvB: Point(1.0, 0.0),
    uvC: Point(1.0, 1.0),
    uvD: Point(0.0, 1.0),
  }
  .build(app.surface)

batch := SimpleModelBatch {
  surface: app.surface,
  mesh: cardMesh,
  texture: loadedTexture,
  capacity: 100,
}

tree := batch.add{
  transform: Transform.identity().withPosition(Point3(80.0, 90.0, 0.0)),
  material: SimpleMaterial {
    tint: Color.white,
    uvOffset: Vec2.zero,
    uvScale: Vec2.xy(1.0 / 14.0, 1.0 / 4.0),
    specular: 0.25,
    fresnel: 0.1,
  },
}
tree.moveWorldBy(Vec3.xyz(0.0, 1.0, 0.0))

renderer.pass(
  RenderPassDescriptor {
    clear: Clear.colorDepth(Color.black(), 1.0),
    blend: Blend.alpha(),
  },
  (pass): none => {
    drawSimpleModelBatch(pass, batch)
  },
)
```

`initGameApp` creates the Metal device up front, so `app.loadTexture(path)` can
load textures during setup before `run()`. `Renderer.loadTexture(path)` remains
available as the same cached lookup for render-time convenience. Both decode and
upload only when the texture is not already alive for the current device.
On Apple platforms, `.ktx` files load directly through MetalKit, preserving
GPU-native compressed formats such as ASTC without a CPU decode or RGBA upload.
KTX color values use the same linear-texture interpretation as ordinary image
loading so existing shaders render both paths consistently.
For generated or composited content, `app.createTexture(image)` and
`renderer.createTexture(image)` upload a `std/image` `Image` directly without an
encoded file round trip. The image is converted to straight-alpha RGBA at the
renderer boundary to match `Blend.alpha()`.
`app.createTextureFromPixels(pixels)` and the matching renderer method accept
`PixelBytes` when generated pixels are already available, avoiding an
unnecessary `Image` conversion and pixel snapshot.
`SimpleModelBatch` stores repeated instances of one mesh and optional shared
texture, then `drawSimpleModelBatch(...)` draws the live instances with one
backend instanced draw call, including core WebGL 2 instancing on Wasm. Instance
handles update their batch slot through ergonomic
transform, tint, and UV helpers. Removing an instance keeps the live slots packed,
and later use of the removed handle is a programmer error. Pass
`SimpleMeshLighting` as the optional final draw argument to use the same
configurable built-in lighting for every instance in the batch.

### Screen-Space Particles

```doof
import { Blend, Camera, Depth, Fireworks, RenderPassDescriptor } from "std/game"

fireworks := Fireworks(app.surface)
fireworks.start(app.surface.width(), app.surface.height())

app.onRender((renderer): none => {
  active := fireworks.update(1.0 / 60.0)
  renderer.pass(
    RenderPassDescriptor {
      camera: Camera.screen(),
      depth: Depth.disabled(),
      blend: Blend.alpha(),
    },
    (pass): none => {
      fireworks.draw(pass)
    },
  )
  if active {
    app.requestRender()
  }
})
```

`ParticleLayer(surface, ParticleLayerConfig { capacity })` provides the reusable
screen-space particle core. Call `emit(ParticleConfig { ... })` for bursts,
`update(deltaTime)` to advance simulation, `draw(pass)` to render, and
`clear()` to stop the effect. `Fireworks(surface, FireworksConfig {})` is a
staggered celebration preset with bursts, sparkles, and a closing finale.

### Custom Shaders

```doof
source := `#include <metal_stdlib>
using namespace metal;
struct VertexIn { float2 position [[attribute(0)]]; float4 color [[attribute(1)]]; };
struct VertexOut { float4 position [[position]]; float4 color; };
struct Tint { float4 color; };
vertex VertexOut vertex_main(VertexIn in [[stage_in]]) {
  VertexOut out;
  out.position = float4(in.position, 0.0, 1.0);
  out.color = in.color;
  return out;
}
fragment float4 fragment_main(VertexOut in [[stage_in]], constant Tint& tint [[buffer(1)]]) {
  return in.color * tint.color;
}
`

pipeline := ShaderPipeline(
  app.surface,
  ShaderPipelineDescriptor {
    program: ShaderProgram { vertexSource: source, vertexFunction: "vertex_main", fragmentFunction: "fragment_main" },
    attributes: [
      ShaderVertexAttribute { attribute: 0, offset: 0, format: ShaderVertexFormat.Float2 },
      ShaderVertexAttribute { attribute: 1, offset: 8, format: ShaderVertexFormat.Float4 },
    ],
    layouts: [ShaderVertexLayout { stride: 24 }],
    uniforms: [ShaderUniformSlot { name: "Tint", index: 1, stages: ShaderStages.Fragment }],
  },
)!

vertexBuffer := ShaderBuffer.create(
  app.surface,
  ShaderBytesBuilder()
    .float2(-0.6, -0.6).float4(1.0, 0.0, 0.0, 1.0)
    .float2(0.6, -0.6).float4(0.0, 1.0, 0.0, 1.0)
    .float2(0.0, 0.6).float4(0.0, 0.0, 1.0, 1.0)
    .build(),
)!

drawShader(
  pass,
  ShaderDraw {
    pipeline,
    vertexBuffers: [ShaderVertexBufferBinding { index: 0, buffer: vertexBuffer }],
    vertexCount: 3,
    uniforms: [ShaderUniformBinding { name: "Tint", bytes: ShaderBytesBuilder().color(Color(1.0, 1.0, 1.0, 1.0)).build() }],
  },
)!
```

The consumer supplies the complete program for its build target, for example
through a platform-specific shader module. `fragmentSource` can be supplied
for backends that compile shader stages separately; otherwise it reuses
`vertexSource`. Metal programs compile on macOS and iOS; GLSL ES programs on
Wasm support vertex/index buffers, instancing, `std140` uniform blocks, and 2D
textures. HLSL programs on Windows compile with `vs_5_0`/`ps_5_0` and read
vertex attribute `N` through the `TEXCOORDN` semantic.

Vertex buffers bind by `ShaderVertexLayout` buffer index. Uniform blocks and
textures are declared once on the pipeline as `ShaderUniformSlot` and
`ShaderTextureSlot`, each with a `name` (the GLSL block or sampler name) and an
`index` (the Metal buffer/texture index or HLSL register), and are bound by
name on every draw. A `ShaderUniformBinding` either copies `bytes` into the
draw or binds a range of a persistent `ShaderBuffer`, which `update(...)` can
rewrite in place. `drawShader(...)` reports unknown, duplicate, or missing
bindings by slot name. It renders triangles, either from a vertex count or from
a `uint32` index buffer. Set `ShaderDraw.instanceCount` for instanced custom
draws, and mark per-instance buffers with
`ShaderVertexLayout { stepFunction: ShaderVertexStepFunction.PerInstance }`.
The default layout step function is per-vertex, and the default draw instance
count is `1`.

For normal-mapped asteroids, keep the asteroid silhouette in real geometry and
use a custom shader for surface detail. A typical vertex layout carries
position, normal, UV, and tangent attributes; the fragment shader samples an
albedo texture and a normal map, transforms the tangent-space normal into the
mesh lighting space, and applies whatever lighting model the sample wants.
This keeps `SimpleMesh` simple while leaving richer materials and completely
custom vertex formats available through the shader path. The
`samples/asteroids-shader` program shows indexed custom draws with one asteroid
prototype vertex/index buffer pair and a per-instance buffer for placement,
spin, color, and deformation seeds.

### Equirectangular Sky Maps

```doof
texture := app.loadTexture("images/panorama.png")!
skyMap := SkyMap { texture: texture }

renderer.pass(
  RenderPassDescriptor {
    camera: Camera
      .identity()
      .withRotation(Rotation.euler(yawDegrees, pitchDegrees, 0.0)),
    clear: Clear.color(Color.black),
    depth: Depth.disabled(),
    blend: Blend.opaque(),
  },
  (pass): none => {
    drawEquirectangularSkyMap(pass, skyMap, 1.0471975512, 1.0)
  },
)
```

`SkyMap` wraps a loaded 2D panorama texture and
`drawEquirectangularSkyMap(...)` draws it as a full-screen equirectangular
environment. The draw helper uses the active pass camera's rotation while
ignoring its position, because the sky is treated as infinitely far away. It
accepts vertical field of view and exposure. It is intended for sky/background
rendering, so draw it before opaque scene geometry when sharing a depth-enabled
pass. `app.loadTexture(...)` accepts Radiance `.hdr` RGBE files and uploads them
as float textures, so HDRI panoramas can be used directly.

### `GameSurface`

```doof
width(): double
height(): double
pixelWidth(): int
pixelHeight(): int
scale(): double
metalDeviceHandle(): long
metalCommandQueueHandle(): long
metalLayerHandle(): long
```

`width()` and `height()` report logical screen dimensions, adjusted by the
surface scale, and are the natural units for `Camera.screen()`, text, UI, mouse,
and touch coordinates. `pixelWidth()` and `pixelHeight()` report the physical
drawable dimensions for native interop and pixel-sized render resources.

The `long` Metal handles are pointer values for native renderer code. They are
macOS/Metal-specific in this version.

### `GameEvent`

Events expose `kind()`, `key()`, `mouseButton()`, `controller()`, position,
movement, pan, scroll, magnify, and resize data.

On macOS, two-finger trackpad movement is reported as `Pan` with `panDeltaX()`
and `panDeltaY()`. Mouse-wheel movement is reported separately as `Scroll` with
`scrollDeltaX()` and `scrollDeltaY()`, so apps can give it different semantics.
Trackpad pinch and iOS pinch are reported as `Magnify` events with relative zoom
in `magnificationDelta()`. Magnify events may also carry pan deltas when the
gesture midpoint moves.

### `InputState`

```doof
isKeyDown(key: Key): bool
isMouseButtonDown(button: MouseButton): bool
mouseX(): double
mouseY(): double
mouseDeltaX(): double
mouseDeltaY(): double
panDeltaX(): double
panDeltaY(): double
scrollDeltaX(): double
scrollDeltaY(): double
magnificationDelta(): double
controllers(): ControllerQuery
isControllerConnected(slot: ControllerSlot): bool
isControllerButtonDown(slot: ControllerSlot, button: ControllerButton): bool
controllerAxis(slot: ControllerSlot, axis: ControllerAxis): double
```

Mouse, pan, scroll, and magnification deltas are frame-relative. Key and button
state persists while the key/button is held. Controller slots are stable while a
controller remains connected and are named `One` through `Four`.

### `InputButton`

```doof
jump := app.key(Key.Space)
jump.onPressed((): none => playJumpSound())

shoot := app.mouseButton(MouseButton.Left)
shoot.onPressed((): none => fireLaser())

if jump.pressed() {
  println("jump held")
}
```

`InputButton` represents a binary input source. `pressed()` reports whether the
button is currently held, and `released()` reports whether it is currently up.
`onPressed(...)` and `onReleased(...)` fire only on edge transitions. Use
`InputButton.any(...)` to combine multiple source buttons into one logical
action; the composite is pressed while any source is pressed and releases only
after all sources are up. Use `app.mouseButton(...)` for specific mouse-button
behavior such as firing, alternate mouse modes, or device-specific
interactions. Use `app.screenPointer()` for primary screen pointer
interactions that should work across mouse and touch.

### Controllers

```doof
move := app.controllerStick(.One, .Left).withDeadzone(0.2)
jump := app.controllerButton(.One, .South)
lookX := app.controllerAxis(.One, .RightX).withDeadzone(0.15)

jump.onPressed((): none => playJumpSound())

app.onEvent((event): none => {
  if event.kind() == GameEventKind.ControllerConnected {
    println("controller ${event.controller().name()} connected")
  }
})
```

Controller face buttons use compass-position names so code is not tied to a
specific controller label set: `South`, `East`, `West`, and `North`.
`InputAxis` and `InputStick` expose raw values by default and provide opt-in
helpers such as `withDeadzone(...)`, `inverted()`, `clamped(...)`, and
`invertedY()`. Use `app.input.controllers().connected(slot)` or
`app.input.isControllerConnected(slot)` to check availability.

### `ScreenPointer`

```doof
pointer := app.screenPointer()
pointer.onPressed((point): none => beginDrag(point.x, point.y))
pointer.onMoved((point): none => updateHover(point.x, point.y))
pointer.onReleased((point): none => endDrag(point.x, point.y))

if pointer.pressed() {
  println("pointer at ${pointer.x()}, ${pointer.y()}")
}
```

`ScreenPointer` represents the primary screen pointer. On macOS it is backed by
the primary mouse button, and on iOS it is backed by the current single-touch
translation used by the native game host. It exposes screen-space coordinates,
held/released state, and edge/move callbacks. `UiLayer.registerPointer(...)`
wires a retained UI layer directly to a pointer for custom setups. The usual UI
path is `UiLayer(app)`, which creates the pointer and requests renders for
pointer-driven visual changes.

`GameApp.onEvent(...)` does not deliver key down/up or mouse button down/up
events. Use `app.key(...)`, `app.mouseButton(...)`, and
`app.controllerButton(...)` for binary input events, use `app.screenPointer()`
for primary screen pointer movement and edges, use `app.gestures()` for pan,
scroll, magnify, and double tap, and keep `onEvent(...)` for close, resize,
controller availability, compatibility, and other app events.

### `ScreenGestures`

```doof
gestures := app.gestures()
gestures.onPan((gesture): none => panCamera(gesture.deltaX, gesture.deltaY))
gestures.onScroll((gesture): none => zoomAt(gesture.point, gesture.deltaY))
gestures.onMagnify((gesture): none => pinchZoom(gesture.point, gesture.magnificationDelta))
gestures.onDoubleTap((gesture): none => toggleZoomAt(gesture.point))
```

`ScreenGestures` represents non-binary viewport interactions. Pan and scroll
gestures expose screen-space `point`, `deltaX`, and `deltaY`. Magnify gestures
also expose `magnificationDelta`, and may carry pan deltas when the pinch
midpoint moves. Double tap is routed here as an app-level gesture rather than a
primary pointer click.

### App-Declared Pan Gestures

Applications can opt a pointer drag into pan semantics when hit-testing shows
the drag belongs to the background, map, board, or other pannable surface:

```doof
app.beginPanGesture(x, y)
app.updatePanGesture(x, y)
app.endPanGesture()
app.cancelPanInertia()
app.cancelPanGesture()
```

`updatePanGesture` emits ordinary `Pan` events with `panDeltaX()` and
`panDeltaY()`. `endPanGesture` starts damped inertial pan events when the release
velocity is high enough. Use `cancelPanInertia` on pointer down to stop existing
momentum without affecting an active gesture. Use `cancelPanGesture` when the
interaction changes to something non-panning, such as dragging an object or
starting a pinch.

## Notes

- Windows uses a Win32 app loop and D3D11 surface. Keyboard, mouse, resize,
  requested rendering, built-in colored/textured meshes, model batches, sky
  maps, space dust, WIC-backed textures, Radiance HDR textures, and
  WAV/generated sound are supported, as are custom HLSL pipelines (vertex and
  index buffers, instancing, `b#` uniform registers, and `t#`/`s#` color
  textures). Sampling depth textures from custom shaders and native gestures
  are not implemented yet.
- Wasm uses WebGL 2 and supports the built-in mesh and model-batch paths,
  including 32-bit mesh indices and core instanced drawing.
- Doof's `ios-app` target is supported with a Metal-backed UIKit surface.
- On iOS, single-touch input is reported through the mouse and screen pointer
  APIs; hardware keyboard events are not exposed yet.
- The legacy `metal*Handle()` accessors expose opaque backend handles on
  Windows; they contain D3D11 objects and should only be used by the built-in
  Windows backend.
- `std/game` depends on `std/event` for host-loop integration.

## Samples

- `samples/minimal` draws a screen-space simple mesh.
- `samples/cards` draws textured atlas cards with one simple-model batch draw.
- `samples/cube` draws a timer-driven spinning cube with one static simple mesh.
- `samples/sound` plays five generated game effects with keyboard-triggered
  volume and stereo pan options.
- `samples/controller` demonstrates connection events, face buttons, a
  deadzoned movement stick, and an analog trigger.
- `samples/text` contrasts the intrinsic font with a loaded handwriting BMFont,
  and demonstrates wrapping, line spacing, and alignment.
- `samples/layout` uses `std/layout` for a resizable wrapping card grid,
  intrinsic measurement, absolute overlays, and scrolling retained controls.
- `samples/skymap` draws an equirectangular panorama, a textured sphere planet,
  and a loaded OBJ mesh while mouse movement steers the camera.
- `samples/custom-shader-web` draws an animated, pointer-reactive 384-prism
  tunnel with one instanced consumer-supplied GLSL ES draw on WebGL 2/Wasm,
  using inline uniform bytes, an in-place updated uniform buffer, and a
  palette texture.
