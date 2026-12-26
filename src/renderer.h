#pragma once
// Draws one saver into a render target. Shared by the Xbox app and the PC preview tool.
#include <d3d11.h>
#include <winrt/base.h>
#include <iterator>
#include "vs.h"
#include "Starfield.h"
#include "Aurora.h"
#include "Rain.h"
#include "Lava.h"
#include "Tunnel.h"
#include "Fireworks.h"
#include "Plasma.h"
#include "Kaleido.h"

struct SaverDef { const char* name; const BYTE* code; SIZE_T size; };
#define SAVER(n) { #n, g_##n, sizeof(g_##n) }
inline const SaverDef kSavers[] = { SAVER(Starfield), SAVER(Aurora), SAVER(Rain), SAVER(Lava),
                                    SAVER(Tunnel), SAVER(Fireworks), SAVER(Plasma), SAVER(Kaleido) };
inline constexpr int kSaverCount = static_cast<int>(std::size(kSavers));

struct Renderer {
    winrt::com_ptr<ID3D11VertexShader> vs;
    winrt::com_ptr<ID3D11PixelShader> ps[kSaverCount];
    winrt::com_ptr<ID3D11Buffer> cb;

    void Init(ID3D11Device* dev) {
        winrt::check_hresult(dev->CreateVertexShader(g_VS, sizeof(g_VS), nullptr, vs.put()));
        for (int i = 0; i < kSaverCount; i++)
            winrt::check_hresult(dev->CreatePixelShader(kSavers[i].code, kSavers[i].size, nullptr, ps[i].put()));
        D3D11_BUFFER_DESC d{ 32, D3D11_USAGE_DEFAULT, D3D11_BIND_CONSTANT_BUFFER, 0, 0, 0 };
        winrt::check_hresult(dev->CreateBuffer(&d, nullptr, cb.put()));
    }
    void Draw(ID3D11DeviceContext* ctx, ID3D11RenderTargetView* rtv, float w, float h, int i, float t, float fade, float seed) {
        const float c[8] = { w, h, t, fade, seed, 0, 0, 0 };
        ctx->UpdateSubresource(cb.get(), 0, nullptr, c, 0, 0);
        D3D11_VIEWPORT vp{ 0, 0, w, h, 0, 1 };
        ID3D11Buffer* b = cb.get();
        ctx->OMSetRenderTargets(1, &rtv, nullptr);
        ctx->RSSetViewports(1, &vp);
        ctx->IASetInputLayout(nullptr);
        ctx->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
        ctx->VSSetShader(vs.get(), nullptr, 0);
        ctx->PSSetShader(ps[i].get(), nullptr, 0);
        ctx->PSSetConstantBuffers(0, 1, &b);
        ctx->Draw(3, 0);
    }
};
