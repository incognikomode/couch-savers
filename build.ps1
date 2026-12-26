# Builds build\CouchSavers.msix (signed) and, with -Preview, build\preview.png
param([switch]$Preview)
$ErrorActionPreference = 'Stop'; Set-Location $PSScriptRoot
$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -all -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath | Select-Object -First 1
$vc = "$vs\VC\Auxiliary\Build\vcvars64.bat"; $kit = "${env:ProgramFiles(x86)}\Windows Kits\10\bin\10.0.26100.0\x64"
New-Item -ItemType Directory -Force build\gen, build\pkg\Assets | Out-Null

$shaders = @('VS') + @('Starfield', 'Aurora', 'Rain', 'Lava', 'Tunnel', 'Fireworks', 'Plasma', 'Kaleido')
$bad = $shaders | ForEach-Object -ThrottleLimit 5 -Parallel {
    $prof = if ($_ -eq 'VS') { 'vs_4_0' } else { 'ps_4_0' }; $file = if ($_ -eq 'VS') { 'vs' } else { $_ }
    $o = & "$using:kit\fxc.exe" /nologo /O3 /T $prof /E $_ /Vn "g_$_" /Fh "$using:PSScriptRoot\build\gen\$file.h" "$using:PSScriptRoot\src\savers.hlsl" 2>&1
    if ($LASTEXITCODE) { "$_`: $o" }
}
if ($bad) { throw ($bad -join "`n") }

$cl = 'cl /nologo /std:c++20 /O2 /EHsc /MT /W3 /DNOMINMAX /Ibuild\gen'
$jobs = @("$cl /DUNICODE /D_UNICODE /DWINAPI_FAMILY=WINAPI_FAMILY_APP /Fobuild\app.obj src\app.cpp /Fe:build\pkg\CouchSavers.exe /link /SUBSYSTEM:WINDOWS /APPCONTAINER /NODEFAULTLIB:libucrt.lib /DEFAULTLIB:ucrt.lib /NODEFAULTLIB:kernel32.lib /NODEFAULTLIB:ole32.lib /NODEFAULTLIB:oleaut32.lib WindowsApp.lib d3d11.lib dxgi.lib")
if ($Preview) { $jobs += "$cl /Fobuild\preview.obj tools\preview.cpp /Fe:build\preview.exe /link d3d11.lib windowsapp.lib" }
$res = $jobs | ForEach-Object -Parallel { Set-Location $using:PSScriptRoot; $bat = "build\job$([math]::Abs($_.GetHashCode())).bat"; Set-Content $bat "@call `"$using:vc`" >nul`r`n@$_`r`n@exit /b %errorlevel%"; $o = cmd /c $bat 2>&1; [pscustomobject]@{ Code = $LASTEXITCODE; Out = $o -join "`n" } }
$res | ForEach-Object { $_.Out }; if ($res | Where-Object Code) { throw 'compile failed' }

Add-Type -AssemblyName System.Drawing
foreach ($a in @('Store', 50, 50), @('Square44', 44, 44), @('Square150', 150, 150), @('Wide310', 310, 150), @('Splash', 620, 300)) {
    $b = [Drawing.Bitmap]::new($a[1], $a[2]); $g = [Drawing.Graphics]::FromImage($b); $g.SmoothingMode = 'AntiAlias'; $g.Clear([Drawing.Color]::FromArgb(5, 6, 15))
    $m = [math]::Min($a[1], $a[2]); $cx = $a[1] / 2; $cy = $a[2] / 2; $rnd = [Random]::new(7)
    foreach ($i in 1..46) { $an = $rnd.NextDouble() * 6.283; $r = $m * (.08 + .4 * $rnd.NextDouble()); $z = $m * .012 + $r * .05
        $br = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(255, 120 + $rnd.Next(130), 150 + $rnd.Next(100), 255)); $g.FillEllipse($br, [float]($cx + $r * [math]::Cos($an) - $z / 2), [float]($cy + $r * [math]::Sin($an) - $z / 2), [float]$z, [float]$z) }
    $b.Save("$PSScriptRoot\build\pkg\Assets\$($a[0]).png", [Drawing.Imaging.ImageFormat]::Png); $g.Dispose(); $b.Dispose()
}
Copy-Item package\AppxManifest.xml build\pkg\
& "$kit\makeappx.exe" pack /o /h SHA256 /d build\pkg /p build\CouchSavers.msix | Select-Object -Last 2; if ($LASTEXITCODE) { throw 'makeappx failed' }

$cert = Get-ChildItem Cert:\CurrentUser\My | Where-Object { $_.Subject -eq 'CN=HomeDev' -and $_.HasPrivateKey -and $_.NotAfter -gt (Get-Date) } | Select-Object -First 1
if (-not $cert) { $cert = New-SelfSignedCertificate -Type Custom -Subject 'CN=HomeDev' -KeyUsage DigitalSignature -FriendlyName 'Couch Savers sideload signing' -CertStoreLocation Cert:\CurrentUser\My -NotAfter (Get-Date).AddYears(5) -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}') }
Export-Certificate -Cert $cert -FilePath build\CouchSavers.cer | Out-Null
& "$kit\signtool.exe" sign /fd SHA256 /sha1 $cert.Thumbprint build\CouchSavers.msix; if ($LASTEXITCODE) { throw 'signing failed' }

if ($Preview) { & build\preview.exe build\preview.bmp 20; $i = [Drawing.Image]::FromFile("$PSScriptRoot\build\preview.bmp"); $i.Save("$PSScriptRoot\build\preview.png", [Drawing.Imaging.ImageFormat]::Png); $i.Dispose(); Remove-Item build\preview.bmp }
Get-Item build\CouchSavers.msix | ForEach-Object { "$($_.FullName) $([math]::Round($_.Length / 1KB)) KB" }
