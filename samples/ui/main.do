import {
  Blend,
  Camera,
  Canvas,
  CanvasTransform,
  Clear,
  Color,
  Depth,
  GameSurface,
  GameEventKind,
  GameRenderMode,
  Key,
  Point,
  Point3,
  Rect,
  RenderPassDescriptor,
  ScrollStepper,
  Transform,
  UiButtonStyle,
  UiLayer,
  UiLabel,
  UiPanelStyle,
  UiStyle,
  Vec3,
  initGameApp,
  loadIntrinsicBitmapFontForSurface,
} from "std/game"

readonly PANEL_WIDTH = 640.0
readonly PANEL_HEIGHT = 540.0

// A Canvas-drawn scrolling list inside the panel, in panel coordinates. Its
// height isn't a whole number of rows, so rows at the edges are cut by the clip.
readonly LIST = Rect(26.0, 256.0, 588.0, 194.0)
readonly ROW_HEIGHT = 36.0
readonly TEXT_SIZE = 19.0
readonly ITEMS: string[] = [
  "Apples", "Bananas", "Cherries", "Dates", "Elderberries", "Figs",
  "Grapes", "Huckleberries", "Kiwis", "Lemons", "Mangoes", "Nectarines",
  "Oranges", "Papayas", "Quinces", "Raspberries", "Strawberries", "Tangerines",
]

function maxScroll(): double {
  extent := double(ITEMS.length) * ROW_HEIGHT - LIST.height
  return if extent > 0.0 then extent else 0.0
}

function clampScroll(value: double): double {
  if value < 0.0 { return 0.0 }
  limit := maxScroll()
  return if value > limit then limit else value
}

function transformedPanelScale(surface: GameSurface): double {
  screenWidth := surface.width()
  screenHeight := surface.height()
  let scale = (screenHeight * 0.5) / PANEL_HEIGHT
  widthScale := (screenWidth - 48.0) / PANEL_WIDTH
  if scale > widthScale {
    scale = widthScale
  }
  if scale < 0.25 {
    scale = 0.25
  }
  return scale
}

// Draws the panel's local space where the UI layer puts it on screen.
function panelTransform(surface: GameSurface): CanvasTransform {
  scale := transformedPanelScale(surface)
  return CanvasTransform {
    offset: Point((surface.width() - PANEL_WIDTH * scale) * 0.5, (surface.height() - PANEL_HEIGHT * scale) * 0.5),
    scale,
  }
}

function positionSampleUi(
  surface: GameSurface,
  ui: UiLayer,
  body: UiLabel,
  clicks: int,
): none {
  screenWidth := surface.width()
  screenHeight := surface.height()
  scale := transformedPanelScale(surface)
  panelX := (screenWidth - PANEL_WIDTH * scale) * 0.5
  panelY := (screenHeight - PANEL_HEIGHT * scale) * 0.5

  ui.setTransform(
    Transform
      .identity()
      .withPosition(Point3(panelX, panelY, 0.0))
      .withScale(Vec3.xyz(scale, scale, 1.0))
  )
  updateSampleBody(surface, scale, body, clicks)
}

function updateSampleBody(surface: GameSurface, scale: double, body: UiLabel, clicks: int): none {
  body.setText(
    "The retained UI layer can read the render surface dimensions, then resize " +
    "and center this fixed local panel with one transform.\n\n" +
    "Surface: ${int(surface.width())} x ${int(surface.height())} logical\n" +
    "Local panel: ${int(PANEL_WIDTH)} x ${int(PANEL_HEIGHT)}\n" +
    "Transform scale: ${scale}\n" +
    "Clicks: ${clicks}",
  )
}

function main(): int {
  app := initGameApp{ title: "Doof Game UI", renderMode: GameRenderMode.Requested }

  ui := UiLayer(app)

  let clicks = 0
  ui.addPanel(Rect(0.0, 0.0, PANEL_WIDTH, PANEL_HEIGHT), {
    background: Color(0.050, 0.062, 0.075, 0.94),
    border: Color(0.58, 0.70, 0.82, 1.0),
    borderWidth: 2.0,
  })
  ui.addLabel("Retained UI", Rect(26.0, 22.0, 428.0, 42.0), {
    textColor: Color(0.95, 0.88, 0.38, 1.0),
    paddingX: 0.0,
    paddingY: 0.0,
  })
  body := ui.addLabel("", Rect(26.0, 74.0, 600.0, 170.0), {
    textColor: Color(0.82, 0.88, 0.94, 1.0),
    paddingX: 0.0,
    paddingY: 0.0,
    lineSpacing: 4.0,
  })

  buttonStyle := UiButtonStyle{
    background: Color(0.18, 0.25, 0.30, 1.0),
    hoverBackground: Color(0.24, 0.36, 0.42, 1.0),
    pressedBackground: Color(0.10, 0.18, 0.23, 1.0),
    textColor: Color.white,
  }
  ui.addButton("Click me", Rect(26.0, 466.0, 190.0, 42.0), buttonStyle) {
    clicks += 1
    updateSampleBody(app.surface, transformedPanelScale(app.surface), body, clicks)
  }

  // The scrolling list, drawn with Canvas over the retained UI.
  canvas := Canvas {}
  font := loadIntrinsicBitmapFontForSurface(app.surface) else error {
    println(error)
    return 1
  }
  face := canvas.font(font, double(font.lineHeight))
  let scroll = 0.0
  let selected = -1
  stepper := ScrollStepper {}
  pointer := app.screenPointer()

  overList := (point: Point): bool => panelTransform(app.surface).applyRect(LIST).contains(point)
  scrollTo := (value: double): none => {
    next := clampScroll(value)
    if next != scroll {
      scroll = next
      app.requestRender()
    }
  }
  // A wheel moves whole rows; a trackpad swipe follows the fingers.
  app.gestures().onScroll((g): none => {
    if overList(g.point) {
      scrollTo(scroll + double(stepper.wheel(g.deltaY, app.seconds())) * ROW_HEIGHT)
    }
  })
  app.gestures().onPan((g): none => {
    if overList(g.point) {
      scrollTo(scroll - g.deltaY / panelTransform(app.surface).scale)
    }
  })
  pointer.onMoved((point): none => app.requestRender())
  pointer.onPressed((point): none => {
    if canvas.click(point) {
      app.requestRender()
    }
  })

  positionSampleUi(app.surface, ui, body, clicks)
  app.key(Key.Escape).onPressed() {
    app.stop()
  }

  app.onEvent() {
    if event.kind() == GameEventKind.CloseRequested {
      app.stop()
    } else if event.kind() == GameEventKind.Resized {
      positionSampleUi(app.surface, ui, body, clicks)
      app.requestRender()
    }
  }

  app.onRender() {
    renderer.pass({
        camera: Camera.screen(),
        clear: Clear.colorDepth(Color(0.012, 0.015, 0.019), 1.0),
        depth: Depth.disabled(),
        blend: Blend.alpha(),
      }) {
      ui.draw(pass)

      canvas.begin(pass)
      canvas.push(panelTransform(app.surface))
      canvas.round(LIST, 6.0, Color(0.020, 0.026, 0.033, 1.0))
      canvas.pushClip(LIST)
      at := Point(pointer.x(), pointer.y())
      textTop := (ROW_HEIGHT - canvas.lineHeight(face, TEXT_SIZE)) / 2.0
      let i = int(scroll / ROW_HEIGHT)
      while i < ITEMS.length && double(i) * ROW_HEIGHT - scroll < LIST.height {
        row := Rect(LIST.x, LIST.y + double(i) * ROW_HEIGHT - scroll, LIST.width, ROW_HEIGHT)
        background := if i == selected then Color(0.24, 0.36, 0.42, 1.0)
          else if canvas.hovering(row, at) then Color(0.12, 0.17, 0.21, 1.0)
          else if i % 2 == 0 then Color(0.060, 0.074, 0.090, 1.0)
          else Color(0.040, 0.050, 0.062, 1.0)
        canvas.rect(row, background)
        canvas.text(face, "${i + 1}.  ${ITEMS[i]}", row.x + 16.0, row.y + textTop, TEXT_SIZE, Color(0.82, 0.88, 0.94, 1.0))
        index := i
        canvas.onClick(row, (): none => { selected = index })
        i += 1
      }
      // Scrollbar thumb.
      if maxScroll() > 0.0 {
        thumb := LIST.height * LIST.height / (double(ITEMS.length) * ROW_HEIGHT)
        y := LIST.y + (LIST.height - thumb) * scroll / maxScroll()
        canvas.round(Rect(LIST.x + LIST.width - 8.0, y + 2.0, 4.0, thumb - 4.0), 2.0, Color(0.58, 0.70, 0.82, 0.6))
      }
      canvas.popClip()
      canvas.stroke(LIST, 6.0, 1.0, Color(0.58, 0.70, 0.82, 0.5))
      canvas.pop()
      canvas.end()
    }
  }

  app.run() else error {
      println(error)
      return 1
  }
  return 0
}
