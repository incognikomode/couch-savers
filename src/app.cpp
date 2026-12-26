// Couch Savers: a screensaver app for Xbox One Dev Mode (UWP, C++/WinRT, Direct3D 11).
#include <unknwn.h>
#include <d3d11_1.h>
#include <dxgi1_3.h>
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <string>
#include <random>
#include <winrt/Windows.ApplicationModel.Activation.h>
#include <winrt/Windows.ApplicationModel.Core.h>
#include <winrt/Windows.ApplicationModel.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Graphics.Display.h>
#include <winrt/Windows.Storage.h>
#include <winrt/Windows.System.Display.h>
#include <winrt/Windows.System.h>
#include <winrt/Windows.UI.Core.h>
#include <winrt/Windows.UI.ViewManagement.h>
#include "renderer.h"

using namespace winrt;
using namespace Windows::ApplicationModel;
using namespace Windows::ApplicationModel::Core;
using namespace Windows::Graphics::Display;
using namespace Windows::System;
using namespace Windows::UI::Core;
using namespace Windows::UI::ViewManagement;

// Startup log in LocalState\startup.log, readable from the Xbox Device Portal.
static void Log(char const* what, bool fresh = false) {
    static std::wstring path = [] { try { return std::wstring(Windows::Storage::ApplicationData::Current().LocalFolder().Path()) + L"\\startup.log"; } catch (...) { return std::wstring(); } }();
    FILE* f = nullptr;
    if (!path.empty() && _wfopen_s(&f, path.c_str(), fresh ? L"w" : L"a") == 0 && f) { fprintf(f, "%s\n", what); fclose(f); }
}

struct App : implements<App, IFrameworkViewSource, IFrameworkView> {
    static constexpr float kFadeSec = 1.2f, kCycleSec = 180.0f;

    agile_ref<CoreWindow> window;
    Windows::System::Display::DisplayRequest keepAwake{ nullptr };
    com_ptr<ID3D11Device> dev; com_ptr<ID3D11DeviceContext> ctx;
    com_ptr<IDXGISwapChain1> swap; com_ptr<ID3D11RenderTargetView> rtv;
    Renderer renderer;
    UINT width = 0, height = 0;
    bool visible = true, closed = false, resized = false, autoCycle = true;
    int current = 0, next = -1;
    float time = 0, shown = 0, fade = 0, seed = 0;   // time drives the animation, shown drives auto-change
    std::mt19937 rng{ std::random_device{}() };

    IFrameworkView CreateView() { Log("create view"); return *this; }
    void Initialize(CoreApplicationView const& view) {
        view.Activated([](auto&&, auto&&) { CoreWindow::GetForCurrentThread().Activate(); });
        CoreApplication::Suspending([this](auto&&, SuspendingEventArgs const&) {
            if (ctx) ctx->ClearState();
            if (dev) if (auto d = dev.try_as<IDXGIDevice3>()) d->Trim();
        });
    }
    void Load(hstring const&) {}
    void Uninitialize() {}

    void SetWindow(CoreWindow const& w) {
        Log("set window"); window = w;
        ApplicationView::GetForCurrentView().SetDesiredBoundsMode(ApplicationViewBoundsMode::UseCoreWindow);
        w.SizeChanged([this](auto&&, auto&&) { resized = true; });
        w.VisibilityChanged([this](auto&&, VisibilityChangedEventArgs const& a) { visible = a.Visible(); });
        w.Closed([this](auto&&, auto&&) { closed = true; });
        w.KeyDown([this](auto&&, KeyEventArgs const& a) { if (!a.KeyStatus().WasKeyDown) OnKey(a); });
    }

    void OnKey(KeyEventArgs const& a) {
        switch (a.VirtualKey()) {
        case VirtualKey::GamepadA: case VirtualKey::GamepadDPadRight: case VirtualKey::GamepadRightShoulder:
        case VirtualKey::GamepadLeftThumbstickRight: case VirtualKey::Right: case VirtualKey::Space: Go(1); break;
        case VirtualKey::GamepadDPadLeft: case VirtualKey::GamepadLeftShoulder:
        case VirtualKey::GamepadLeftThumbstickLeft: case VirtualKey::Left: Go(-1); break;
        case VirtualKey::GamepadX: case VirtualKey::P: autoCycle = !autoCycle; shown = 0; break;
        case VirtualKey::GamepadY: case VirtualKey::R: next = current; break;
        default: return;
        }
        a.Handled(true);
    }
    void Go(int step) { int from = next >= 0 ? next : current; next = (from + step + kSaverCount) % kSaverCount; }
    void NewSeed() { seed = std::uniform_real_distribution<float>(0, 1)(rng); time = shown = 0; }

    void PixelSize() {
        auto b = window.get().Bounds(); float s = DisplayInformation::GetForCurrentView().LogicalDpi() / 96.0f;
        width = std::max(1u, static_cast<UINT>(std::lround(b.Width * s)));
        height = std::max(1u, static_cast<UINT>(std::lround(b.Height * s)));
    }
    void MakeTarget() {
        com_ptr<ID3D11Texture2D> bb;
        check_hresult(swap->GetBuffer(0, IID_PPV_ARGS(bb.put())));
        check_hresult(dev->CreateRenderTargetView(bb.get(), nullptr, rtv.put()));
    }
    void CreateDevice() {
        rtv = nullptr; swap = nullptr; ctx = nullptr; dev = nullptr; renderer = {};
        const D3D_FEATURE_LEVEL fl[] = { D3D_FEATURE_LEVEL_11_0, D3D_FEATURE_LEVEL_10_1, D3D_FEATURE_LEVEL_10_0 };
        check_hresult(D3D11CreateDevice(nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr, D3D11_CREATE_DEVICE_BGRA_SUPPORT,
            fl, ARRAYSIZE(fl), D3D11_SDK_VERSION, dev.put(), nullptr, ctx.put()));
        auto dxgi = dev.as<IDXGIDevice1>(); dxgi->SetMaximumFrameLatency(1);
        com_ptr<IDXGIAdapter> ad; check_hresult(dxgi->GetAdapter(ad.put()));
        com_ptr<IDXGIFactory2> f; check_hresult(ad->GetParent(IID_PPV_ARGS(f.put())));
        PixelSize();
        DXGI_SWAP_CHAIN_DESC1 d{};
        d.Width = width; d.Height = height; d.Format = DXGI_FORMAT_B8G8R8A8_UNORM; d.SampleDesc.Count = 1;
        d.BufferUsage = DXGI_USAGE_RENDER_TARGET_OUTPUT; d.BufferCount = 2;
        d.SwapEffect = DXGI_SWAP_EFFECT_FLIP_SEQUENTIAL; d.Scaling = DXGI_SCALING_STRETCH;
        auto w = window.get();
        check_hresult(f->CreateSwapChainForCoreWindow(dev.get(), static_cast<::IUnknown*>(get_abi(w)), &d, nullptr, swap.put()));
        MakeTarget(); renderer.Init(dev.get());
    }
    void Resize() {
        resized = false; PixelSize(); rtv = nullptr; ctx->ClearState();
        check_hresult(swap->ResizeBuffers(2, width, height, DXGI_FORMAT_B8G8R8A8_UNORM, 0)); MakeTarget();
    }

    void Run() {
        Log("run");
        keepAwake = Windows::System::Display::DisplayRequest(); keepAwake.RequestActive();   // stop the console dimming the screen
        current = std::uniform_int_distribution<int>(0, kSaverCount - 1)(rng); NewSeed();
        window.get().Activate();
        CreateDevice(); Log("graphics ready");
        LARGE_INTEGER freq, last, now; QueryPerformanceFrequency(&freq); QueryPerformanceCounter(&last);
        auto disp = window.get().Dispatcher();
        while (!closed) {
            if (!visible) { disp.ProcessEvents(CoreProcessEventsOption::ProcessOneAndAllPending); QueryPerformanceCounter(&last); continue; }
            disp.ProcessEvents(CoreProcessEventsOption::ProcessAllIfPresent);
            QueryPerformanceCounter(&now);
            float dt = std::min(0.1f, static_cast<float>(now.QuadPart - last.QuadPart) / freq.QuadPart); last = now;
            time += dt; shown += dt;
            if (autoCycle && next < 0 && shown > kCycleSec) Go(1);
            if (next >= 0) { fade -= dt / kFadeSec; if (fade <= 0) { fade = 0; current = next; next = -1; NewSeed(); } }
            else fade = std::min(1.0f, fade + dt / kFadeSec);
            if (!autoCycle && time > 3600) next = current;   // restart hourly so motion stays smooth
            if (resized) Resize();
            renderer.Draw(ctx.get(), rtv.get(), float(width), float(height), current, time, fade * fade * (3 - 2 * fade), seed);
            HRESULT hr = swap->Present(1, 0);
            if (static bool first = true; first) { first = false; char b[96]; snprintf(b, sizeof b, "first frame %ux%u hr=%08x", width, height, unsigned(hr)); Log(b); }
            if (hr == DXGI_ERROR_DEVICE_REMOVED || hr == DXGI_ERROR_DEVICE_RESET) CreateDevice(); else check_hresult(hr);
        }
    }
};

int __stdcall wWinMain(HINSTANCE, HINSTANCE, PWSTR, int) {
    init_apartment();   // CoreApplication must start from the multithreaded apartment
    try { Log("start", true); CoreApplication::Run(make<App>()); Log("clean exit"); }
    catch (hresult_error const& e) { char b[400]; snprintf(b, sizeof b, "error %08x %s", unsigned(e.code()), to_string(e.message()).c_str()); Log(b); throw; }
    catch (std::exception const& e) { Log(e.what()); throw; }
}
