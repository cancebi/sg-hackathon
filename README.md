# Banking Utilities

Application permettant de valider des IBAN (France, Allemagne et Royaume-Uni) et de simuler des prêts bancaires. L'objectif principal du projet est de mettre en place une infrastructure cloud automatisée, résiliente et capable de s'adapter à une augmentation du trafic.

**Application :** http://sg-hackathon-alb-588413304.eu-north-1.elb.amazonaws.com

**Documentation API :** [Swagger](http://sg-hackathon-alb-588413304.eu-north-1.elb.amazonaws.com/docs)

## Architecture

```mermaid
flowchart TD
    User[Utilisateur] --> IGW

    subgraph AWS["AWS - eu-north-1"]
        subgraph VPC["VPC - 10.0.0.0/16"]
            IGW[Internet Gateway]

            subgraph Public["Sous-réseaux publics"]
                P1["AZ 1 - 10.0.1.0/24"]
                P2["AZ 2 - 10.0.2.0/24"]
                ALB[Application Load Balancer]
                ALB --- P1
                ALB --- P2
            end

            subgraph Private["Sous-réseaux privés"]
                subgraph AZ1["AZ 1 - 10.0.11.0/24"]
                    T1[Fargate Task 1]
                end

                subgraph AZ2["AZ 2 - 10.0.12.0/24"]
                    T2[Fargate Task 2]
                end
            end

            NAT[Regional NAT Gateway]

            IGW -->|HTTP 80| ALB
            ALB -->|HTTP 8000| T1
            ALB -->|HTTP 8000| T2

            T1 --> NAT
            T2 --> NAT
            NAT --> IGW
        end

        ECS["ECS Service - 2 à 6 tasks"]
        SM[Secrets Manager]
        CW[CloudWatch]
        AS[Application Auto Scaling]
        IAM[IAM / OIDC]
        S3[S3 - état Terraform]

        ECS -.-> T1 & T2
        SM -.-> T1 & T2
        T1 & T2 --> CW
        ALB --> CW
        CW --> AS
        AS --> ECS
    end

    GH[GitHub Actions] -->|Push image| DH[Docker Hub privé]
    GH -->|OIDC| IAM
    GH -.->|Déploiement| ECS
    IGW -->|Pull image| DH

    TF[Terraform] -.-> S3
    TF -.-> VPC

    style Public fill:#dcfce7,stroke:#16a34a,color:#14532d
    style Private fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
    style AZ1 fill:#eff6ff,stroke:#2563eb,color:#1e3a8a
    style AZ2 fill:#eff6ff,stroke:#2563eb,color:#1e3a8a
```
Le frontend HTML/CSS/JavaScript et le backend Python (FastAPI) sont regroupés dans un seul conteneur Docker afin de simplifier le déploiement.

L'infrastructure est répartie sur deux zones de disponibilité. L'Application Load Balancer est accessible depuis Internet et distribue les requêtes vers les tasks ECS Fargate situées dans les sous-réseaux privés.

Les tasks ne disposent pas d'adresse IP publique. Le NAT Gateway leur permet d'accéder à Internet, notamment pour récupérer les images Docker.

## Exécution locale

Prérequis : Python 3.12 ou Docker.

```bash
cd app
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt -r requirements-dev.txt
python -m pytest -v
python -m uvicorn main:app --port 8000
```

Avec Docker, depuis la racine du dépôt :

```bash
docker build -t sg-hackathon:dev ./app
docker run --rm -p 127.0.0.1:8000:8000 sg-hackathon:dev
```

L'application est accessible sur http://localhost:8000.

## Déploiement

L'ensemble de l'infrastructure AWS est défini avec Terraform dans le dossier `infra/`.

Le state Terraform est stocké dans un bucket S3 privé avec versioning, chiffrement et verrouillage afin de préserver son intégrité et d'éviter les modifications concurrentes.

Le déploiement initial nécessite de configurer les accès AWS, de créer le bucket S3, de publier une première image Docker (`v1`) et de renseigner les identifiants Docker Hub dans AWS Secrets Manager.

Pour reproduire le déploiement, il faut adapter la configuration Terraform au compte AWS utilisé, au dépôt GitHub et au dépôt Docker Hub.

Une fois le backend S3 configuré :

```bash
cd infra
terraform init

terraform apply -target=aws_secretsmanager_secret.dockerhub
```

Renseigner ensuite le secret Docker Hub au format JSON avec les champs `username` et `password`, puis déployer l'infrastructure :

```bash
terraform plan
terraform apply
```

Les déploiements suivants de l'application sont automatisés par GitHub Actions.

## Pipeline CI/CD

Le pipeline GitHub Actions se déclenche automatiquement lors d'une modification de l'application ou du workflow sur la branche `main`.

Il comporte les étapes suivantes :

1. Installation des dépendances Python et exécution des tests automatisés.
2. Construction de l'image Docker.
3. Analyse des vulnérabilités avec Trivy.
4. Publication de l'image sur Docker Hub avec le SHA du commit comme tag.
5. Authentification auprès d'AWS via OIDC.
6. Création d'une nouvelle révision de la task definition et déploiement sur ECS.
7. Vérification de la stabilité du service, de la révision déployée et des endpoints.

En cas d'échec des tests ou de l'analyse de sécurité, le déploiement n'est pas effectué.

L'utilisation du SHA du commit comme tag permet d'identifier précisément la version de l'application déployée.

Le pipeline utilise les variables GitHub Actions `AWS_REGION`, `AWS_DEPLOY_ROLE_ARN`, `APP_URL` et `DOCKERHUB_USERNAME`, ainsi que le secret `DOCKERHUB_TOKEN`.

## Choix techniques et fiabilité

### ECS Fargate

Fargate permet d'exécuter les conteneurs sans avoir à administrer de serveurs EC2. Pour une application de cette taille, cette solution est plus simple à mettre en place et à maintenir qu'un cluster Kubernetes.

Deux tasks sont maintenues au minimum et réparties sur deux zones de disponibilité.

### Application stateless

L'application ne nécessite pas de base de données ni de stockage persistant. Chaque instance peut traiter les requêtes indépendamment, ce qui facilite la mise à l'échelle horizontale.

### Disponibilité et déploiements

L'ALB vérifie l'état des tasks via l'endpoint `/health` toutes les 15 secondes.

Le service ECS maintient le nombre de tasks souhaité et remplace les tasks défaillantes. Les déploiements sont progressifs afin de maintenir la disponibilité de l'application.

Un circuit breaker avec rollback est également configuré pour permettre un retour à la version précédente en cas d'échec d'un déploiement, lorsqu'une version stable est disponible.

### Sécurité

Les security groups limitent les communications aux ports nécessaires. Les tasks ECS acceptent uniquement les connexions provenant de l'ALB sur le port 8000.

Le conteneur s'exécute avec un utilisateur non-root.

Les identifiants Docker Hub sont stockés dans AWS Secrets Manager et GitHub Secrets, avec des permissions différentes pour la lecture et la publication des images.

L'authentification du pipeline auprès d'AWS utilise OIDC afin d'obtenir des identifiants temporaires sans stocker de clés d'accès AWS permanentes dans GitHub.

### Observabilité

CloudWatch permet de consulter les logs applicatifs, conservés pendant sept jours, ainsi que les métriques CPU et mémoire d'ECS et les métriques de l'ALB.

Les activités d'autoscaling permettent également de suivre l'évolution de la capacité du service.

## Tests de charge et scalabilité

Une politique d'autoscaling de type Target Tracking permet d'adapter le nombre de tasks ECS en fonction du trafic.

- Nombre minimum de tasks : 2
- Nombre maximum de tasks : 6
- Métrique : `ALBRequestCountPerTarget`
- Objectif : 600 requêtes par minute par target
- Cooldown de scale-out : 60 secondes
- Cooldown de scale-in : 120 secondes

Les tests de charge sont réalisés avec k6 sur l'endpoint de simulation de prêt, en augmentant progressivement le trafic jusqu'à 50 requêtes par seconde.

Pour lancer le test depuis la racine du dépôt :

```bash
export APP_URL=$(terraform -chdir=infra output -raw app_url)

docker run --rm -i grafana/k6 run \
  -e BASE_URL="$APP_URL" - < loadtest/loan.js
```

Lors du premier test de cinq minutes :

| Indicateur | Résultat |
|---|---:|
| Requêtes traitées | 11 769 |
| Échecs HTTP | 0 % |
| Latence moyenne | 58,68 ms |
| Latence p95 | 141,79 ms |
| Itérations non démarrées | 6 |

Les objectifs de latence et de taux de réussite HTTP ont été atteints. En revanche, le seuil de zéro itération perdue par k6 n'a pas été respecté.

Quelques minutes après la fin du test, le mécanisme d'autoscaling a automatiquement augmenté le nombre de tasks ECS de 2 à 5.

Ce délai est notamment lié aux périodes d'évaluation des alarmes CloudWatch et au temps nécessaire au démarrage des nouvelles tasks.

Pour améliorer le scénario de test, le nombre d'utilisateurs virtuels préalloués a été augmenté de 30 à 60 et la durée du palier de charge de 3 à 5 minutes.

## Problèmes rencontrés

- **Security groups** : le nom du projet commençait par `sg-`, un préfixe interdit au début du nom d'un security group. Modification des noms des groupes.
- **Authentification Docker Hub** : les tasks ECS ne pouvaient pas démarrer car le secret contenait uniquement le token. Correction du format JSON avec les champs `username` et `password`.
- **Vulnérabilités Docker** : échec du scan Trivy. Ajout d'une mise à jour des paquets système dans le Dockerfile.
- **Configuration k6** : URL de l'application absente des outputs Terraform, entraînant des requêtes invalides. Ajout de l'output `app_url`.
- **Itérations perdues pendant le test de charge** : augmentation du nombre de VUs préalloués de 30 à 60.
- **Délai d'autoscaling** : aucune nouvelle task n'était visible pendant le premier test. Quelques minutes après sa fin, ECS est automatiquement passé de 2 à 5 tasks.

## Limites et améliorations possibles

Certaines améliorations n'ont pas été mises en place en raison du temps limité de l'exercice.

- **DNS et HTTPS** : utiliser un nom de domaine personnalisé avec Route 53 et un certificat TLS géré par AWS Certificate Manager (ACM). L'application est actuellement accessible en HTTP.
- **Sécurité** : ajouter AWS WAF devant l'ALB, affiner les permissions IAM et renforcer la protection contre les requêtes abusives.
- **Observabilité** : créer des dashboards CloudWatch et configurer des alertes avec SNS en cas d'erreurs HTTP, de latence élevée ou d'indisponibilité.
- **Infrastructure CI/CD** : automatiser la validation, le plan et le déploiement Terraform avec GitHub Actions.
- **Environnements** : séparer les environnements de développement, de staging et de production.
- **Résilience** : approfondir les tests de panne, de remplacement automatique des tasks et de disponibilité pendant les déploiements.
- **Scalabilité** : réaliser des tests de charge plus longs afin d'identifier les limites de l'infrastructure et de vérifier le retour à la capacité minimale après une baisse du trafic.
- **Réactivité de l'autoscaling** : étudier une politique Step Scaling avec des alarmes CloudWatch personnalisées afin de réagir plus rapidement aux pics soudains de trafic.
- **Développement local** : utiliser Docker Compose si de nouveaux services sont ajoutés à l'application.
- **Orchestration** : étudier Kubernetes avec Amazon EKS dans le cas d'une évolution vers une architecture plus complexe composée de plusieurs microservices.
- **Optimisation des coûts** : analyser les coûts liés aux tasks Fargate, au NAT Gateway et à l'ALB.