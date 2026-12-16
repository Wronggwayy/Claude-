<#
  Neon Fidelity - analyse de l'écran
  Lit la fiche technique (EDID) de vos écrans : résolution native,
  fréquence maximale, HDR, luminosité, OLED. Compare au mode actuel de
  Windows et recommande les réglages de Cyberpunk 2077 pour une
  RTX 4070 Ti SUPER. Indépendant de la langue de Windows.

  Lecture seule : ne modifie rien sur le PC.
  Lancement : double-cliquez sur ecran.bat (ou, dans PowerShell :
  powershell -ExecutionPolicy Bypass -File .\ecran.ps1)

  Test hors ligne : -EdidFile <a.bin>,<b.bin> -Courant 2560x1440@165 [-TestPrincipal 2]
#>
param(
    [string[]]$EdidFile,
    [string]$Courant,
    [int]$TestPrincipal = 0
)

$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------
#  Décodage EDID (bloc de base + extension CTA-861)
# ---------------------------------------------------------------------
function Read-Dtd([byte[]]$e, [int]$o) {
    $pclk = (([int]$e[$o + 1] -shl 8) -bor $e[$o]) * 10000
    $hA = $e[$o + 2] -bor (([int]$e[$o + 4] -band 0xF0) -shl 4)
    $hB = $e[$o + 3] -bor (([int]$e[$o + 4] -band 0x0F) -shl 8)
    $vA = $e[$o + 5] -bor (([int]$e[$o + 7] -band 0xF0) -shl 4)
    $vB = $e[$o + 6] -bor (([int]$e[$o + 7] -band 0x0F) -shl 8)
    if ($pclk -eq 0 -or $hA -eq 0 -or $vA -eq 0) { return $null }
    [pscustomobject]@{ W = [int]$hA; H = [int]$vA; Hz = [int][math]::Round($pclk / (($hA + $hB) * ($vA + $vB))) }
}

function Read-Edid([byte[]]$e) {
    if (-not $e -or $e.Length -lt 128 -or $e[0] -ne 0 -or $e[1] -ne 0xFF -or $e[7] -ne 0) { return $null }
    $info = [ordered]@{ Nom = $null; Fabricant = $null; Natif = $null; MaxHz = 0
                        Pq = $false; Hlg = $false; LumMax = $null; LumFall = $null; LumMin = $null
                        Actuel = $null; Principal = $null }

    $m = ([int]$e[8] -shl 8) -bor $e[9]
    $info.Fabricant = -join @([char](64 + (($m -shr 10) -band 31)), [char](64 + (($m -shr 5) -band 31)), [char](64 + ($m -band 31)))

    $timings = @()
    foreach ($o in 54, 72, 90, 108) {
        if ($e[$o] -ne 0 -or $e[$o + 1] -ne 0) {
            $t = Read-Dtd $e $o
            if ($t) { $timings += $t }
        } else {
            $tag = $e[$o + 3]
            if ($tag -eq 0xFC) {
                $info.Nom = ([Text.Encoding]::ASCII.GetString($e, $o + 5, 13) -split "`n")[0].Trim()
            } elseif ($tag -eq 0xFD) {
                $max = [int]$e[$o + 6]
                if ($e[$o + 4] -band 0x02) { $max += 255 }
                $info.MaxHz = [math]::Max($info.MaxHz, $max)
            }
        }
    }
    if ($timings.Count -gt 0) { $info.Natif = $timings[0] }   # 1er DTD = mode préféré (natif)

    $ext = [int]$e[126]
    for ($b = 1; $b -le $ext -and ($b + 1) * 128 -le $e.Length; $b++) {
        $s = $b * 128
        if ($e[$s] -ne 0x02) { continue }                     # extension CTA-861 uniquement
        $d = [int]$e[$s + 2]
        $i = $s + 4
        while ($d -gt 4 -and $i -lt $s + $d) {
            $tagCode = $e[$i] -shr 5
            $len = $e[$i] -band 0x1F
            if ($tagCode -eq 7 -and $len -ge 3 -and $e[$i + 1] -eq 6) {   # bloc HDR Static Metadata
                $eotf = $e[$i + 2]
                $info.Pq  = [bool]($eotf -band 0x04)
                $info.Hlg = [bool]($eotf -band 0x08)
                if ($len -ge 4) { $info.LumMax  = 50 * [math]::Pow(2, $e[$i + 4] / 32) }
                if ($len -ge 5) { $info.LumFall = 50 * [math]::Pow(2, $e[$i + 5] / 32) }
                if ($len -ge 6 -and $info.LumMax) { $info.LumMin = $info.LumMax * [math]::Pow($e[$i + 6] / 255, 2) / 100 }
            }
            $i += 1 + $len
        }
        if ($d -ge 4) {
            for ($o = $s + $d; $o + 18 -le $s + 127; $o += 18) {      # DTD supplémentaires
                if ($e[$o] -eq 0 -and $e[$o + 1] -eq 0) { break }
                $t = Read-Dtd $e $o
                if ($t) { $timings += $t }
            }
        }
    }
    if ($info.Natif) {
        foreach ($t in $timings) {
            if ($t.W -eq $info.Natif.W -and $t.H -eq $info.Natif.H) { $info.MaxHz = [math]::Max($info.MaxHz, $t.Hz) }
        }
    }
    return [pscustomobject]$info
}

# ---------------------------------------------------------------------
#  Collecte sur le PC
# ---------------------------------------------------------------------
# Mode actuel de chaque écran et écran principal, lus directement auprès de
# Windows (EnumDisplayDevices / EnumDisplaySettings).
$NfDisplaysCs = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class NfDisplays {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct DISPLAY_DEVICE {
        public int cb;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceString;
        public int StateFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceID;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceKey;
    }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct DEVMODE {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
        public short dmSpecVersion; public short dmDriverVersion; public short dmSize; public short dmDriverExtra;
        public int dmFields;
        public int dmPositionX; public int dmPositionY; public int dmDisplayOrientation; public int dmDisplayFixedOutput;
        public short dmColor; public short dmDuplex; public short dmYResolution; public short dmTTOption; public short dmCollate;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
        public short dmLogPixels; public int dmBitsPerPel; public int dmPelsWidth; public int dmPelsHeight;
        public int dmDisplayFlags; public int dmDisplayFrequency;
        public int dmICMMethod; public int dmICMIntent; public int dmMediaType; public int dmDitherType;
        public int dmReserved1; public int dmReserved2; public int dmPanningWidth; public int dmPanningHeight;
    }
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool EnumDisplayDevices(string lpDevice, int iDevNum, ref DISPLAY_DEVICE dd, int dwFlags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool EnumDisplaySettings(string deviceName, int modeNum, ref DEVMODE dm);

    // Une ligne par écran actif : idInterface|largeur|hauteur|Hz|principal(0/1)|orientation
    public static string[] List() {
        List<string> res = new List<string>();
        for (int i = 0; i < 64; i++) {
            DISPLAY_DEVICE dd = new DISPLAY_DEVICE();
            dd.cb = Marshal.SizeOf(typeof(DISPLAY_DEVICE));
            if (!EnumDisplayDevices(null, i, ref dd, 0)) break;
            if ((dd.StateFlags & 1) == 0) continue;               // relié au bureau
            DEVMODE dm = new DEVMODE();
            dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
            if (!EnumDisplaySettings(dd.DeviceName, -1, ref dm)) continue;   // réglages actuels
            int primary = ((dd.StateFlags & 4) != 0) ? 1 : 0;
            for (int j = 0; j < 16; j++) {
                DISPLAY_DEVICE mon = new DISPLAY_DEVICE();
                mon.cb = Marshal.SizeOf(typeof(DISPLAY_DEVICE));
                if (!EnumDisplayDevices(dd.DeviceName, j, ref mon, 1)) break;   // nom d'interface
                if ((mon.StateFlags & 1) == 0) continue;
                res.Add(mon.DeviceID + "|" + dm.dmPelsWidth + "|" + dm.dmPelsHeight + "|" +
                        dm.dmDisplayFrequency + "|" + primary + "|" + dm.dmDisplayOrientation);
            }
        }
        return res.ToArray();
    }
}
'@

function Get-LiveDisplays {
    $live = @{}
    try {
        if (-not ('NfDisplays' -as [type])) { Add-Type -TypeDefinition $NfDisplaysCs }
        foreach ($line in [NfDisplays]::List()) {
            $p = $line -split '\|'
            # \\?\DISPLAY#ACR0A2B#5&2b4&0&UID4352#{...}  ->  DISPLAY\ACR0A2B\5&2b4&0&UID4352
            if ($p[0] -match 'DISPLAY#([^#]+)#([^#]+)#') {
                $w = [int]$p[1]; $h = [int]$p[2]
                if ([int]$p[5] -eq 1 -or [int]$p[5] -eq 3) { $t = $w; $w = $h; $h = $t }   # écran pivoté
                $live["DISPLAY\$($Matches[1])\$($Matches[2])"] = [pscustomobject]@{
                    W = $w; H = $h; Hz = [int]$p[3]; Principal = ($p[4] -eq '1'); Pivote = ([int]$p[5] % 2 -eq 1) }
            }
        }
    } catch { }
    return $live
}

function Get-Monitors {
    $list = @()
    $live = Get-LiveDisplays
    $modes = @{}
    try {
        foreach ($sm in Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorListedSupportedSourceModes) {
            $modes[$sm.InstanceName] = $sm.MonitorSourceModes
        }
    } catch { }
    foreach ($id in Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorID) {
        $inst = $id.InstanceName -replace '_\d+$', ''
        $key = "HKLM:\SYSTEM\CurrentControlSet\Enum\$inst\Device Parameters"
        $edid = $null
        try { $edid = (Get-ItemProperty -LiteralPath $key -Name EDID).EDID } catch { }
        $info = Read-Edid $edid
        if (-not $info) { continue }
        if ($live.ContainsKey($inst)) {
            $info.Actuel = $live[$inst]
            $info.Principal = $live[$inst].Principal
        }
        if (-not $info.Nom -and $id.UserFriendlyName) {
            $info.Nom = (-join ($id.UserFriendlyName | Where-Object { $_ } | ForEach-Object { [char]$_ })).Trim()
        }
        # Fréquence max à la résolution native, d'après la liste de modes de Windows
        # (couvre les modes haute fréquence décrits hors du bloc de base).
        $ml = $modes[$id.InstanceName]
        if ($ml -and $info.Natif) {
            foreach ($mo in $ml) {
                if ($mo.HorizontalActivePixels -eq $info.Natif.W -and $mo.VerticalActivePixels -eq $info.Natif.H -and $mo.VerticalRefreshRateDenominator) {
                    $hz = [int][math]::Round($mo.VerticalRefreshRateNumerator / $mo.VerticalRefreshRateDenominator)
                    $info.MaxHz = [math]::Max($info.MaxHz, $hz)
                }
            }
        }
        $list += $info
    }
    return $list
}

function Get-CurrentMode {
    try {
        $vc = Get-CimInstance Win32_VideoController |
              Where-Object { $_.CurrentHorizontalResolution } |
              Sort-Object { $_.Name -notmatch 'NVIDIA' } | Select-Object -First 1
        if ($vc) {
            return [pscustomobject]@{ W = [int]$vc.CurrentHorizontalResolution; H = [int]$vc.CurrentVerticalResolution
                                      Hz = [int]$vc.CurrentRefreshRate; Carte = $vc.Name }
        }
    } catch { }
    return $null
}

# ---------------------------------------------------------------------
#  Recommandations (RTX 4070 Ti SUPER)
# ---------------------------------------------------------------------
function Get-Recommendation($d, $actuel, [int]$Cores) {
    $r = [System.Collections.Generic.List[string]]::new()
    $nat = $d.Natif
    if (-not $nat) { $r.Add('Résolution native introuvable dans l''EDID.'); return $r }
    $hz = [math]::Max($d.MaxHz, $nat.Hz)

    if ($actuel) {
        if ($actuel.W -ne $nat.W -or $actuel.H -ne $nat.H) {
            $r.Add("ATTENTION : Windows est en $($actuel.W)x$($actuel.H) alors que l'écran est en $($nat.W)x$($nat.H) natif. Passez en résolution native.")
        }
        if ($actuel.Hz -gt 0 -and $actuel.Hz -lt $hz - 1) {
            $r.Add("ATTENTION : l'écran tourne à $($actuel.Hz) Hz alors qu'il monte à $hz Hz. Paramètres > Affichage > Affichage avancé > Fréquence d'actualisation (câble DisplayPort ou HDMI 2.1).")
        }
    }

    $px = $nat.W * $nat.H
    $fg = $hz -ge 100
    $fgTxt = if ($fg) { ' + Frame Generation' } else { '' }
    if ($px -le 2100000)     { $rendu = "Path tracing (RT Overdrive), DLAA ou DLSS Qualité$fgTxt" }
    elseif ($px -le 3800000) { $rendu = "Path tracing (RT Overdrive), DLSS Qualité$fgTxt" }
    elseif ($px -le 5100000) { $rendu = "Path tracing (RT Overdrive), DLSS Équilibré$fgTxt" }
    elseif ($px -le 8400000) { $rendu = "Path tracing, DLSS Performance$fgTxt (ou RT Ultra, DLSS Qualité$fgTxt pour plus de netteté)" }
    else                     { $rendu = "RT Ultra, DLSS Performance$fgTxt" }
    $r.Add("Rendu : $rendu ; Ray Reconstruction activée ; textures Hautes (16 Go suffisent).")
    if (-not $fg) { $r.Add("Frame Generation : peu utile à $hz Hz (latence ajoutée pour peu de gain). Visez 60 FPS stables sans elle.") }

    if ($hz -ge 75) {
        $cap = [math]::Floor($hz - ($hz * $hz) / 3600)
        $r.Add("Synchro : G-Sync activé + V-Sync activé dans le Panneau NVIDIA, V-Sync désactivé en jeu, Reflex activé. Limite de FPS : $cap (posée d'elle-même par Reflex + V-Sync).")
    } else {
        $r.Add("Synchro : V-Sync activée en jeu ou limite à $hz FPS ; Reflex activé.")
    }

    $oled = ($null -ne $d.LumMin) -and ($d.LumMin -le 0.0005)
    $peak = if ($d.LumMax) { [int][math]::Round($d.LumMax) } else { $null }
    if ($d.Pq -and $peak -and ($peak -ge 600 -or $oled)) {
        $pw = [math]::Min(200, [math]::Max(100, [math]::Round($peak / 5 / 10) * 10))
        $type = if ($oled) { "OLED, $peak nits" } else { "$peak nits" }
        $r.Add("HDR : recommandé ($type). En jeu : mode HDR10 scRGB, Luminosité maximale = $peak, Blanc papier = $pw (vers 100 dans une pièce sombre), Point médian du tone mapping = 2.0.")
        $r.Add('HDR : vérifiez que « Utiliser le HDR » est activé dans Paramètres Windows > Affichage, et lancez une fois l''application « Windows HDR Calibration ».')
    } elseif ($d.Pq -and $peak) {
        $r.Add("HDR : écran limité à ~$peak nits (type HDR400). Le SDR est généralement plus fidèle ; si vous essayez le HDR : Luminosité maximale = $peak, Blanc papier = 100.")
    } elseif ($d.Pq) {
        $r.Add('HDR : supporté mais luminosité non indiquée par l''écran. Lancez « Windows HDR Calibration » et reprenez sa luminosité maximale dans le jeu.')
    } else {
        $r.Add('HDR : non supporté, jouez en SDR (luminosité du jeu par défaut).')
    }

    $mods = 'base + raytracing'
    if ($Cores -ge 8) { $mods += ' + pop-in' }
    elseif ($Cores -gt 0) { $mods += " (pop-in déconseillé : $Cores coeurs CPU)" }
    $r.Add("Modules Neon Fidelity : $mods.")
    return $r
}

# ---------------------------------------------------------------------
if ($EdidFile) {
    $monitors = @($EdidFile | ForEach-Object { Read-Edid ([IO.File]::ReadAllBytes((Resolve-Path $_).Path)) } | Where-Object { $_ })
} else {
    $monitors = @(Get-Monitors)
}
$actuel = $null
if ($Courant -match '^(\d+)x(\d+)@(\d+)$') {
    $actuel = [pscustomobject]@{ W = [int]$Matches[1]; H = [int]$Matches[2]; Hz = [int]$Matches[3]; Carte = '(test)' }
} elseif (-not $EdidFile) {
    $actuel = Get-CurrentMode
}
$cores = 0
if (-not $EdidFile) {
    try { $cores = [int](Get-CimInstance Win32_Processor | Measure-Object -Property NumberOfCores -Sum).Sum } catch { }
}

$out = [System.Collections.Generic.List[string]]::new()
$out.Add('=== Neon Fidelity - analyse écran (RTX 4070 Ti SUPER) ===')
# Mode de test : -Courant s'applique à l'écran principal simulé (ou au seul écran).
if ($EdidFile -and $actuel) {
    $idx = if ($TestPrincipal -gt 0) { $TestPrincipal } else { 1 }
    for ($k = 0; $k -lt $monitors.Count; $k++) {
        $monitors[$k].Principal = ($k + 1 -eq $idx)
        if ($k + 1 -eq $idx) { $monitors[$k].Actuel = $actuel }
    }
}
# Repli si Windows n'a pas répondu écran par écran : Win32_VideoController ne
# donne qu'un mode par carte, fiable seulement avec un seul écran.
$parEcran = @($monitors | Where-Object { $_.Actuel }).Count -gt 0
if (-not $parEcran -and $monitors.Count -eq 1 -and $actuel) { $monitors[0].Actuel = $actuel }
if ($monitors.Count -eq 0) { $out.Add('Aucun écran lisible trouvé (EDID absent).') }
# Écran de jeu conseillé : on écarte les petits écrans d'appoint (bandeaux,
# écrans de boîtier, < 900 px de haut), puis fréquence max, puis définition.
$jeu = $null
if ($monitors.Count -gt 1) {
    $cands = @($monitors | Where-Object { $_.Natif -and $_.Natif.H -ge 900 })
    if ($cands.Count -eq 0) { $cands = @($monitors | Where-Object { $_.Natif }) }
    $jeu = $cands | Sort-Object @{ Expression = { [math]::Max($_.MaxHz, $_.Natif.Hz) }; Descending = $true },
                                @{ Expression = { $_.Natif.W * $_.Natif.H }; Descending = $true } | Select-Object -First 1
    if ($jeu) {
        $nomJeu = if ($jeu.Nom) { $jeu.Nom } else { "l'écran $($jeu.Natif.W)x$($jeu.Natif.H)" }
        $prim = @($monitors | Where-Object { $_.Principal -eq $true }) | Select-Object -First 1
        $out.Add('')
        if ($prim -and [object]::ReferenceEquals($prim, $jeu)) {
            $out.Add("OK : $nomJeu est bien l'écran principal de Windows (Cyberpunk s'ouvrira dessus).")
        } elseif ($prim) {
            $nomPrim = if ($prim.Nom) { $prim.Nom } else { 'un autre écran' }
            $out.Add("ATTENTION : l'écran principal de Windows est $nomPrim, pas votre écran de jeu.")
            $out.Add("  Cyberpunk s'ouvre sur l'écran principal : Paramètres > Système > Écran, cliquez sur")
            $out.Add("  $nomJeu (bouton « Identifier » en cas de doute) puis cochez « Faire de cet écran l'écran principal ».")
        } else {
            $out.Add("À VÉRIFIER : Cyberpunk s'ouvre sur l'écran principal de Windows. Dans Paramètres > Système > Écran,")
            $out.Add("  cliquez sur $nomJeu : la case « Faire de cet écran l'écran principal » doit être cochée.")
        }
    }
}
$n = 0
foreach ($d in $monitors) {
    $n++
    $out.Add('')
    $nom = if ($d.Nom) { $d.Nom } else { 'écran sans nom' }
    $tagJeu = if ($jeu -and [object]::ReferenceEquals($d, $jeu)) { '  <== écran de jeu conseillé' } else { '' }
    $out.Add("--- Écran $n : $nom (fabricant $($d.Fabricant))$tagJeu")
    if ($d.Natif) { $out.Add("Natif     : $($d.Natif.W)x$($d.Natif.H), jusqu'à $([math]::Max($d.MaxHz, $d.Natif.Hz)) Hz") }
    $hdr = if ($d.Pq) { 'HDR10 (PQ) supporté' } else { 'pas de HDR10' }
    if ($d.Hlg) { $hdr += ', HLG' }
    $out.Add("HDR       : $hdr")
    if ($d.Actuel) {
        $w = "$($d.Actuel.W)x$($d.Actuel.H) @ $($d.Actuel.Hz) Hz"
        if ($d.Actuel.PSObject.Properties['Pivote'] -and $d.Actuel.Pivote) { $w += ', pivoté' }
        if ($d.Principal) { $w += ', écran principal' }
        $out.Add("Windows   : $w")
    }
    if ($d.LumMax) {
        $l = "max $([math]::Round($d.LumMax)) nits"
        if ($d.LumFall) { $l += ", plein écran $([math]::Round($d.LumFall)) nits" }
        if ($null -ne $d.LumMin) { $l += ", min $([math]::Round($d.LumMin, 4)) nits" }
        $out.Add("Luminance : $l")
    }
    $cmp = $d.Actuel
    $out.Add('Recommandations :')
    foreach ($line in (Get-Recommendation $d $cmp $cores)) { $out.Add("  - $line") }
}
if ($cores) { $out.Add(''); $out.Add("CPU : $cores coeurs physiques") }

$out | ForEach-Object { Write-Host $_ }
$dest = Join-Path $PSScriptRoot 'NeonFidelity-ecran.txt'
$out | Set-Content -LiteralPath $dest -Encoding UTF8
Write-Host ''
Write-Host "Résultat enregistré dans : $dest"
Write-Host 'Vous pouvez copier ce fichier dans la conversation pour un réglage plus fin.'
