# 🛡️ Plateforme SOC automatisée avec Wazuh, Shuffle et TheHive

> **Statut : en cours — Phase 11 (tests des cas d'usage SOC)**
> Dernière mise à jour : 27/12/2026

## 1. Présentation du projet

Ce projet consiste à concevoir et déployer une plateforme **SOC (Security Operations Center) automatisée** basée sur trois solutions open source :

- **Wazuh** : collecte, centralisation et analyse des événements de sécurité (SIEM / XDR).
- **Shuffle** : automatisation des processus de sécurité et orchestration des workflows (SOAR).
- **TheHive** : gestion des alertes, des incidents et des investigations de sécurité.

L'objectif est de détecter les activités suspectes, d'automatiser le traitement des alertes et de faciliter le travail des analystes SOC.

## 2. Objectifs du projet

- Centraliser les événements de sécurité provenant des endpoints.
- Détecter les comportements suspects et les activités malveillantes.
- Automatiser le traitement et l'enrichissement des alertes.
- Transmettre automatiquement les alertes pertinentes vers TheHive.
- Organiser les investigations et le suivi des incidents.
- Réduire le temps de traitement des alertes (MTTD et MTTR).
- Améliorer la traçabilité et la visibilité des opérations SOC.

## 3. Architecture générale

```text
                 ┌──────────────────────┐
                 │    Endpoints         │
                 │ Windows / Linux      │
                 │ Wazuh Agents         │
                 └──────────┬───────────┘
                            │
                            ▼
                 ┌──────────────────────┐
                 │       WAZUH          │
                 │ - Log Collection     │
                 │ - Rule Engine        │
                 │ - Threat Detection   │
                 │ - Security Alerts    │
                 └──────────┬───────────┘
                            │ integratord (webhook, JSON)
                            ▼
                 ┌──────────────────────┐
                 │      SHUFFLE         │
                 │ - Webhook            │
                 │ - Classification     │
                 │ - Workflow Automation│
                 └──────────┬───────────┘
                            │ REST API
                            ▼
                 ┌──────────────────────┐
                 │      THEHIVE         │
                 │ - Alert Management   │
                 │ - Observables        │
                 │ - Case Management    │
                 └──────────┬───────────┘
                            │
                            ▼
                 ┌──────────────────────┐
                 │    SOC ANALYST       │
                 │ - Alert Triage       │
                 │ - Investigation      │
                 │ - Reporting          │
                 └──────────────────────┘
```

### Flux de traitement

1. Wazuh analyse les événements avec ses décodeurs et ses règles.
2. Les alertes de niveau 5 ou plus sont envoyées à Shuffle par un webhook.
3. Shuffle classe l'alerte selon son niveau (`rule.level`).
4. Shuffle crée l'alerte dans TheHive via l'API REST.
5. Si l'alerte contient une IP source, Shuffle ajoute un observable `ip`.
6. L'analyste SOC fait le triage dans TheHive.

## 4. Technologies utilisées

| Technologie | Version | Rôle |
| --- | --- | --- |
| Wazuh (all-in-one + agent) | 4.14.12 | SIEM / XDR |
| Shuffle (Docker Compose) | `latest` + OpenSearch 3.2.0 | SOAR |
| TheHive | 5.6 (`strangebee/thehive:5.6`) | Incident Management |
| Cassandra | 4 | Base de données de TheHive |
| Elasticsearch | 7.17.12 | Index de TheHive |
| Ubuntu Server | 24.04 LTS (box `bento/ubuntu-24.04`) | Système invité |
| VirtualBox | 7.2.6 | Virtualisation |
| Vagrant | — | Provisionnement des VM |
| Docker / Docker Compose | 29.10.2 | Shuffle et TheHive |
| REST API / JSON | — | Communication entre les outils |

## 5. Infrastructure virtuelle

### Hôte

| Ressource | Configuration |
| --- | --- |
| Machine | HP EliteBook 840 G8 |
| Processeur | Intel Core i7-1185G7 (4 cœurs / 8 threads) |
| RAM | 16 Go |
| Système | Windows 11 Pro |

### Machines virtuelles (état réel)

| VM | Adresse IP | RAM | CPU | Disque utile |
| --- | --- | ---: | --: | -----: |
| VM-WAZUH | 192.168.56.10 | 4 Go | 2 | ~77 Go |
| VM-SHUFFLE | 192.168.56.20 | 6 Go | 2 | ~61 Go |
| VM-THEHIVE | 192.168.56.30 | 5 Go | 2 | ~61 Go |
| VM-VICTIM | 192.168.56.40 | 1 Go | 1 | disque de la box |

**Contrainte mémoire :** les quatre VM ne tournent pas en même temps (16 Go d'hôte). On les démarre par groupes :

| Phase de travail | VM allumées |
| --- | --- |
| Intégration Wazuh → Shuffle | VM-WAZUH + VM-SHUFFLE |
| Intégration Shuffle → TheHive | VM-SHUFFLE + VM-THEHIVE |
| Génération d'alertes | VM-WAZUH + VM-VICTIM (puis rejeu vers le webhook) |

### Réseau

Chaque VM a deux interfaces :

- **NAT** : accès Internet (mises à jour, téléchargements).
- **Host-Only** : communication privée Windows ↔ VM (`192.168.56.0/24`).

| Machine | Adresse IP |
| --- | --- |
| Windows Host | 192.168.56.1 |
| VM-WAZUH | 192.168.56.10 |
| VM-SHUFFLE | 192.168.56.20 |
| VM-THEHIVE | 192.168.56.30 |
| VM-VICTIM | 192.168.56.40 |

### Accès aux interfaces

| Service | URL |
| --- | --- |
| Wazuh Dashboard | `https://192.168.56.10` (ou `https://localhost:8443`) |
| Shuffle | `http://192.168.56.20:3001` (HTTPS : `https://192.168.56.20:3443`) |
| TheHive | `http://192.168.56.30:9000` |

Les ports redirigés par Vagrant écoutent sur `127.0.0.1` uniquement.

## 6. Configuration réalisée

### 6.1 Wazuh → Shuffle

Bloc ajouté dans `/var/ossec/etc/ossec.conf` :

```xml
<ossec_config>
  <integration>
    <name>shuffle</name>
    <hook_url>http://192.168.56.20:3001/api/v1/hooks/webhook_<WEBHOOK_ID></hook_url>
    <level>5</level>
    <alert_format>json</alert_format>
  </integration>
</ossec_config>
```

Vérification : `sudo /var/ossec/bin/wazuh-analysisd -t`, puis `wazuh-integratord is running`. Les envois sont visibles dans `/var/ossec/logs/integrations.log`.

### 6.2 TheHive

- Organisation : `SOC-LAB`.
- Utilisateur de type **Service** : `shuffle@thehive.local`, profil `analyst`, avec clé API.

### 6.3 Workflow Shuffle `wazuh-to-thehive`

```text
Webhook 1 ──[rule.level < 8]──▶ HTTP severite basse ──[data.srcip non vide]──▶ HTTP IP basse
          └─[rule.level ≥ 8]──▶ HTTP severite haute ──[data.srcip non vide]──▶ HTTP IP haute
```

Headers de tous les nœuds HTTP :

```text
Authorization: Bearer <THEHIVE_API_KEY>
Content-Type: application/json
```

**Création de l'alerte** (`POST http://192.168.56.30:9000/api/v1/alert`) :

```json
{
  "type": "wazuh",
  "source": "wazuh",
  "sourceRef": "$exec.id",
  "title": "Wazuh: $exec.rule.description",
  "description": "Agent: $exec.agent.name | Rule: $exec.rule.id | Level: $exec.rule.level | Location: $exec.location",
  "severity": 1,
  "tags": ["wazuh", "rule-$exec.rule.id"]
}
```

`severity` vaut `1` pour la branche basse et `3` pour la branche haute.

**Ajout de l'observable IP** (`POST http://192.168.56.30:9000/api/v1/alert/$http_severite_basse.body._id/observable`) :

```json
{
  "dataType": "ip",
  "data": "$exec.data.srcip",
  "message": "IP source extraite de l'alerte Wazuh",
  "tags": ["wazuh"]
}
```

Pour la branche haute, remplacer `$http_severite_basse` par `$http_severite_haute`.

### 6.4 Agent Wazuh sur VM-VICTIM

VM ajoutée au `Vagrantfile` (sans port redirigé). Installation, après ajout du dépôt Wazuh `4.x` :

```bash
sudo WAZUH_MANAGER="192.168.56.10" WAZUH_AGENT_NAME="victim-ubuntu" apt-get install -y wazuh-agent=4.14.12-1
sudo systemctl daemon-reload
sudo systemctl enable --now wazuh-agent
sudo apt-mark hold wazuh-agent
```

Vérification sur VM-WAZUH : `sudo /var/ossec/bin/agent_control -l` → `001 victim-ubuntu Active`.

## 7. Résultats obtenus

| Test | Résultat |
| --- | --- |
| Webhook Shuffle joignable depuis VM-WAZUH | ✅ HTTP 200 |
| `integratord` envoie les alertes de niveau ≥ 5 | ✅ visible dans `integrations.log` |
| Shuffle reçoit le JSON brut de l'alerte | ✅ |
| Création d'alerte dans TheHive (créée par `Shuffle`) | ✅ |
| Sévérité selon le niveau, branche basse (niveau 5 → `LOW`) | ✅ |
| Observable `ip` ajouté quand `data.srcip` existe (`127.0.0.1`) | ✅ |
| Alerte sans IP source : aucun observable créé | ✅ |
| Agent `victim-ubuntu` enrôlé et actif | ✅ |
| Brute force SSH depuis Windows détecté (`5710`, puis `5712` niveau 10, IP `192.168.56.1`) | ✅ |
| Rejeu de l'alerte `5712` vers le webhook | ✅ `success: true` |
| Sévérité, branche haute (niveau ≥ 8 → `HIGH`) | ❌ non validée (nœud `SKIPPED`, voir section 13) |

Règles Wazuh vues dans TheHive : `5710` (utilisateur inexistant, SSH), `5902` (nouvel utilisateur), `5402` (sudo vers root), `5502` (session PAM fermée).

### Captures d'écran à ranger dans `screenshots/`

| Fichier proposé | Contenu |
| --- | --- |
| `shuffle-workflow-wazuh-to-thehive.png` | Architecture du workflow après suppression du nœud `http 1` |
| `thehive-liste-alertes.png` | Liste des alertes créées par Shuffle |
| `thehive-alerte-sans-observable.png` | Alerte sans IP source (0 observable) |
| `thehive-alerte-avec-observable-ip.png` | Alerte `LOW` avec l'observable `ip` |

## 8. Cas d'utilisation SOC

| Use Case | Détection | Automatisation | État |
| --- | --- | --- | --- |
| Brute Force | Échecs SSH répétés (5710, puis 5712 de niveau 10) | Alerte TheHive + observable IP | 🔶 détection validée, alerte `HIGH` à valider |
| Privilege Escalation | Activité `sudo` (5402) | Classification par niveau | 🔶 alerte reçue, scénario d'échecs `sudo` à tester |
| File Integrity Monitoring | Modification de fichiers sensibles | Alerte TheHive | ⏳ à faire |
| Suspicious IP | Communication avec une IP suspecte | Enrichissement IOC | ⏳ à faire |
| Malware Detection | Indicateurs suspects | Enrichissement et alerte | ⏳ à faire |
| Multiple Failed Logins | Échecs d'authentification répétés | Corrélation et workflow | ⏳ à faire |
| Security Configuration Changes | Modifications de configuration sensibles | Suivi et investigation | ⏳ à faire |

Tous les scénarios sont exécutés dans un laboratoire isolé et autorisé.

## 9. Workflows SOAR

Responsabilités des workflows Shuffle :

- [x] Réception des alertes Wazuh.
- [x] Extraction des informations importantes depuis le JSON.
- [x] Classification des événements selon le niveau.
- [x] Création automatique d'alertes dans TheHive.
- [x] Extraction de l'IP source en observable.
- [ ] Filtrage et dédoublonnage avancés.
- [ ] Enrichissement des IOC (AbuseIPDB, VirusTotal).
- [ ] Notification de l'analyste SOC.
- [ ] Journalisation des résultats des workflows.

## 10. Structure du dépôt Git

```text
SOC-Wazuh-Shuffle-TheHive/
│
├── README.md
│
├── documentation/
│   ├── cahier-des-charges/
│   ├── architecture/
│   ├── installation/
│   ├── configuration/
│   └── tests/
│
├── vagrant/
│   └── Vagrantfile
│
├── configurations/
│   ├── wazuh/
│   ├── shuffle/          # docker-compose.yml (JVM OpenSearch : -Xms2g -Xmx2g)
│   └── thehive/          # docker-compose.yml
│
├── integrations/
│   ├── wazuh-shuffle/    # bloc <integration> (sans l'URL réelle)
│   └── shuffle-thehive/
│
├── workflows/
│   └── wazuh-to-thehive.json   # export sans clé API ni URL du webhook
│
├── scripts/
│   ├── python/
│   └── powershell/
│
├── screenshots/
│
└── tests/
    ├── wazuh/
    ├── shuffle/
    └── thehive/
```

## 11. Étapes de réalisation

- [x] **Phase 1 :** Analyse des besoins et cahier des charges.
- [x] **Phase 2 :** Étude de Wazuh, Shuffle et TheHive.
- [x] **Phase 3 :** Conception de l'architecture technique.
- [x] **Phase 4 :** Préparation de l'environnement VirtualBox / Vagrant.
- [x] **Phase 5 :** Installation et configuration de Wazuh.
- [x] **Phase 6 :** Installation et configuration de Shuffle.
- [x] **Phase 7 :** Installation et configuration de TheHive et ses dépendances.
- [x] **Phase 8 :** Intégration Wazuh → Shuffle.
- [x] **Phase 9 :** Intégration Shuffle → TheHive.
- [x] **Phase 10 :** Workflow SOAR de base (classification, alerte, observable IP).
- [ ] **Phase 11 :** Tests des cas d'utilisation SOC ← **en cours**
- [ ] **Phase 12 :** Documentation et validation finale.

## 12. Prochaine étape

**Corriger le nœud de départ du workflow, puis valider la branche « sévérité haute ».**

1. Ajouter un nœud `Shuffle Tools` (action `Repeat back to me`, paramètre `$exec`) nommé `Reception`.
2. Supprimer les deux liens partant de `Webhook 1`, puis relier `Webhook 1` → `Reception`.
3. Définir `Reception` comme nœud de départ (icône drapeau).
4. Relier `Reception` → `HTTP severite basse` (`$exec.rule.level` *less than* `8`).
5. Relier `Reception` → `HTTP severite haute` (`$exec.rule.level` *larger than* `7`).
6. Sauvegarder, puis rejouer l'alerte avec un `id` encore jamais envoyé à TheHive :

   ```bat
   curl -X POST -H "Content-Type: application/json" -d "@alerte-test.json" http://192.168.56.20:3001/api/v1/hooks/webhook_<WEBHOOK_ID>
   ```

7. Contrôler dans TheHive : sévérité `HIGH` et observable `ip` = `192.168.56.1`.
8. Retester la branche basse avec une alerte de niveau 5.

**Ensuite :**

- Vérifier le format envoyé en direct par `integratord` (champs à la racine ou sous `all_fields`).
- Tester les échecs `sudo` sur VM-VICTIM (règle `5404`, niveau 10).
- Tester File Integrity Monitoring sur VM-VICTIM (règles `554`, `550`, `553`).
- Ajouter l'enrichissement IOC dans Shuffle (AbuseIPDB ou VirusTotal).
- Ajouter la notification de l'analyste.
- Faire un snapshot de chaque VM après chaque test validé.
- Compléter la documentation (Phase 12).

## 13. Problèmes rencontrés et solutions

| Problème | Cause | Solution |
| --- | --- | --- |
| `ubuntu/noble64` introuvable | Canonical ne publie plus de box pour 24.04 | Box `bento/ubuntu-24.04` |
| Disque limité à ~30 Go | LVM non étendu après le resize | `growpart`, `pvresize`, `lvextend -r -l +100%FREE` |
| `git clone` de Shuffle bloqué | Connexion Internet lente (~220 Ko/s) | Téléchargement des seuls `docker-compose.yml` et `.env`, `docker compose pull` en boucle avec reprise |
| Backend Shuffle : `connection refused` sur OpenSearch | JVM à 3072 Mo sur une VM de 3,8 Go | `-Xms2g -Xmx2g` et VM à 6 Go |
| `wazuh-manager` : timeout au démarrage | Démarrage lent, délai systemd trop court | `TimeoutStartSec=600` (drop-in systemd) |
| `Another instance is locking this process` | Dossier `/var/ossec/var/start-script-lock` périmé | `rm -rf` du dossier après arrêt des processus |
| `vagrant up` : timeout au boot | Démarrage lent des VM | `config.vm.boot_timeout = 900` |
| Nœuds Shuffle `SKIPPED` | Mauvais nœud de départ | Webhook défini comme start node |
| `HTTP severite haute` : `not under the startnode` | `HTTP severite basse` sert de nœud de départ | À appliquer : nœud `Reception` commun aux deux branches (section 12) |
| Toutes les conditions fausses lors d'un test manuel | Texte `type alerte.json` collé devant le JSON | Coller uniquement le JSON, de `{` à `}` |
| `Accès refusé` à la création de `alerte.json` | Terminal ouvert dans `C:\Windows\System32` | Se placer dans le dossier `SOC-LAB` |
| `'vagrant` non reconnu | Syntaxe PowerShell utilisée dans CMD | Lancer `vagrant ssh ...` sans `cmd /c '...'` |
| `powershell` non reconnu dans CMD | Introuvable via le `PATH` de la fenêtre | Utiliser le chemin complet de `powershell.exe` |

## 14. Sécurité et bonnes pratiques

- Isoler l'environnement de laboratoire du réseau physique.
- Ne pas exposer les interfaces d'administration sur Internet.
- Protéger les API Keys et les identifiants.
- Utiliser des comptes dédiés avec des privilèges limités (`shuffle@thehive.local` en `analyst`).
- Limiter l'accès aux ports nécessaires (ports redirigés sur `127.0.0.1`).
- Réaliser des snapshots avant les changements importants.
- Documenter les configurations et les modifications.
- **Ne jamais publier de secrets dans Git** : clé API TheHive, mots de passe Wazuh / Shuffle / TheHive, URL du webhook.
- **À faire avant toute publication :** régénérer la clé API TheHive et le mot de passe `admin` de Wazuh, puis remplacer les valeurs par `<REDACTED>` dans les fichiers exportés.

## 15. Résultat attendu

À la fin du projet, nous disposerons d'une plateforme SOC intégrée permettant de :

- Surveiller plusieurs endpoints.
- Détecter les événements de sécurité avec Wazuh.
- Automatiser le traitement avec Shuffle.
- Gérer les alertes et les investigations avec TheHive.
- Centraliser le suivi des incidents.
- Faciliter le travail quotidien d'un analyste SOC.

## 16. Ressources officielles

- [Wazuh Documentation](https://documentation.wazuh.com/)
- [Shuffle SOAR](https://shuffler.io/)
- [Shuffle GitHub](https://github.com/Shuffle/Shuffle)
- [TheHive Documentation](https://docs.strangebee.com/thehive/)
- [TheHive Docker](https://docs.strangebee.com/thehive/installation/docker/)
- [Ubuntu Server](https://ubuntu.com/server)
- [Oracle VirtualBox](https://www.virtualbox.org/)
- [Vagrant](https://developer.hashicorp.com/vagrant)

---

**Projet :** SOC automatisé — Wazuh + Shuffle + TheHive
**Type :** Projet pratique de cybersécurité / SOC Engineering
**Environnement :** Laboratoire virtuel isolé
**Statut :** En cours — Phase 11