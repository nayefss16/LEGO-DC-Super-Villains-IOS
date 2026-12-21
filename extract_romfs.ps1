param(
    [Parameter(Mandatory=$false)]
    [string]$NspPath = "C:\Users\naif\Downloads\LEGO DC Super-Villains SWITCH NSP BASE GAME\LEGO DC Super-Villains SWITCH NSP BASE GAME\LEGO DC Super-Villains [010070D009FEC800][v0].nsp",

    [Parameter(Mandatory=$false)]
    [string]$KeysPath = "C:\Users\naif\Downloads\LEGO DC Super-Villains SWITCH NSP BASE GAME\LEGO DC Super-Villains SWITCH NSP BASE GAME\prod.keys",

    [Parameter(Mandatory=$false)]
    [string]$UpdateNspPath = "-",

    [Parameter(Mandatory=$false)]
    [string]$ExtractorPath = ".\nx_extract.exe",

    [Parameter(Mandatory=$false)]
    [string]$OutDir = ".\romfs_out",

    [Parameter(Mandatory=$false)]
    [string]$ExpectedIdentity = ""
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $ExtractorPath)) {
    Write-Error "nx_extract.exe not found at '$ExtractorPath'. Download it from your GitHub Release and place it beside this script."
    exit 1
}
if (-not (Test-Path $NspPath)) {
    Write-Error "NSP file not found at '$NspPath'."
    exit 1
}
if (-not (Test-Path $KeysPath)) {
    Write-Error "prod.keys not found at '$KeysPath'."
    exit 1
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

Write-Host "=== [1/3] Checking NSP keys and contents ===" -ForegroundColor Cyan
& $ExtractorPath $KeysPath --contents $NspPath
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "`n=== [2/3] Extracting RomFS.img (this takes ~1-3 minutes for ~11.7 GB) ===" -ForegroundColor Cyan
& $ExtractorPath $KeysPath $NspPath $UpdateNspPath $OutDir --romfs-image
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$rawImg = Join-Path $OutDir "RomFS.img"
$finalImg = Join-Path $OutDir "romfs.img"
if (-not (Test-Path $rawImg)) {
    Write-Error "Expected output image '$rawImg' was not created."
    exit 1
}
# Ensure lowercase filename expected by iOS Documents/romfs.img
if ($rawImg -ne $finalImg) {
    Move-Item -Force $rawImg $finalImg
}

Write-Host "`n=== [3/3] Computing DMROMFSID1 identity (matches nxnative romfs_image.py) ===" -ForegroundColor Cyan
Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Text;

public static class DmRomfsId {
    public static string Compute(string path) {
        using (var fs = File.OpenRead(path)) {
            long fileSize = fs.Length;
            byte[] head = new byte[32];
            if (fs.Read(head, 0, 32) != 32) throw new Exception("Invalid RomFS image header");
            string magic = Encoding.ASCII.GetString(head, 0, 8);
            ulong ioff = BitConverter.ToUInt64(head, 8);
            ulong isz = BitConverter.ToUInt64(head, 16);
            if (magic != "DMROMFS1" || ioff < 32 || ioff > (ulong)fileSize || isz != (ulong)fileSize - ioff) {
                throw new Exception("Incomplete or invalid DMROMFS1 image");
            }

            ulong h = 0xcbf29ce484222325UL;
            const ulong prime = 0x100000001b3UL;

            // Mix 32-byte header (4 x u64)
            for (int i = 0; i < 32; i += 8) {
                ulong w = BitConverter.ToUInt64(head, i);
                h = unchecked((h ^ w) * prime);
            }

            fs.Seek((long)ioff, SeekOrigin.Begin);
            ulong left = isz;
            byte[] buf = new byte[8 * 1024 * 1024];
            byte[] rest = new byte[0];

            while (left > 0) {
                int toRead = (int)Math.Min(left, (ulong)buf.Length);
                int got = fs.Read(buf, 0, toRead);
                if (got <= 0) throw new Exception("Unexpected EOF reading index");
                left -= (ulong)got;

                byte[] chunk = new byte[rest.Length + got];
                Buffer.BlockCopy(rest, 0, chunk, 0, rest.Length);
                Buffer.BlockCopy(buf, 0, chunk, rest.Length, got);

                int keep = left > 0 ? (chunk.Length % 8) : 0;
                int mainLen = chunk.Length - keep;
                rest = new byte[keep];
                if (keep > 0) Buffer.BlockCopy(chunk, mainLen, rest, 0, keep);

                int paddedLen = mainLen;
                if (left == 0 && (paddedLen % 8) != 0) {
                    int pad = 8 - (paddedLen % 8);
                    Array.Resize(ref chunk, paddedLen + pad);
                    paddedLen += pad;
                }

                for (int i = 0; i < paddedLen; i += 8) {
                    ulong w = BitConverter.ToUInt64(chunk, i);
                    h = unchecked((h ^ w) * prime);
                }
            }

            return string.Format("DMROMFSID1 title=- version=- build=- size={0} index={1:x16}", fileSize, h);
        }
    }
}
"@

$computed = [DmRomfsId]::Compute((Resolve-Path $finalImg).Path)
Write-Host "Output file : $((Resolve-Path $finalImg).Path)" -ForegroundColor Green
Write-Host "Identity    : $computed" -ForegroundColor Green

if ($ExpectedIdentity -ne "") {
    if ($computed -match 'size=(\d+)\s+index=([0-9a-f]+)') {
        $cSize = $Matches[1]; $cIdx = $Matches[2]
    }
    if ($ExpectedIdentity -match 'size=(\d+)\s+index=([0-9a-f]+)') {
        $eSize = $Matches[1]; $eIdx = $Matches[2]
        if ($cSize -eq $eSize -and $cIdx -eq $eIdx) {
            Write-Host "`n[OK] Identity MATCHES the GitHub Actions IPA build!" -ForegroundColor Green
        } else {
            Write-Warning "Identity MISMATCH! Expected size=$eSize index=$eIdx, got size=$cSize index=$cIdx"
        }
    }
}

Write-Host "`nNext step: Copy '$((Resolve-Path $finalImg).Path)' into the LEGO DC Super-Villains app's 'Documents' folder on your iPhone 17 (via Apple Devices / iTunes / 3uTools / iMazing)." -ForegroundColor Yellow
