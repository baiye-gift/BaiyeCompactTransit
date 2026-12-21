param([string]$Kanimal = 'C:\Users\54492\AppData\Local\Temp\kanimal-SE-1.3.31\kanimal-cli.exe', [string]$Python = 'python')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$name = 'baiye_compact_transit'
$layout = Get-Content -LiteralPath (Join-Path $root 'art/station-layout.json') -Raw | ConvertFrom-Json
$source = Join-Path $root "art/source/$name"
$dest = Join-Path $root "anim/assets/$name"
New-Item -ItemType Directory -Force $source,$dest,(Join-Path $root 'dist/verification') | Out-Null
Add-Type -AssemblyName System.Drawing
if(-not ('BaiyeSpritePacking' -as [type])) {
    Add-Type -ReferencedAssemblies @('System.Drawing.Common','System.Drawing.Primitives','System.Runtime') -TypeDefinition @'
using System.Drawing;
public static class BaiyeSpritePacking {
    // Orthographic projection of two curved panes rotating to the sides.
    public static Bitmap Glass(int step) {
        Bitmap b = new Bitmap(184,298);
        double theta = step * System.Math.PI / 12;
        double edge = System.Math.Sin(theta)*.92;
        for(int x=0;x<184;x++) {
            double u=System.Math.Abs(x-91.5)/92;
            if (u < edge) continue;
            double z=System.Math.Sqrt(1-u*u);
            int top=(int)(15*(1-z)), end=278+(int)(19*z);
            for(int y=top;y<=end;y++) {
                double h=(y-top)/(double)(end-top);
                double glint=System.Math.Max(0,1-System.Math.Pow((h-.26)/.215,2));
                double lower=System.Math.Max(0,1-System.Math.Pow((h-.79)/.16,2));
                Color c=Color.FromArgb(68+(int)(65*u*u),100,199,202);
                if(System.Math.Abs(u-.79-.032*glint)<.055*glint || System.Math.Abs(u-.85)<.037*lower)
                    c=Color.FromArgb(165,206,255,246);
                if(u-edge<.025) c=Color.FromArgb(165,28,64,68);
                if(y-top<2 || end-y<2 || u-edge<.012 || u>.98)
                    c=Color.FromArgb(220,212,255,246);
                b.SetPixel(x,y,c);
            }
        }
        return b;
    }
    public static Rectangle Bounds(Bitmap b) {
        int left=b.Width, top=b.Height, right=0, bottom=0;
        for(int y=0;y<b.Height;y++) for(int x=0;x<b.Width;x++) if(b.GetPixel(x,y).A>24) {
            if(x<left)left=x; if(y<top)top=y; if(x>right)right=x; if(y>bottom)bottom=y;
        }
        return Rectangle.FromLTRB(left,top,right+1,bottom+1);
    }
}
'@
}
function New-Sprite([int]$w,[int]$h) {
    return [System.Drawing.Bitmap]::new($w,$h,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
}
function Save-Sprite($bitmap,[string]$file) { $bitmap.Save((Join-Path $source $file),[System.Drawing.Imaging.ImageFormat]::Png); $bitmap.Dispose() }

# Mechanical sprite import/packing only; the generated source remains untouched.
$original = [System.Drawing.Bitmap]::new((Join-Path $root ('art/source/' + $layout.source)))
if($original.Width -ne 887 -or $original.Height -ne 1774){throw 'Recalibrate station source bounds'}
$bounds = [Drawing.Rectangle]::new(28,60,831,1710)
$body = New-Sprite 256 512
$g = [System.Drawing.Graphics]::FromImage($body)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
# Continuous underlap between sleeve rim and shoulders, behind the motor.
$g.DrawImage($original,[Drawing.Rectangle]::new(16,4,224,64),[Drawing.Rectangle]::new(304,102,276,48),[Drawing.GraphicsUnit]::Pixel)
$g.DrawImage($original,[Drawing.Rectangle]::new(16,482,224,25),[Drawing.Rectangle]::new(304,102,276,48),[Drawing.GraphicsUnit]::Pixel)
$g.DrawImage($original,[System.Drawing.Rectangle]::new(0,0,256,512),$bounds,[System.Drawing.GraphicsUnit]::Pixel)
# Register both sleeves to the native ~1.05 tile tube, independent of source padding.
foreach($pair in @(@(0,60,105,32),@(490,1699,71,22))){
    $g.DrawImage($original,[Drawing.Rectangle]::new(11,$pair[0],234,$pair[3]),[Drawing.Rectangle]::new(285,$pair[1],317,$pair[2]),[Drawing.GraphicsUnit]::Pixel)
}
$g.FillRectangle([Drawing.Brushes]::DarkSlateGray,84,65,84,18)
$g.FillRectangle([Drawing.Brushes]::Black,115,101,26,7)
# Leave the unselected arrow dim so the two directions are readable at low zoom.
$shade=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(156,29,50,64))
$g.FillRectangle($shade,218,72,22,38)
$shade.Dispose()
# Split the magnetic sleeves while leaving an uninterrupted guide behind them.
foreach($side in @(@('left',1,14),@('right',203,216))){
    $sleeve=$body.Clone([Drawing.Rectangle]::new($side[1],231,52,68),$body.PixelFormat)
    Save-Sprite $sleeve "clamp_$($side[0])_0.png"
    $rail=$body.Clone([Drawing.Rectangle]::new($side[1],183,52,30),$body.PixelFormat)
    $g.CompositingMode=[Drawing.Drawing2D.CompositingMode]::SourceCopy
    $g.SetClip([Drawing.Rectangle]::new($side[1],231,52,68))
    foreach($offset in 231,253,269){$g.DrawImageUnscaled($rail,$side[1],$offset)}
    $g.ResetClip()
    $g.CompositingMode=[Drawing.Drawing2D.CompositingMode]::SourceOver
    $rail.Dispose()
}
$g.Dispose(); $original.Dispose()
$frame=$body
$body=New-Sprite 256 512
$g=[Drawing.Graphics]::FromImage($body)
$g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
# Import the approved open cabin behind the existing rail and head assembly.
$cabin=[Drawing.Bitmap]::new((Join-Path $root 'art/source/cylinder-states.png'))
if($cabin.Width -ne 1536 -or $cabin.Height -ne 1024){throw 'Check cylinder atlas'}
$g.DrawImage($cabin,[Drawing.Rectangle]::new(32,115,192,332),[Drawing.Rectangle]::new(640,276,256,440),[Drawing.GraphicsUnit]::Pixel)
$cabin.Dispose()
$g.DrawImageUnscaled($frame,0,0)
$frame.Dispose(); $g.Dispose()
foreach($step in 0..6){Save-Sprite ([BaiyeSpritePacking]::Glass($step)) "glass_$step.png"}
$body.Save((Join-Path $source 'body_0.png'),[System.Drawing.Imaging.ImageFormat]::Png)
$icon = New-Sprite 128 128; $g=[System.Drawing.Graphics]::FromImage($icon)
$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$pane=[BaiyeSpritePacking]::Glass(0)
$g.DrawImage($body,34,3,60,105); $g.DrawImage($pane,42,31,44,61); $pane.Dispose(); $g.Dispose(); Save-Sprite $icon 'ui_0.png'; $body.Dispose()

# Lighting is separate from the cabin.
foreach($part in @('pole')) {
    $settings=$layout.$part
    $im=New-Sprite $settings.width $settings.height; $g=[System.Drawing.Graphics]::FromImage($im)
    $light=[System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(220,86,226,211))
    $g.FillRectangle($light,0,0,$settings.width,$settings.height)
    $g.Dispose(); $light.Dispose(); Save-Sprite $im "$($part)_glow_0.png"
}
foreach($file in @('door_0.png','foot_glow_0.png')) {
    $obsolete=Join-Path $source $file
    if(Test-Path -LiteralPath $obsolete){Remove-Item -LiteralPath $obsolete}
}
$fx=New-Sprite $layout.field.width $layout.field.height; $g=[System.Drawing.Graphics]::FromImage($fx)
$g.SmoothingMode=[System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$beam=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(248,112,255,247))
$g.FillPolygon($beam,[Drawing.Point[]]@([Drawing.Point]::new(5,0),[Drawing.Point]::new(10,32),[Drawing.Point]::new(5,64),[Drawing.Point]::new(0,32)))
$g.Dispose(); $beam.Dispose(); Save-Sprite $fx 'flux_0.png'
foreach($direction in @('up','down')) {
    $im=New-Sprite $layout.screen.width $layout.screen.height; $g=[System.Drawing.Graphics]::FromImage($im)
    $g.SmoothingMode=[System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $pen=[System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(245,86,226,211),3)
    $tip=if($direction -eq 'up'){3}else{$layout.screen.height-3}
    $tail=if($direction -eq 'up'){$layout.screen.height-3}else{3}
    $g.FillPolygon([Drawing.Brushes]::Aquamarine,[Drawing.Point[]]@(
        [Drawing.Point]::new(2,$tail),[Drawing.Point]::new(($layout.screen.width/2),$tip),[Drawing.Point]::new(($layout.screen.width-2),$tail)))
    $g.DrawLine($pen,3,$tail,($layout.screen.width/2),$tip)
    $g.DrawLine($pen,($layout.screen.width/2),$tip,($layout.screen.width-3),$tail)
    $g.Dispose(); $pen.Dispose(); Save-Sprite $im "arrow_$($direction)_0.png"
}
foreach($target in @('meter_target_0.png','wax_meter_target_0.png')) {
    $im=New-Sprite 2 2; $im.SetPixel(0,0,[System.Drawing.Color]::FromArgb(1,255,255,255)); Save-Sprite $im $target
}
foreach($kind in @('meter','wax_meter')) {
    $settings=$layout.$kind; $w=$settings.width; $h=$settings.height
    for($i=0;$i -le 50;$i++) {
        $im=New-Sprite $w $h; $g=[System.Drawing.Graphics]::FromImage($im)
        $color=if($kind -eq 'meter'){[System.Drawing.Color]::FromArgb(245,86,226,211)}else{[System.Drawing.Color]::FromArgb(235,227,188,91)}
        $brush=[System.Drawing.SolidBrush]::new($color)
        if($kind -eq "meter"){
            for($j=0;$j -lt 4;$j++){
                $amount=[Math]::Clamp($i*4/50.0-$j,0.0,1.0)
                if($amount -gt 0){$g.FillRectangle($brush,($j*27+2),1,[int][Math]::Ceiling(23*$amount),18)}
            }
        } elseif($settings.axis -eq 'horizontal') {
            $filled=[int][math]::Round($w*$i/50.0)
            if($filled -gt 0){$g.FillRectangle($brush,0,0,$filled,$h)}
        } else {
            $filled=[int][math]::Round($h*$i/50.0)
            if($filled -gt 0){$g.FillRectangle($brush,0,($h-$filled),$w,$filled)}
        }
        $brush.Dispose(); $g.Dispose(); Save-Sprite $im "$($kind)_$i.png"
    }
}
& $Python (Join-Path $PSScriptRoot 'write-scml.py')
if($LASTEXITCODE -ne 0){throw 'SCML generation failed'}
$env:DOTNET_ROLL_FORWARD='Major'
& $Kanimal kanim (Join-Path $source "$name.scml") -o $dest
if($LASTEXITCODE -ne 0){throw 'KAnim conversion failed'}
& (Join-Path $PSScriptRoot 'preview-anims.ps1')
& (Join-Path $PSScriptRoot 'preview-layout.ps1')
Write-Output "Built $dest"
