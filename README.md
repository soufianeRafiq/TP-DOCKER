# TP Virtualisation & conteneurs Docker : WordPress + MySQL

| | |
|---|---|
| **Auteur** | RAFIQ Soufiane |
| **Module** | Virtualisation & conteneurs Docker |
| **Intervenant** | BESOMBE Tristan |
| **Date** | 17 décembre 2026 |
| **Niveaux réalisés** | 1 (Novice), 2 (Engineer) et 3 (Architect) |

## Sommaire

1. [Objectif](#objectif)
2. [Environnement](#environnement)
3. [Architecture](#architecture)
4. [Contenu du dépôt](#contenu-du-dépôt)
5. [Niveau 1 : WordPress + MySQL en CLI](#niveau-1--wordpress--mysql-en-cli)
6. [Niveau 2 : Dockerfile, health check, restart policy, mémoire, .env](#niveau-2--dockerfile-health-check-restart-policy-mémoire-env)
7. [Niveau 3 : Docker Compose et phpMyAdmin](#niveau-3--docker-compose-et-phpmyadmin)
8. [Erreurs rencontrées](#erreurs-rencontrées)
9. [Reproduire le projet](#reproduire-le-projet)
10. [Bilan](#bilan)

## Objectif

Déployer un site WordPress relié à une base MySQL avec Docker, d'abord à la main en ligne de commande, puis avec une image personnalisée, et enfin avec Docker Compose. Le point central du TP est la **persistance** : un article créé dans WordPress doit survivre à la suppression des conteneurs.

## Environnement

Le TP est réalisé avec Docker Engine installé directement dans Ubuntu (WSL 2), **sans Docker Desktop**.

| Élément | Version |
|---|---|
| Système | Ubuntu 20.04.6 LTS sous WSL 2 |
| Docker Engine | 28.1.1 |
| Docker Compose | v2.35.1 |
| MySQL | image `mysql:8.4` |
| WordPress | image `wordpress:6-apache` |
| phpMyAdmin | image `phpmyadmin:5` |

J'utilise des tags de version précis plutôt que `latest`, comme recommandé dans le cours.

## Architecture

```mermaid
flowchart LR
    U[Navigateur] -->|localhost:3000| WP[WordPress]
    U -->|localhost:8081| PMA[phpMyAdmin]
    WP -->|db:3306| DB[(MySQL 8.4)]
    PMA -->|db:3306| DB
    WP --- V1[volume wp_data]
    DB --- V2[volume db_data]
```

- Les conteneurs sont sur le même réseau bridge et se joignent **par leur nom** (`db`) grâce au DNS interne de Docker.
- Seuls WordPress (port 3000) et phpMyAdmin (port 8081) sont publiés sur l'hôte. MySQL n'est accessible que depuis le réseau Docker.
- Les données sont stockées dans deux volumes nommés : `db_data` pour la base et `wp_data` pour les fichiers WordPress.

## Contenu du dépôt

| Fichier | Rôle |
|---|---|
| `Dockerfile` | Image personnalisée basée sur WordPress, avec un health check |
| `docker-compose.yml` | Description de toute la stack (niveau 3) |
| `.env.example` | Modèle du fichier `.env` (le vrai `.env` n'est pas versionné) |
| `.gitignore` | Exclut le `.env` du dépôt |
| `.dockerignore` | Exclut le `.env`, le dépôt Git et les captures du contexte de build |
| `screenshots/` | Captures d'écran de chaque étape |

---

## Niveau 1 : WordPress + MySQL en CLI

### 1.1 Création du réseau et des volumes

```bash
docker network create wp-net
docker volume create db_data
docker volume create wp_data
```

![Création du réseau et des volumes](screenshots/01-reseau-volumes.png)

Le réseau dédié `wp-net` permet à WordPress de joindre MySQL par son nom. Chaque conteneur a son propre volume : sans volume, les données seraient perdues à la suppression du conteneur.

### 1.2 Lancement de MySQL

```bash
docker run -d --name db --network wp-net \
  -e MYSQL_ROOT_PASSWORD=root123 \
  -e MYSQL_DATABASE=wordpress \
  -e MYSQL_USER=wp \
  -e MYSQL_PASSWORD=pass123 \
  -v db_data:/var/lib/mysql \
  mysql:8.4
```

![Lancement de MySQL](screenshots/02-run-mysql.png)

- `-d` lance le conteneur en arrière-plan et `--name db` lui donne le nom qui servira d'adresse sur le réseau.
- Les variables `MYSQL_*` créent la base `wordpress` et l'utilisateur `wp` au premier démarrage.
- `-v db_data:/var/lib/mysql` monte le volume sur le dossier où MySQL stocke ses données.
- Aucun `-p` : MySQL n'est pas exposé sur la machine hôte.

### 1.3 Vérification du démarrage de MySQL

```bash
docker logs db
```

![Logs de MySQL](screenshots/03-logs-mysql.png)

La capture montre la fin des logs : la ligne `ready for connections` avec `port: 3306` indique que MySQL est prêt. J'attends cette ligne avant de lancer WordPress, sinon WordPress ne peut pas se connecter à la base.

### 1.4 Lancement de WordPress

```bash
docker run -d --name wordpress --network wp-net \
  -e WORDPRESS_DB_HOST=db:3306 \
  -e WORDPRESS_DB_USER=wp \
  -e WORDPRESS_DB_PASSWORD=pass123 \
  -e WORDPRESS_DB_NAME=wordpress \
  -v wp_data:/var/www/html \
  -p 3000:80 \
  wordpress:6-apache
```

![Lancement de WordPress](screenshots/04-run-wordpress.png)

- `WORDPRESS_DB_HOST=db:3306` est la clé du TP : WordPress joint MySQL par le nom du conteneur, sans connaître son adresse IP.
- `-p 3000:80` publie le port 80 du conteneur sur le port 3000 de ma machine.
- `-v wp_data:/var/www/html` conserve les fichiers de WordPress (thèmes, extensions, médias).

### 1.5 Vérification des conteneurs

```bash
docker ps
```

![Conteneurs en cours d'exécution](screenshots/05-docker-ps.png)

Les deux conteneurs sont `Up`. WordPress publie `0.0.0.0:3000->80/tcp`, alors que MySQL affiche seulement `3306/tcp`, sans publication sur l'hôte.

### 1.6 Installation de WordPress

J'ouvre `http://localhost:3000` dans le navigateur : l'assistant d'installation s'affiche, ce qui prouve que WordPress a réussi à se connecter à MySQL.

![Page d'installation de WordPress](screenshots/06-wp-installation.png)

Après avoir renseigné le titre du site et le compte administrateur, j'arrive sur le tableau de bord.

![Tableau de bord WordPress](screenshots/07-wp-dashboard.png)

### 1.7 Création d'un article

Je crée et publie l'article « Mon premier article Docker ».

![Article publié](screenshots/08-article-publie.png)

### 1.8 Arrêt, suppression et relance des conteneurs

```bash
docker stop wordpress db
docker rm wordpress db
docker ps -a
docker volume ls
```

Puis je relance exactement les deux commandes `docker run` des étapes 1.2 et 1.4.

![Arrêt, suppression et relance](screenshots/09-stop-rm-relance.png)

- `docker ps -a` ne liste plus aucun conteneur : ils sont bien supprimés.
- `docker volume ls` montre que `db_data` et `wp_data` existent toujours. Le conteneur est jetable, le volume persiste.

### 1.9 Vérification de la persistance

![Article toujours présent après la relance](screenshots/10-article-persistant.png)

Après la relance, le site et l'article « Mon premier article Docker » sont toujours là, sans réinstallation. Les nouveaux conteneurs ont retrouvé les données dans les volumes.

---

## Niveau 2 : Dockerfile, health check, restart policy, mémoire, .env

### 2.1 Dockerfile basé sur l'image WordPress

```dockerfile
FROM wordpress:6-apache

HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
  CMD curl -fsS http://localhost/wp-login.php > /dev/null || exit 1
```

![Contenu du Dockerfile](screenshots/11-dockerfile.png)

Le health check interroge la page de connexion de WordPress toutes les 30 secondes, depuis l'intérieur du conteneur :

| Option | Rôle |
|---|---|
| `--interval=30s` | Délai entre deux vérifications |
| `--timeout=5s` | Durée maximale d'une vérification |
| `--start-period=30s` | Temps laissé au démarrage avant de compter les échecs |
| `--retries=3` | Nombre d'échecs consécutifs avant de passer en `unhealthy` |

`curl -f` renvoie un code d'erreur si la page ne répond pas correctement, ce qui fait échouer la vérification.

### 2.2 Mots de passe dans un fichier .env

Au niveau 1, les mots de passe étaient écrits en clair dans les commandes. Je les place maintenant dans un fichier `.env`, lu par Docker avec `--env-file` :

```
MYSQL_ROOT_PASSWORD=...
MYSQL_DATABASE=wordpress
MYSQL_USER=wp
MYSQL_PASSWORD=...
WORDPRESS_DB_HOST=db:3306
WORDPRESS_DB_USER=wp
WORDPRESS_DB_PASSWORD=...
WORDPRESS_DB_NAME=wordpress
```

Le fichier `.env` est listé dans le `.gitignore` : il n'est pas publié sur GitHub. Le dépôt contient à la place un `.env.example` sans vrais mots de passe.

### 2.3 Construction de l'image

```bash
docker build -t mon-wordpress .
```

![Construction de l'image](screenshots/12-docker-build.png)

`-t` nomme l'image et le point désigne le dossier courant, où se trouve le Dockerfile. La capture montre une reconstruction : l'étape `FROM` est marquée `CACHED` car l'image de base était déjà présente.

### 2.4 Suppression des conteneurs du niveau 1

```bash
docker stop wordpress db
```

![Arrêt des conteneurs](screenshots/13-stop.png)

```bash
docker rm wordpress db
```

![Suppression des conteneurs](screenshots/14-rm.png)

### 2.5 Relance avec restart policy, limite mémoire et .env

```bash
docker run -d --name db --network wp-net --restart unless-stopped \
  --env-file .env -v db_data:/var/lib/mysql mysql:8.4
```

![Lancement de MySQL avec le fichier .env](screenshots/15-run-mysql-env.png)

```bash
docker run -d --name wordpress --network wp-net --restart unless-stopped \
  --memory 512m --env-file .env -v wp_data:/var/www/html -p 3000:80 mon-wordpress
```

![Lancement de WordPress avec la limite mémoire](screenshots/16-run-wordpress-512m.png)

- `--restart unless-stopped` redémarre automatiquement le conteneur s'il plante ou si Docker redémarre, sauf si je l'ai arrêté moi-même.
- `--memory 512m` limite WordPress à 512 Mo de mémoire.
- `--env-file .env` remplace toutes les options `-e` : plus aucun mot de passe dans la commande.
- WordPress est lancé à partir de mon image `mon-wordpress`.

### 2.6 Vérification du health check

```bash
docker ps
docker inspect --format '{{.State.Health.Status}}' wordpress
```

![Statut healthy du conteneur](screenshots/17-healthcheck.png)

`docker ps` affiche `(healthy)` dans le statut de WordPress, et `docker inspect` confirme l'état `healthy`.

### 2.7 Vérification de la restart policy et de la limite mémoire

```bash
docker inspect --format '{{.HostConfig.RestartPolicy.Name}} {{.HostConfig.Memory}}' wordpress
docker stats --no-stream wordpress
```

![Restart policy et limite mémoire](screenshots/18-restart-memoire.png)

- `docker inspect` renvoie `unless-stopped 536870912` : 536 870 912 octets correspondent bien à 512 Mo.
- `docker stats` montre que WordPress utilise environ 48 Mio sur une limite de 512 Mio.

### 2.8 Inspection du réseau

```bash
docker network inspect wp-net
```

![Inspection du réseau](screenshots/19-network-inspect.png)

La capture montre le début de la sortie : `wp-net` est un réseau de type `bridge`, avec le sous-réseau `172.18.0.0/16`. C'est dans ce sous-réseau que Docker attribue une adresse IP à chaque conteneur, et son DNS interne fait le lien entre le nom `db` et cette adresse.

### 2.9 Vérification du site

![Site toujours fonctionnel au niveau 2](screenshots/20-article-niveau2.png)

Le site fonctionne avec la nouvelle image et l'article est toujours présent.

---

## Niveau 3 : Docker Compose et phpMyAdmin

### 3.1 Suppression des conteneurs du niveau 2

```bash
docker stop wordpress db
docker rm wordpress db
```

![Suppression des conteneurs du niveau 2](screenshots/21-stop-rm-niveau2.png)

Cette étape est nécessaire : ces conteneurs occupent le port 3000 et utilisent les volumes que Compose va reprendre.

### 3.2 Le fichier docker-compose.yml

Je crée le fichier depuis le terminal, puis je l'affiche pour le vérifier.

![Création du fichier docker-compose.yml](screenshots/22-creation-compose.png)

![Affichage du fichier docker-compose.yml](screenshots/23-cat-compose.png)

Les captures montrent le début du fichier. Voici son contenu complet :

```yaml
services:
  db:
    image: mysql:8.4
    restart: unless-stopped
    env_file: .env
    volumes:
      - db_data:/var/lib/mysql
    networks:
      - wp-net
    healthcheck:
      test: ["CMD-SHELL", "mysqladmin ping -h localhost -uroot -p$$MYSQL_ROOT_PASSWORD"]
      interval: 10s
      timeout: 5s
      retries: 10

  wordpress:
    build: .
    restart: unless-stopped
    env_file: .env
    depends_on:
      db:
        condition: service_healthy
    volumes:
      - wp_data:/var/www/html
    ports:
      - "3000:80"
    mem_limit: 512m
    networks:
      - wp-net

  phpmyadmin:
    image: phpmyadmin:5
    restart: unless-stopped
    environment:
      PMA_HOST: db
    depends_on:
      db:
        condition: service_healthy
    ports:
      - "8081:80"
    networks:
      - wp-net

volumes:
  db_data:
    name: db_data
  wp_data:
    name: wp_data

networks:
  wp-net:
```

Ce fichier reprend tout ce qui était fait à la main aux niveaux 1 et 2 :

| Élément | Dans le fichier |
|---|---|
| Image personnalisée | `build: .` construit l'image à partir du Dockerfile |
| Mots de passe | `env_file: .env` |
| Restart policy | `restart: unless-stopped` sur les trois services |
| Limite mémoire | `mem_limit: 512m` sur WordPress |
| Health check | Celui du Dockerfile pour WordPress, `mysqladmin ping` pour MySQL |
| Ordre de démarrage | `depends_on` avec `condition: service_healthy` : WordPress et phpMyAdmin attendent que MySQL soit prêt |
| phpMyAdmin | Publié sur le port 8081, relié à MySQL par `PMA_HOST: db` |
| MySQL non publié | Le service `db` n'a pas de section `ports` |

Le `depends_on` avec health check règle automatiquement le problème du niveau 1, où je devais attendre à la main que MySQL soit prêt.

### 3.3 Lancement de la stack

```bash
docker compose up -d --build
```

![Lancement de la stack avec Docker Compose](screenshots/24-compose-up-build.png)

La capture montre la fin de la sortie : l'image WordPress est construite, le réseau `tp-docker_wp-net` est créé et les trois conteneurs démarrent. Le conteneur `db` passe à l'état `Healthy` avant le démarrage des deux autres.

L'avertissement `volume "db_data" already exists but was not created by Docker Compose` est expliqué dans la section [Erreurs rencontrées](#erreurs-rencontrées).

### 3.4 Vérification des services

```bash
docker compose ps
```

![État des services Compose](screenshots/25-compose-ps.png)

- `db` et `wordpress` sont `(healthy)`.
- `phpmyadmin` publie `8081->80` et `wordpress` publie `3000->80`.
- `db` affiche `3306/tcp` sans flèche `->` : **MySQL n'est pas publié sur l'hôte**, il n'est joignable que par les autres conteneurs.

L'inspection du réseau créé par Compose (`docker network inspect tp-docker_wp-net`) donne les adresses suivantes :

| Conteneur | Adresse IP |
|---|---|
| `tp-docker-db-1` | 172.19.0.2 |
| `tp-docker-phpmyadmin-1` | 172.19.0.3 |
| `tp-docker-wordpress-1` | 172.19.0.4 |

Les trois conteneurs sont sur le même réseau bridge `172.19.0.0/16`.

### 3.5 phpMyAdmin

J'ouvre `http://localhost:8081` et je me connecte avec l'utilisateur `wp`.

![Tables de la base wordpress dans phpMyAdmin](screenshots/26-phpmyadmin.png)

phpMyAdmin affiche les 12 tables de la base `wordpress`, dont `wp_posts` qui contient mon article. Cela prouve que phpMyAdmin joint MySQL par le réseau Docker, alors que MySQL n'a aucun port publié.

### 3.6 Arrêt et relance de la stack

```bash
docker compose down
docker ps -a
```

![Arrêt de la stack](screenshots/27-compose-down.png)

`docker compose down` arrête et supprime les trois conteneurs ainsi que le réseau, en une seule commande. `docker ps -a` confirme qu'il ne reste aucun conteneur. Les volumes ne sont pas supprimés.

```bash
docker compose up -d
```

![Relance de la stack](screenshots/28-compose-up.png)

Toute la stack redémarre en une commande, et le site est de nouveau disponible avec son article.

### 3.7 Capture finale : WordPress fonctionnel

Page d'accueil `http://localhost:3000` après la relance de la stack par Docker Compose :

![WordPress fonctionnel à la fin du TP](screenshots/29-wordpress-final.png)

Le site « TP Docker – Soufiane » répond et affiche toujours « Mon premier article Docker », créé au niveau 1. L'article a survécu à toutes les suppressions de conteneurs des niveaux 1, 2 et 3.

---

## Erreurs rencontrées

### Erreur 1 : la commande docker pointait vers Docker Desktop

![Erreur de connexion à l'API Docker](screenshots/erreur-01-docker-desktop.png)

```
failed to connect to the docker API at npipe:////./pipe/dockerDesktopLinuxEngine
```

- **Pourquoi :** le TP devait être fait sans Docker Desktop, mais Docker Engine n'était pas encore installé dans Ubuntu. La commande `docker` trouvée dans WSL était celle de Docker Desktop côté Windows, qui cherchait un moteur arrêté.
- **Correction :** installation de Docker Engine directement dans Ubuntu, le dépôt apt de Docker étant déjà configuré :

  ```bash
  sudo apt-get update
  sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  ```

  Après l'installation, `type -a docker` renvoie `/usr/bin/docker` et `docker run hello-world` fonctionne.

### Erreur 2 : permission denied sur le socket Docker

![Erreur permission denied](screenshots/erreur-02-permission-denied.png)

```
permission denied while trying to connect to the Docker daemon socket at unix:///var/run/docker.sock
```

- **Pourquoi :** le socket `/var/run/docker.sock` n'est accessible qu'à `root` et au groupe `docker`. Mon utilisateur avait bien été ajouté à ce groupe avec `sudo usermod -aG docker $USER`, mais mon terminal avait été ouvert avant : une session garde les groupes qu'elle avait à son ouverture.
- **Correction :** `newgrp docker` dans le terminal (ou ouverture d'un nouveau terminal). Les commandes fonctionnent ensuite sans `sudo`.

### Erreur 3 : conflit sur le port 3000

Je n'ai pas de capture pour cette erreur.

- **Pourquoi :** une autre application de développement tournait déjà sur `127.0.0.1:3000` côté Windows. Selon que le navigateur passait par IPv4 ou IPv6, `http://localhost:3000` affichait cette application au lieu de WordPress.
- **Correction :** arrêt de l'autre application pour libérer le port 3000. J'ai gardé le port 3000 pendant tout le TP, car WordPress enregistre son adresse dans la base à l'installation.

### Avertissement : volumes déjà existants avec Compose

Visible sur les captures 3.3 et 3.6 :

```
WARN volume "db_data" already exists but was not created by Docker Compose. Use `external: true` to use an existing volume
```

- **Pourquoi :** par défaut, Compose préfixe ses volumes avec le nom du projet (`tp-docker_db_data`), ce qui aurait créé des volumes vides et un WordPress à réinstaller. J'ai donc fixé leur nom avec `name: db_data` et `name: wp_data` pour réutiliser les volumes créés à la main au niveau 1. Compose signale simplement qu'il ne les a pas créés lui-même.
- **Conséquence :** aucune, c'est le comportement voulu. L'article du niveau 1 est conservé au niveau 3. Sur une machine où ces volumes n'existent pas, Compose les crée sans avertissement.

---

## Reproduire le projet

```bash
git clone https://github.com/soufianeRafiq/TP-DOCKER.git
cd TP-DOCKER
cp .env.example .env
```

Renseigner les mots de passe dans le `.env`, puis :

```bash
docker compose up -d --build
```

| Service | Adresse |
|---|---|
| WordPress | http://localhost:3000 |
| phpMyAdmin | http://localhost:8081 |

Pour tout arrêter :

```bash
docker compose down
```

Les données restent dans les volumes `db_data` et `wp_data`. Pour les supprimer aussi : `docker compose down -v`.

## Bilan

| Niveau | Exigence | Réalisé | Preuve |
|---|---|---|---|
| 1 | Réseau Docker dédié | Oui | 1.1 |
| 1 | MySQL avec volume et mot de passe | Oui | 1.2 |
| 1 | WordPress sur le même réseau, avec volume et port 3000 | Oui | 1.4 |
| 1 | Connexion de WordPress à MySQL par le réseau | Oui | 1.4, 1.6 |
| 1 | Installation de WordPress | Oui | 1.6 |
| 1 | Création d'un article | Oui | 1.7 |
| 1 | Arrêt et suppression des conteneurs | Oui | 1.8 |
| 1 | Relance et article toujours présent | Oui | 1.9 |
| 2 | Dockerfile basé sur l'image WordPress | Oui | 2.1, 2.3 |
| 2 | Health check | Oui | 2.1, 2.6 |
| 2 | Restart policy | Oui | 2.5, 2.7 |
| 2 | Mémoire limitée à 512 Mo pour WordPress | Oui | 2.5, 2.7 |
| 2 | Inspection du réseau | Oui | 2.8 |
| 2 | Mots de passe dans un fichier `.env` | Oui | 2.2, 2.5 |
| 3 | Stack décrite dans un `docker-compose.yml` | Oui | 3.2 |
| 3 | `docker compose up` et `down` | Oui | 3.3, 3.6 |
| 3 | phpMyAdmin sur le port 8081 | Oui | 3.4, 3.5 |
| 3 | MySQL sans publication de port sur l'hôte | Oui | 3.4 |
| Rendu | Erreurs rencontrées expliquées | Oui | [Erreurs rencontrées](#erreurs-rencontrées) |
| Rendu | WordPress fonctionnel en capture finale | Oui | 3.7 |

Ce TP m'a permis de comprendre trois idées :

- **Le conteneur est jetable, le volume persiste.** J'ai supprimé les conteneurs plusieurs fois, y compris en changeant d'image et en passant à Compose, sans jamais perdre l'article.
- **Les conteneurs se trouvent par leur nom.** WordPress et phpMyAdmin joignent MySQL avec `db:3306`, sans adresse IP et sans publier le port de la base.
- **Compose remplace une dizaine de commandes par un seul fichier.** Tout ce qui était tapé à la main (réseau, volumes, variables, limites, ordre de démarrage) est décrit dans le `docker-compose.yml` et se lance avec `docker compose up -d`.
