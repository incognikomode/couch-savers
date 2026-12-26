// PC-only: renders every saver to one BMP contact sheet and times each at 1080p.
#include <unknwn.h>
#include <windows.h>
#include <cstdio>
#include <vector>
#include "../src/renderer.h"
using namespace winrt;
int main(int argc, char** argv) {
    float t = argc > 2 ? float(atof(argv[2])) : 20.0f;
    com_ptr<ID3D11Device> dev; com_ptr<ID3D11DeviceContext> ctx; D3D_FEATURE_LEVEL want = D3D_FEATURE_LEVEL_10_0;
    check_hresult(D3D11CreateDevice(nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr, 0, &want, 1, D3D11_SDK_VERSION, dev.put(), nullptr, ctx.put()));
    Renderer r; r.Init(dev.get());
    auto tex = [&](UINT w, UINT h, bool staging) { D3D11_TEXTURE2D_DESC d{ w, h, 1, 1, DXGI_FORMAT_B8G8R8A8_UNORM, {1, 0}, staging ? D3D11_USAGE_STAGING : D3D11_USAGE_DEFAULT,
        staging ? 0u : UINT(D3D11_BIND_RENDER_TARGET), staging ? UINT(D3D11_CPU_ACCESS_READ) : 0u, 0 }; com_ptr<ID3D11Texture2D> x; check_hresult(dev->CreateTexture2D(&d, nullptr, x.put())); return x; };
    const UINT W = 960, H = 540, cols = 2, rows = (kSaverCount + 1) / 2; std::vector<BYTE> img(W * cols * H * rows * 4);
    auto a = tex(W, H, false), s = tex(W, H, true); com_ptr<ID3D11RenderTargetView> v; check_hresult(dev->CreateRenderTargetView(a.get(), nullptr, v.put()));
    auto big = tex(1920, 1080, false); com_ptr<ID3D11RenderTargetView> bv; check_hresult(dev->CreateRenderTargetView(big.get(), nullptr, bv.put()));
    for (int i = 0; i < kSaverCount; i++) {
        r.Draw(ctx.get(), v.get(), W, H, i, t, 1, .37f); ctx->CopyResource(s.get(), a.get());
        D3D11_MAPPED_SUBRESOURCE m; check_hresult(ctx->Map(s.get(), 0, D3D11_MAP_READ, 0, &m)); double sum = 0;
        for (UINT y = 0; y < H; y++) { auto src = static_cast<BYTE*>(m.pData) + y * m.RowPitch; for (UINT x = 0; x < W * 4; x++) if (x % 4 < 3) sum += src[x];
            memcpy(&img[((i / cols * H + y) * W * cols + (i % cols) * W) * 4], src, W * 4); }
        ctx->Unmap(s.get(), 0);
        D3D11_QUERY_DESC qd{ D3D11_QUERY_TIMESTAMP_DISJOINT, 0 }, qt{ D3D11_QUERY_TIMESTAMP, 0 }; com_ptr<ID3D11Query> dj, q0, q1;
        dev->CreateQuery(&qd, dj.put()); dev->CreateQuery(&qt, q0.put()); dev->CreateQuery(&qt, q1.put());
        const int N = 60; ctx->Begin(dj.get()); ctx->End(q0.get()); for (int k = 0; k < N; k++) r.Draw(ctx.get(), bv.get(), 1920, 1080, i, t + k * .1f, 1, .37f);
        ctx->End(q1.get()); ctx->End(dj.get()); D3D11_QUERY_DATA_TIMESTAMP_DISJOINT d; UINT64 t0, t1;
        while (ctx->GetData(dj.get(), &d, sizeof d, 0) == S_FALSE) Sleep(1); while (ctx->GetData(q0.get(), &t0, 8, 0) == S_FALSE); while (ctx->GetData(q1.get(), &t1, 8, 0) == S_FALSE);
        printf("%-10s %.3f ms/frame at 1080p on this PC, average brightness %.1f\n", kSavers[i].name, 1000.0 * (t1 - t0) / d.Frequency / N, sum / (W * H * 3));
    }
    BITMAPFILEHEADER fh{ 0x4D42, 0, 0, 0, 54 }; BITMAPINFOHEADER ih{ 40, LONG(W * cols), -LONG(H * rows), 1, 32, BI_RGB }; fh.bfSize = 54 + DWORD(img.size());
    FILE* f; if (fopen_s(&f, argc > 1 ? argv[1] : "preview.bmp", "wb")) return 1; fwrite(&fh, 14, 1, f); fwrite(&ih, 40, 1, f); fwrite(img.data(), 1, img.size(), f); fclose(f);
}
