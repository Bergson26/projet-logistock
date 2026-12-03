# Charger dans le terminal depuis n'importe ou :
# . "C:\Users\Bergson Jean-Michel\Downloads\RNCP\projet-logistock\demo.ps1"
#
# PREREQUIS avant premiere demo (fait une seule fois) :
#   git tag failles-initiales
#   git push origin failles-initiales

$PROJET_DIR = "C:\Users\Bergson Jean-Michel\Downloads\RNCP\projet-logistock"
$SSH_KEY    = "C:\Users\Bergson Jean-Michel\.claude\logistock-key2"
$SERVEUR    = "5.222.4.157"
$BRANCHE    = "demo/faille-volontaire"

# ==============================================================
# CONNEXION ET UPLOAD
# ==============================================================

function cnx {
    ssh -i $SSH_KEY -o StrictHostKeyChecking=no ec2-user@$SERVEUR
}

function upload {
    scp -i $SSH_KEY "$PROJET_DIR\demo.sh" "$PROJET_DIR\cheatsheet-serveur.txt" "$PROJET_DIR\infra.txt" ec2-user@${SERVEUR}:~/projet-logistock/
    Write-Host "demo.sh, cheatsheet-serveur.txt et infra.txt uploades"
}

function cnxroot {
    ssh -i $SSH_KEY -o StrictHostKeyChecking=no root@$SERVEUR
}

# ==============================================================
# NAVIGATION ET OUVERTURE NAVIGATEUR
# ==============================================================

function goproj {
    Set-Location $PROJET_DIR
    Write-Host "Dossier : $PROJET_DIR"
}

function grafana {
    Start-Process "https://logistock-grafana.duckdns.org"
}

function actions {
    Start-Process "https://github.com/Bergson26/projet-logistock/actions"
}

function site {
    Start-Process "https://logistock.duckdns.org"
}

function cheat {
    Get-Content "$PROJET_DIR\cheatsheet-local.txt"
}

# ==============================================================
# VISUALISATION DES FICHIERS DU PROJET
# ==============================================================

function showdocker {
    # Image Python de base, COPY du code, pip install, port expose, commande de demarrage
    Get-Content "$PROJET_DIR\Dockerfile"
}

function showapp {
    # Code source de l'API Flask : 8 routes, metriques Prometheus, connexion SQLite
    Get-Content "$PROJET_DIR\app.py"
}

function showtest {
    # 16 tests unitaires : routes, injection SQL, metriques, securite
    Get-Content "$PROJET_DIR\test_app.py"
}

function showreq {
    # Dependances Python avec versions epinglees (principe de moindre surprise)
    Get-Content "$PROJET_DIR\requirements.txt"
}

function showworkflow {
    # Pipeline complet : 10 etapes dans l'ordre, 5 scanners, conditions de blocage, deploy
    Get-Content "$PROJET_DIR\.github\workflows\main.yml"
}

function showtrivy {
    # CVE ignorees volontairement avec justification ecrite (faux positifs documentes)
    Get-Content "$PROJET_DIR\.trivyignore"
}

function showgitleaks {
    # Fichiers exclus du scan de secrets et raison de chaque exclusion
    Get-Content "$PROJET_DIR\.gitleaks.toml"
}

function showalerts {
    # 5 regles d'alerte Prometheus : APIIndisponible, LatenceElevee, CPUEleve, RAMElevee, DisquePlein
    Get-Content "$PROJET_DIR\alerts.yml"
}

function showzap {
    # Regles ZAP DAST : FAIL sur headers manquants, IGNORE sur faux positifs API sans auth
    Get-Content "$PROJET_DIR\.zap\rules.tsv"
}

function showbandit {
    # Lancer Bandit SAST sur app.py : meme commande que le pipeline GitHub Actions
    Set-Location $PROJET_DIR
    python -m bandit -r app.py -lll -iii
}

function showgitignore {
    # Fichiers exclus du depot Git : .env ignore, mais backup.env NE L'EST PAS -> faille Trivy secrets
    Get-Content "$PROJET_DIR\.gitignore"
}

function showcompose {
    # Architecture Docker : 6 services, reseaux, volumes, variables d'environnement
    Get-Content "$PROJET_DIR\docker-compose.prod.yml"
}

function showbackup {
    # Script de sauvegarde : creation archive SQLite, upload B2, rotation 7 fichiers
    Get-Content "$PROJET_DIR\backup.sh"
}

function showterraform {
    # Infrastructure as Code AWS : instance EC2, Security Group, principe moindre privilege
    Get-Content "$PROJET_DIR\terraform\main.tf" 2>$null
    if (-not $?) { Write-Host "terraform/main.tf introuvable" }
}

function showansible {
    # Playbook de configuration serveur : Docker, droits, clone repo, lancement conteneurs
    Get-Content "$PROJET_DIR\ansible\playbook.yml" 2>$null
    if (-not $?) { Write-Host "ansible/playbook.yml introuvable" }
}

function showbot {
    # Code du triage-bot : reception webhook Grafana, appel Groq, email, Slack
    Get-Content "$PROJET_DIR\triage_bot\app.py" 2>$null
    if (-not $?) { Write-Host "triage_bot/app.py pas encore cree" }
}

function logsbot {
    # Logs en temps reel du triage-bot : alertes recues, classification Groq, actions email/Slack
    ssh -i $SSH_KEY -o StrictHostKeyChecking=no ec2-user@$SERVEUR "docker logs -f triage-bot"
}

function ports {
    # Ports TCP en ecoute sur le serveur : prouve que 3000/5000/9090 sont internes uniquement
    ssh -i $SSH_KEY -o StrictHostKeyChecking=no ec2-user@$SERVEUR "ss -tlnp"
}

function infra {
    # IP serveur, ports de tous les services et conteneurs Docker
    Get-Content "$PROJET_DIR\infra.txt"
}

function showbkpenv {
    Get-Content "$PROJET_DIR\backup.env"
}

# ==============================================================
# INSPECTION GIT
# ==============================================================

function branch {
    # Verifier sur quelle branche on est
    git branch
}

function gstatus {
    # Voir les fichiers modifies et non commites
    git status
}

function glog {
    # Historique des 5 derniers commits avec hash court et message
    git log --oneline -5
}

function gshow {
    # Contenu complet du dernier commit : fichiers modifies et diff ligne par ligne
    git show HEAD
}

function gdiff {
    # Comparaison entre l'avant-dernier et le dernier commit (ce qui a change)
    git diff HEAD~1 HEAD
}

function gitag {
    # Liste des tags existants dont failles-initiales
    git tag --list
}

function switchmain {
    # Basculer sur main pour montrer que le pipeline est vert en production
    git checkout main
}

function switchdemo {
    # Revenir sur la branche de demo avec les failles volontaires
    git checkout $BRANCHE
}

function trigger {
    # Declencher un run sur demo/faille-volontaire pour avoir un pipeline rouge visible
    Set-Location $PROJET_DIR
    git checkout $BRANCHE
    git commit --allow-empty -m "trigger: declencher pipeline faille"
    git push origin $BRANCHE
    Write-Host "Run declenche - utiliser runwatch pour suivre"
}

function runs {
    # 5 derniers runs GitHub Actions avec statut et duree
    gh run list --limit 5
}

function runlog {
    # Log complet du dernier run termine : chaque etape avec succes ou echec
    gh run view
}

function runwatch {
    # Suivre en temps reel le run en cours etape par etape
    gh run watch
}

# ==============================================================
# CORRECTIONS PIPELINE - fix1 a fix5
# Chaque fonction edite le fichier, commit et push automatiquement
# ==============================================================

function fix1 {
    # Pytest : supprimer la classe TestFailleDemoScanner de test_app.py
    Write-Host "fix1 - Pytest : suppression du test volontairement echoue"
    Set-Location $PROJET_DIR
    $lines = Get-Content "test_app.py"
    $idx = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match "class TestFailleDemoScanner") { $idx = $i; break }
    }
    if ($idx -ge 0) {
        $result = $lines[0..($idx - 1)]
        while ($result.Count -gt 0 -and $result[-1].Trim() -eq "") {
            $result = $result[0..($result.Count - 2)]
        }
        Set-Content "test_app.py" $result -Encoding UTF8
        Write-Host "Faille Pytest supprimee"
    } else {
        Write-Host "Faille Pytest deja supprimee ou absente"
    }
    git add test_app.py
    git commit -m "fix: suppression test echoue Pytest"
    git push origin $BRANCHE
    Write-Host "fix1 OK - utiliser runwatch pour suivre"
}

function fix2 {
    # Bandit : supprimer la route /run (injection de commande shell, B602 HIGH/HIGH)
    Write-Host "fix2 - Bandit : suppression route injection commande"
    Set-Location $PROJET_DIR
    $lines = Get-Content "app.py"
    $start = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match "FAILLE DEMO BANDIT") { $start = $i; break }
    }
    if ($start -ge 0) {
        $end = $start + 6
        $result = @()
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($i -lt $start -or $i -gt $end) { $result += $lines[$i] }
        }
        Set-Content "app.py" $result -Encoding UTF8
        Write-Host "Route /run supprimee"
    } else {
        Write-Host "Faille Bandit deja supprimee ou absente"
    }
    git add app.py
    git commit -m "fix: suppression route injection commande Bandit B602"
    git push origin $BRANCHE
    Write-Host "fix2 OK"
}

function fix3 {
    # Gitleaks : supprimer les cles AWS en commentaire dans app.py
    Write-Host "fix3 - Gitleaks : suppression cles AWS"
    Set-Location $PROJET_DIR
    $lines = Get-Content "app.py"
    $start = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match "FAILLE DEMO GITLEAKS") { $start = $i; break }
    }
    if ($start -ge 0) {
        $end = $start + 1
        $result = @()
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($i -lt $start -or $i -gt $end) { $result += $lines[$i] }
        }
        Set-Content "app.py" $result -Encoding UTF8
        Write-Host "Token GitHub supprime"
    } else {
        Write-Host "Faille Gitleaks deja supprimee ou absente"
    }
    git add app.py
    git commit -m "fix: suppression token GitHub detecte par Gitleaks"
    git push origin $BRANCHE
    Write-Host "fix3 OK"
}

function fix4 {
    # Trivy CVE : corriger urllib3 vulnerable 2.7.0 vers version corrigee >=2.8.0
    Write-Host "fix4 - Trivy CVE : mise a jour urllib3"
    Set-Location $PROJET_DIR
    $content = Get-Content "requirements.txt" -Raw
    if ($content -match "urllib3==2\.7\.0") {
        $content = $content -replace "urllib3==2\.7\.0", "urllib3>=2.8.0"
        Set-Content "requirements.txt" $content -Encoding UTF8 -NoNewline
        Write-Host "urllib3 mis a jour : 2.7.0 -> >=2.8.0"
    } else {
        Write-Host "Faille Trivy CVE deja corrigee ou absente"
    }
    git add requirements.txt
    git commit -m "fix: mise a jour urllib3 vulnerable CVE-2026-97687"
    git push origin $BRANCHE
    Write-Host "fix4 OK"
}

function fix6 {
    # ZAP DAST : re-ajouter les security headers manquants (X-Frame-Options, X-Content-Type-Options)
    Write-Host "fix6 - ZAP DAST : ajout des security headers"
    Set-Location $PROJET_DIR
    $content = Get-Content "app.py" -Raw
    if ($content -notmatch "add_security_headers") {
        $hook = "`r`n`r`n@app.after_request`r`ndef add_security_headers(response):`r`n    response.headers['X-Frame-Options'] = 'DENY'`r`n    response.headers['X-Content-Type-Options'] = 'nosniff'`r`n    return response"
        $content = $content -replace "(if __name__)", "$hook`r`n`r`n`$1"
        Set-Content "app.py" $content -Encoding UTF8 -NoNewline
        Write-Host "Security headers ajoutes"
    } else {
        Write-Host "Security headers deja presents"
    }
    git add app.py
    git commit -m "fix: ajout security headers manquants - correction DAST ZAP"
    git push origin $BRANCHE
    Write-Host "fix6 OK - ZAP DAST va passer au prochain run sur main"
}

function fix5 {
    # Trivy secrets : supprimer backup.env qui se glisse dans l'image via COPY .
    Write-Host "fix5 - Trivy secrets : suppression backup.env"
    Set-Location $PROJET_DIR
    if (Test-Path "backup.env") {
        git rm backup.env
        Write-Host "backup.env supprime du depot"
    } else {
        Write-Host "backup.env deja supprime ou absent"
    }
    git commit -m "fix: suppression backup.env detecte par Trivy secrets dans image"
    git push origin $BRANCHE
    Write-Host "fix5 OK - dernier scanner"
}

function fixall {
    # Appliquer tous les correctifs en un seul commit pour obtenir un pipeline vert rapidement
    # Utiliser avant reset pour avoir un run vert de reference avant de relancer la demo
    Write-Host "fixall - Application de tous les correctifs depuis main..."
    Set-Location $PROJET_DIR
    git checkout main -- test_app.py app.py requirements.txt
    if (Test-Path "backup.env") {
        git rm backup.env
        Write-Host "backup.env supprime"
    }
    git add test_app.py app.py requirements.txt
    git commit -m "fix: tous les correctifs appliques - pipeline vert"
    git push origin $BRANCHE
    Write-Host "fixall OK - pipeline va passer au vert complet (puis lancer reset pour reprendre la demo)"
}

function reset {
    # Restaurer les 6 failles depuis le tag failles-initiales pour une nouvelle demo
    Write-Host "reset - Restauration des 6 failles..."
    Set-Location $PROJET_DIR
    git fetch origin --tags
    git checkout failles-initiales -- test_app.py app.py requirements.txt backup.env
    git add test_app.py app.py requirements.txt backup.env
    git commit -m "reset: restauration 6 failles pour nouvelle demo"
    git push origin $BRANCHE
    Write-Host "reset OK - pipeline va echouer sur Pytest (fix1 a fix6 disponibles)"
}

Write-Host "demo.ps1 charge - tapez 'cheat' pour la liste des commandes"
