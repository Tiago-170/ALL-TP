# Sauvegardes MariaDB de MetalStorm

Le script [mysql-backup/backup.sh](./mysql-backup/backup.sh) réalise les dumps MariaDB, les protège avec des permissions privées, conserve au plus cinq sauvegardes réussies dans `/home/sio/mysql-backups/backups/` et peut envoyer un résumé de chaque résultat à un webhook Discord. Il est conçu pour être exécuté par l'utilisateur Linux `sio` et planifié par Cron.

## Installation

Copier les fichiers dans le répertoire privé de l'utilisateur `sio` :

```bash
mkdir -p /home/sio/mysql-backups/{backups,logs}
install -m 700 scripts/mysql-backup/backup.sh /home/sio/mysql-backups/backup.sh
cp scripts/mysql-backup/config.env.example /home/sio/mysql-backups/config.env
chmod 700 /home/sio/mysql-backups /home/sio/mysql-backups/backups /home/sio/mysql-backups/logs
chmod 600 /home/sio/mysql-backups/config.env
nano /home/sio/mysql-backups/config.env
```

Le fichier `config.env` est un fichier Bash : gardez les valeurs entre apostrophes et ne le rendez pas accessible aux autres utilisateurs. Exemple :

```bash
MYSQL_USER='admin'
MYSQL_PASSWORD='MOT_DE_PASSE_MARIADB'
BACKUP_INTERVAL_MINUTES='1'
DISCORD_WEBHOOK_URL=''
```

Renseignez le webhook Discord nouvellement généré dans `DISCORD_WEBHOOK_URL` si vous souhaitez les notifications. Le webhook est un secret : ne le placez ni dans le script, ni dans le dépôt, ni dans les journaux. Si un webhook a été publié ou partagé par erreur, révoquez-le dans Discord et créez-en un nouveau. Le script ne transmet à Discord que le statut de la sauvegarde et le nom du fichier, jamais le mot de passe, le dump SQL ou les erreurs brutes MariaDB. Une panne de notification est signalée dans le journal local et ne transforme pas un dump réussi en échec.

`MYSQL_USER` et `BACKUP_INTERVAL_MINUTES` peuvent aussi être fournis dans l'environnement; une variable d'environnement définie prévaut sur la valeur du fichier. Le mot de passe doit être présent dans le fichier ou l'environnement.

## Accès MariaDB

Le compte Linux `sio` ne reçoit pas automatiquement de droits MariaDB. Vérifiez séparément que le compte MariaDB `admin` peut se connecter et dispose des droits de lecture nécessaires pour les tables, routines et événements à sauvegarder :

```bash
mysql -u admin -p -h localhost MetalStorm -e 'SELECT 1;'
```

Le mot de passe est demandé interactivement. Le script utilise ensuite un fichier client temporaire protégé et appelle le `mysqldump` MariaDB installé. Le nom de base de données utilisé est `MetalStorm`, casse comprise.

## Cron

Installer et activer Cron (sudo seulement pour l'installation du service) :

```bash
sudo apt install cron curl python3
sudo systemctl enable --now cron
```

Comme l'utilisateur `sio`, installer et vérifier la tâche :

```bash
/home/sio/mysql-backups/backup.sh install-cron
/home/sio/mysql-backups/backup.sh status
```

Cron appelle le script chaque minute. `BACKUP_INTERVAL_MINUTES='1'` autorise une sauvegarde au plus tôt une minute après la précédente réussie, ce qui convient aux tests. Pour espacer les sauvegardes, changez cette valeur dans `config.env`; la crontab n'a pas besoin d'être réinstallée. `flock` empêche les exécutions concurrentes.

Lancement manuel immédiat :

```bash
/home/sio/mysql-backups/backup.sh backup
```

Les commandes automatiques et manuelles sont exécutées avec le compte courant; utilisez `sio`, pas root.

## Rétention, logs et contrôles

Après un dump validé et publié, le script conserve les cinq fichiers `MetalStorm_*.sql` les plus récents par leur horodatage dans le nom. Il supprime uniquement les fichiers générés correspondant à ce format; un échec de rétention est consigné et notifié.

Les sauvegardes se trouvent dans `/home/sio/mysql-backups/backups/`. Les journaux sont dans `logs/backup.log` et `logs/cron.log` :

```bash
ls -lt /home/sio/mysql-backups/backups
tail -n 50 /home/sio/mysql-backups/logs/backup.log
tail -n 50 /home/sio/mysql-backups/logs/cron.log
```

Les sauvegardes, fichiers de configuration et journaux ont des permissions restrictives. Un dump n'est publié que si `mysqldump` réussit, que le fichier n'est pas vide et que son marqueur de fin est présent.

## Arrêt et restauration

Pour arrêter uniquement cette tâche Cron :

```bash
/home/sio/mysql-backups/backup.sh uninstall-cron
```

Les sauvegardes existantes ne sont pas supprimées. Pour restaurer un dump, utilisez un compte MariaDB autorisé à créer/modifier la base :

```bash
mysql -u admin -p -h localhost < /home/sio/mysql-backups/backups/NOM_DU_FICHIER.sql
```

Le fichier inclut le nom de la base grâce à l'option `--databases`. Une restauration remplace les objets concernés de la base : vérifiez soigneusement le fichier et la cible avant de lancer la commande.

## Boutons Discord

Un webhook entrant peut publier des messages, mais ne peut pas traiter les clics des composants interactifs. Des boutons « arrêter » ou « restaurer » nécessitent une application/bot Discord, un endpoint d'interactions HTTPS et une authentification/autorisation des utilisateurs. Le webhook seul ne peut donc pas fournir ces commandes. L'arrêt est disponible via `uninstall-cron`; la restauration reste une commande locale explicite afin d'éviter une restauration destructive déclenchée par erreur depuis Discord.
