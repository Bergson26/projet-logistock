#!/bin/bash
# =============================================================================
# Auteur  : Bergson Jean-Michel AQUEREBURU
# Projet  : LogiStock
# Role    : Sauvegarde nocturne de la base de donnees vers Backblaze B2
#
# Strategie :
#   - Ce script est execute automatiquement chaque nuit a 02h00 par le cron
#   - Il cree une copie locale de la base de donnees avec la date et l'heure
#   - Il envoie cette copie vers le bucket Backblaze B2
#   - Il supprime l'ancienne copie locale (on garde toujours 1 seul fichier local)
#   - Il supprime les fichiers B2 les plus anciens pour ne garder que les 7 derniers
#
# Resultat permanent : 1 sauvegarde locale (la nuit meme) + 7 sauvegardes sur B2
#
# Note : aws-cli est utilise ici non pas pour Amazon AWS mais pour Backblaze B2
#        qui propose une API compatible S3. On pointe vers l'endpoint B2 a la place.
# =============================================================================


# =============================================================================
# CONFIGURATION
# Les seuls parametres a modifier si l'environnement change
# =============================================================================

# Dossier ou les sauvegardes locales sont creees sur le serveur
BACKUP_DIR="/home/ec2-user/backups"

# Chemin de la base de donnees SQLite de l'application en production
SOURCE="/home/ec2-user/projet-logistock/data-prod/inventaire.db"

# Nom du fichier de sauvegarde avec horodatage (ex: inventaire_20261128_020000.db)
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')
BACKUP_FILE="$BACKUP_DIR/inventaire_${TIMESTAMP}.db"

# Fichier de log : toutes les actions sont enregistrees ici
LOG="$BACKUP_DIR/backup.log"

# Fichier contenant les credentials Backblaze B2 (jamais dans Git)
# Format attendu dans ce fichier :
#   B2_KEY_ID=xxxxxxxxxxxx
#   B2_APPLICATION_KEY=xxxxxxxxxxxx
B2_CREDS="/home/ec2-user/.b2-credentials"

# Nom du bucket Backblaze B2
B2_BUCKET="mes-backups-aws"

# Sous-dossier dans le bucket pour isoler les sauvegardes LogiStock
B2_PREFIX="logistock"

# Adresse de l'API Backblaze B2 compatible S3
B2_ENDPOINT="https://s3.eu-central-003.backblazeb2.com"

# Nombre de sauvegardes a conserver sur B2
MAX_B2=7


# =============================================================================
# VERIFICATION DES PREREQUIS
# On verifie que tout ce dont on a besoin existe avant de commencer
# =============================================================================

# Creer le dossier de sauvegarde local s'il n'existe pas encore
mkdir -p "$BACKUP_DIR"

# Verifier que le fichier credentials B2 est present sur le serveur
if [ ! -f "$B2_CREDS" ]; then
    echo "$(date '+%Y-%m-%d %H:%M:%S') - ERREUR : fichier credentials B2 introuvable ($B2_CREDS)" >> "$LOG"
    exit 1
fi

# Verifier que aws-cli est installe sur le serveur
if ! command -v aws &>/dev/null; then
    echo "$(date '+%Y-%m-%d %H:%M:%S') - ERREUR : aws-cli non installe sur ce serveur" >> "$LOG"
    exit 1
fi

# Verifier que la base de donnees source existe (l'app tourne et a cree la DB)
if [ ! -f "$SOURCE" ]; then
    echo "$(date '+%Y-%m-%d %H:%M:%S') - ERREUR : base de donnees introuvable ($SOURCE)" >> "$LOG"
    exit 1
fi


# =============================================================================
# ETAPE 1 : SAUVEGARDE LOCALE
# On copie la base de donnees avec un nom horodate.
# On ne copie pas le fichier original directement car l'application peut etre
# en train d'ecrire dedans. La copie "fige" un instantane propre.
# =============================================================================

cp "$SOURCE" "$BACKUP_FILE"

if [ $? -ne 0 ]; then
    echo "$(date '+%Y-%m-%d %H:%M:%S') - ERREUR : echec de la copie locale" >> "$LOG"
    exit 1
fi

echo "$(date '+%Y-%m-%d %H:%M:%S') - [1/4] Copie locale creee : $BACKUP_FILE" >> "$LOG"


# =============================================================================
# ETAPE 2 : ENVOI VERS BACKBLAZE B2
# On charge les credentials puis on envoie le fichier vers le bucket B2.
# aws s3 cp fonctionne ici avec B2 car B2 supporte le protocole S3.
# =============================================================================

# Charger les credentials B2 depuis le fichier local
source "$B2_CREDS"

AWS_ACCESS_KEY_ID="$B2_KEY_ID" \
AWS_SECRET_ACCESS_KEY="$B2_APPLICATION_KEY" \
aws s3 cp "$BACKUP_FILE" \
    "s3://${B2_BUCKET}/${B2_PREFIX}/inventaire_${TIMESTAMP}.db" \
    --endpoint-url "$B2_ENDPOINT" \
    --no-progress \
    >> "$LOG" 2>&1

if [ $? -ne 0 ]; then
    echo "$(date '+%Y-%m-%d %H:%M:%S') - ERREUR : echec envoi vers B2" >> "$LOG"
    exit 1
fi

echo "$(date '+%Y-%m-%d %H:%M:%S') - [2/4] Fichier envoye sur B2 : s3://${B2_BUCKET}/${B2_PREFIX}/inventaire_${TIMESTAMP}.db" >> "$LOG"


# =============================================================================
# ETAPE 3 : SUPPRESSION DES ANCIENNES COPIES LOCALES
# On garde uniquement le fichier qu'on vient de creer.
# Les anciens fichiers locaux sont supprimes car ils sont deja sur B2.
# Resultat : toujours 1 seul fichier local = la sauvegarde de cette nuit.
# =============================================================================

# Lister tous les fichiers de sauvegarde locaux sauf celui qu'on vient de creer
# et les supprimer
find "$BACKUP_DIR" -name "inventaire_*.db" ! -name "inventaire_${TIMESTAMP}.db" -delete

echo "$(date '+%Y-%m-%d %H:%M:%S') - [3/4] Anciennes copies locales supprimees (conserve : inventaire_${TIMESTAMP}.db)" >> "$LOG"


# =============================================================================
# ETAPE 4 : ROTATION SUR B2 - GARDER UNIQUEMENT LES 7 DERNIERS FICHIERS
# On liste les fichiers presents sur B2, on trie du plus ancien au plus recent,
# on supprime tous ceux qui depassent les 7 plus recents.
# Les noms contenant des timestamps (YYYYMMDD_HHMMSS) se trient correctement
# par ordre alphabetique = ordre chronologique.
# =============================================================================

# Recuperer la liste des fichiers sur B2 (nom uniquement, trie alphabetiquement = du plus ancien au plus recent)
FICHIERS_B2=$(
    AWS_ACCESS_KEY_ID="$B2_KEY_ID" \
    AWS_SECRET_ACCESS_KEY="$B2_APPLICATION_KEY" \
    aws s3 ls "s3://${B2_BUCKET}/${B2_PREFIX}/" \
        --endpoint-url "$B2_ENDPOINT" \
    | sort \
    | awk '{print $NF}'
)

# Compter combien il y a de fichiers sur B2
NB_B2=$(echo "$FICHIERS_B2" | grep -c "inventaire_")

if [ "$NB_B2" -gt "$MAX_B2" ]; then
    # Calculer combien de fichiers sont en trop
    A_SUPPRIMER=$((NB_B2 - MAX_B2))

    # Prendre les fichiers les plus anciens (les premiers dans la liste triee)
    echo "$FICHIERS_B2" | head -n "$A_SUPPRIMER" | while read FICHIER; do
        AWS_ACCESS_KEY_ID="$B2_KEY_ID" \
        AWS_SECRET_ACCESS_KEY="$B2_APPLICATION_KEY" \
        aws s3 rm "s3://${B2_BUCKET}/${B2_PREFIX}/$FICHIER" \
            --endpoint-url "$B2_ENDPOINT" \
            >> "$LOG" 2>&1
        echo "$(date '+%Y-%m-%d %H:%M:%S') - [4/4] Fichier B2 ancien supprime : $FICHIER" >> "$LOG"
    done
else
    echo "$(date '+%Y-%m-%d %H:%M:%S') - [4/4] Rotation B2 : $NB_B2 fichiers presents, aucune suppression necessaire (max $MAX_B2)" >> "$LOG"
fi


# =============================================================================
# FIN
# =============================================================================

echo "$(date '+%Y-%m-%d %H:%M:%S') - Sauvegarde terminee. Local : 1 fichier | B2 : $([ "$NB_B2" -gt "$MAX_B2" ] && echo $MAX_B2 || echo $NB_B2) fichiers." >> "$LOG"
