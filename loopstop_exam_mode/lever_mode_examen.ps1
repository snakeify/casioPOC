# lever_mode_examen.ps1
# -----------------------------------------------------------------------------
# Veilleur USB pour la Casio Graph 35+E II : desactive le mode examen tout seul
# quand on branche la calc au PC.
#
# Comment ca marche :
#   La calc quitte le mode examen quand elle est branchee a un vrai PC en
#   mode Cle USB et que le PC ecrit sur son lecteur. Ce script tourne en
#   boucle ; des qu'il voit la calc en Cle USB, il fait l'echange :
#     1. cree le dossier _CIATMP1
#     2. le supprime
#     3. change le NOMBRE de ses dossiers _CIA_<date-heure> sur la calc :
#        1 -> 2 la fois d'apres, puis 2 -> 1, puis 1 -> 2... (0 -> 1 au debut)
#   La LED d'examen s'eteint quand on debranche (ou ejecte) la calc.
#   Il faut un changement entre le branchement et le debranchement : la calc
#   compare les deux. Meme nombre de dossiers avec un autre nom, ou retour a
#   zero : le mode examen reste (teste sur la vraie calc). Il y a toujours au
#   moins un dossier, jamais plus de deux, rien ne s'empile.
#   Il ne touche a rien d'autre : seulement ses propres dossiers (vides).
#   Une seule fois par branchement.
#
# Seule etape a la main : quand on branche, choisir "Cle USB" sur la calc.
# La LED d'examen s'eteint : la sortie du mode examen se voit, rien n'est cache.
#
# Lancer :   powershell -ExecutionPolicy Bypass -File lever_mode_examen.ps1
# Test :     ajouter -UneFois pour s'arreter apres le premier echange.
# -----------------------------------------------------------------------------

param([switch]$UneFois)

$VID        = '07CF'      # Casio
$PID_CALCIA = '6101'      # mode CalcIA (add-in)
$PID_FLASH  = '6102'      # mode Cle USB (stockage de masse)
$TMP        = '_CIATMP1'
# Les seuls dossiers que le script a le droit d'enlever : les siens
$A_MOI      = '^_CIA(TMP[12]|_\d{12})$'

$etat = 'init'
$fini = $false

function Get-CasioLetter {
    # 1) le disque USB dont le nom contient CASIO
    try {
        $d = Get-Disk -ErrorAction Stop | Where-Object {
            $_.BusType -eq 'USB' -and $_.FriendlyName -match 'CASIO'
        } | Select-Object -First 1
        if ($d) {
            $p = Get-Partition -DiskNumber $d.Number -ErrorAction SilentlyContinue |
                 Where-Object { $_.DriveLetter } | Select-Object -First 1
            if ($p) { return [string]$p.DriveLetter }
        }
    } catch {}
    # 2) repli : un volume amovible minuscule (la calc fait ~3 Mo)
    try {
        $v = Get-Volume -ErrorAction Stop | Where-Object {
            $_.DriveType -eq 'Removable' -and $_.DriveLetter -and $_.Size -gt 0 -and $_.Size -lt 8MB
        } | Select-Object -First 1
        if ($v) { return [string]$v.DriveLetter }
    } catch {}
    return $null
}

function Invoke-Echange([string]$lettre) {
    $racine = "${lettre}:\"
    $un     = Join-Path $racine $TMP
    try {
        # Un reste d'echange interrompu
        if (Test-Path $un) { Remove-Item $un -Recurse -Force -ErrorAction Stop }
        # Ses dossiers de la derniere fois (les siens seulement, vides), du plus
        # ancien au plus recent
        $avant = @(Get-ChildItem $racine -Directory -Force -ErrorAction Stop |
            Where-Object { $_.Name -match $A_MOI -and
                           -not (Get-ChildItem $_.FullName -Force -ErrorAction SilentlyContinue) } |
            Sort-Object Name)

        # La procedure : poser un dossier, le supprimer...
        New-Item -ItemType Directory -Path $un -ErrorAction Stop | Out-Null
        Write-VolumeCache $lettre
        Start-Sleep -Seconds 1
        Remove-Item $un -ErrorAction Stop
        Write-VolumeCache $lettre
        Start-Sleep -Seconds 1

        # ...puis changer le NOMBRE de dossiers entre le branchement et le
        # debranchement (teste sur la vraie calc). Ni le meme nombre avec un
        # autre nom, ni un retour a zero ne desactivent le mode examen : la calc
        # compare ce qu'elle voit au debranchement avec ce qu'elle avait au
        # branchement. On alterne donc 1 dossier -> 2 -> 1 -> 2..., il y en a
        # toujours au moins un, et rien ne s'empile.
        if ($avant.Count -lt 2) {
            $nouveau = Join-Path $racine ('_CIA_' + (Get-Date).ToString('yyMMddHHmmss'))
            New-Item -ItemType Directory -Path $nouveau -ErrorAction Stop | Out-Null
            $script:resume = "dossiers sur la calc : $($avant.Count) -> $($avant.Count + 1)"
        } else {
            $avant | Select-Object -First ($avant.Count - 1) |
                ForEach-Object { Remove-Item $_.FullName -Force -ErrorAction Stop }
            $script:resume = "dossiers sur la calc : $($avant.Count) -> 1"
        }
        Write-VolumeCache $lettre
        return $true
    } catch {
        Write-Host "      Echec : $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

Write-Host ""
Write-Host "Veilleur mode examen - Graph 35+E II" -ForegroundColor Cyan
Write-Host "Branche ta calc et choisis Cle USB. Ctrl+C pour arreter." -ForegroundColor DarkGray
Write-Host ""

while ($true) {
    $dev = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
           Where-Object { $_.InstanceId -match "VID_$VID" } | Select-Object -First 1

    if (-not $dev)                                    { $nouvel = 'absent' }
    elseif ($dev.InstanceId -match "PID_$PID_FLASH")  { $nouvel = 'flash' }
    elseif ($dev.InstanceId -match "PID_$PID_CALCIA") { $nouvel = 'calcia' }
    else                                              { $nouvel = 'autre' }

    if ($nouvel -ne $etat) {
        $etat = $nouvel
        $h = (Get-Date).ToString('HH:mm:ss')
        switch ($etat) {
            'absent' { Write-Host "[$h] Aucune calc branchee." -ForegroundColor DarkGray }
            'calcia' {
                Write-Host "[$h] Calc branchee en mode CalcIA : je n'y touche pas." -ForegroundColor DarkGray
            }
            'autre' {
                Write-Host "[$h] Calc branchee ($($dev.InstanceId))." -ForegroundColor Yellow
                Write-Host "      Choisis Cle USB sur la calc."
            }
            'flash' {
                Write-Host "[$h] Calc en Cle USB, j'attends le lecteur..." -ForegroundColor Green
                $lettre = $null
                for ($i = 0; $i -lt 20 -and -not $lettre; $i++) {
                    $lettre = Get-CasioLetter
                    if (-not $lettre) { Start-Sleep -Milliseconds 500 }
                }
                if (-not $lettre) {
                    Write-Host "      Lecteur introuvable, je reessaie..." -ForegroundColor Yellow
                    Start-Sleep -Seconds 3
                    $etat = 'init'     # retente tant que la calc reste branchee
                } elseif (Invoke-Echange $lettre) {
                    Write-Host "      Echange fait sur ${lettre}: ($script:resume)" -ForegroundColor Green
                    Write-Host "      Tu peux debrancher la calc."
                    Write-Host "      Le mode examen se desactive au debranchement (la LED s'eteint)."
                    if ($UneFois) { $fini = $true }
                } else {
                    Start-Sleep -Seconds 3
                    $etat = 'init'     # l'echange a echoue : on retente
                }
            }
        }
    }

    if ($fini) { break }   # (un break dans le switch ne sortirait que du switch)
    Start-Sleep -Milliseconds 1200
}
