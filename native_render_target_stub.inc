// Render textures, offscreen surfaces and texture readback for backends that
// don't support them yet (iOS, Windows, Wasm). Included inside
// `namespace doof_game` by those backends. macOS implements these in
// native_game.mm.

doof::Result<std::shared_ptr<NativeGameSurface>, std::string> NativeGameSurface::createOffscreen(int32_t, int32_t, double) {
    return doof::Failure<std::string>{"Headless game surfaces are not supported on this platform yet"};
}

bool NativeGameSurface::isOffscreen() const {
    return false;
}

std::shared_ptr<NativeTexture> NativeGameSurface::offscreenTexture() const {
    return nullptr;
}

doof::Result<std::shared_ptr<NativeTexture>, std::string> NativeTexture::createRenderTarget(int32_t, int32_t, int64_t) {
    return doof::Failure<std::string>{"Render textures are not supported on this platform yet"};
}

bool NativeTexture::isRenderTarget() const {
    return false;
}

doof::Result<std::shared_ptr<std::vector<uint8_t>>, std::string> NativeTexture::readRgba(int64_t) const {
    return doof::Failure<std::string>{"Texture readback is not supported on this platform yet"};
}

std::shared_ptr<NativeRenderPass> NativeRenderFrame::beginTexturePass(
    std::shared_ptr<NativeTexture>,
    int32_t,
    double,
    double,
    double,
    double,
    double,
    int32_t,
    int32_t blendMode,
    int32_t,
    int32_t
) {
    return std::shared_ptr<NativeRenderPass>(new NativeRenderPass(nullptr, nullptr, nullptr, blendMode, true, false));
}
