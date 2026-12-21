# Lab 17 — Trois microservices Spring Boot sur Kubernetes

Le service de commandes assemble à chaque requête les données des utilisateurs et des produits. Les données de démonstration sont en lecture seule. Chaque réplica présente ainsi les mêmes données sans base partagée.

| Service | Adresse interne | Rôle |
|---|---|---|
| user-service | http://user-service:8081/users | Liste les utilisateurs et la version |
| product-service | http://product-service:8082/products | Liste les produits |
| order-service | http://order-service:8083/orders | Appelle les deux autres API avec RestTemplate |

Dans le namespace `microservices-lab`, les trois Services ClusterIP sont résolus par le DNS interne. Les URL des dépendances proviennent de la [ConfigMap](k8s-manifests/config.yaml). Seul le service utilisateurs possède un point d’entrée externe de démonstration, le NodePort 30081. Il ne fournit pas les fonctions d’authentification d’une passerelle de production.

## Vérification locale

Exécuter `mvn clean verify` avec Maven et Java 17 ou supérieur. Les tests MockMvc vérifient Actuator et la route métier de chaque application. Le test de commandes simule les deux réponses HTTP et vérifie les URL et les données agrégées. La résolution DNS réelle est testée séparément sur le cluster.

### Résultats Maven
```text
[INFO] Tests run: 2, Failures: 0, Errors: 0, Skipped: 0, Time elapsed: 3.258 s -- in com.example.user.ApiTest
[INFO] Tests run: 2, Failures: 0, Errors: 0, Skipped: 0, Time elapsed: 2.162 s -- in com.example.product.ApiTest
[INFO] Tests run: 2, Failures: 0, Errors: 0, Skipped: 0, Time elapsed: 2.354 s -- in com.example.order.ApiTest
[INFO] BUILD SUCCESS
```

## Procédure de validation sur GitHub Actions

Le [workflow](.github/workflows/kubernetes.yml) s’exécute sur un runner Ubuntu jetable. Le script [images.sh](images.sh) utilise Docker, curl et jq pour tester les trois conteneurs sur un réseau Docker, puis vérifier la version 1.1. [publish.sh](publish.sh) publie et récupère chaque image avec le jeton temporaire GitHub Actions. Les quatre images partagent un paquet public GHCR. Le nom du service et sa version figurent dans chaque tag. Les scripts sont destinés à un runner dédié.

```bash
docker pull ghcr.io/oumaymabelgharib-a11y/lab17-user-service:user-service-1.0
docker pull ghcr.io/oumaymabelgharib-a11y/lab17-user-service:product-service-1.0
docker pull ghcr.io/oumaymabelgharib-a11y/lab17-user-service:order-service-1.0
docker pull ghcr.io/oumaymabelgharib-a11y/lab17-user-service:user-service-1.1
```

Le script [lab17.sh](lab17.sh) charge les images dans Minikube et applique les [manifestes](k8s-manifests). Chaque Deployment demande deux réplicas, limite la mémoire et le CPU et configure trois sondes sur `/actuator/health`. La sonde de démarrage protège l’initialisation de Java. La disponibilité décide du routage et la sonde de vie détecte un conteneur à redémarrer.

| Exercice | Critère de réussite |
|---|---|
| Déploiement | Six Pods prêts avant création du Pod de diagnostic |
| DNS interne | Depuis temp-curl, /orders contient Lina et Clavier et les trois services répondent aux sondes |
| Scaling | product-service passe de 2 à 4 puis 1 réplica prêt |
| Auto-réparation | Après suppression d’un Pod user-service, un nouveau nom apparaît et deux Pods sont prêts |
| Rolling update | Transition de 1.0 à 1.1 avec maxUnavailable à 0, maxSurge à 1 et contrôle HTTP répété |
| Régression et rollback | En 1.1, /users?simulateError=true provoque volontairement une réponse 500. Après rollout undo, la même requête réussit et les deux Pods utilisent 1.0 |
| Diagnostic | Historique des révisions, logs, description et événements dans results.log, artefact diagnostics |

Les requêtes ordinaires sur /users restent utilisables pendant la simulation. Le workflow supprime le cluster temporaire en fin d’exécution.

## Commandes de diagnostic sur un cluster actif

```bash
kubectl -n microservices-lab get deployments,pods,services
kubectl -n microservices-lab logs -l app=user-service --tail=25
kubectl -n microservices-lab describe deployment user-service
kubectl -n microservices-lab rollout history deployment/user-service
kubectl -n microservices-lab get events --sort-by=.lastTimestamp
curl "http://$(minikube ip):30081/users"
```

## Résultats sur Minikube

[Exécution réussie](https://github.com/oumaymabelgharib-a11y/Lab17-DevOps/actions/runs/50861553040). Les six Pods ont démarré et les appels réels entre services ont fonctionné avant et après le rollback. Après un délai dépassé lors du premier essai de mise à jour, le Deployment utilisateurs impose cinq secondes de disponibilité minimale et attend dix secondes avant l’arrêt du conteneur pour laisser le routage se mettre à jour. Les 26 requêtes échantillonnées pendant la nouvelle mise à jour ont toutes réussi, sans répétition. La régression volontaire sur la requête de test a produit un statut 500 en 1.1, puis 200 après restauration de la version 1.0.

### Extrait de results.log

```text
PASS user ready=2
PASS product ready=2
PASS order ready=2
PASS DNS and aggregated orders
PASS gateway 30081 version=1.0
PASS product ready=4
PASS product ready=1
PASS user ready=2
PASS self-healing pod/user-service-9bd94ffbd-jnrqz -> pod/user-service-9bd94ffbd-w5kj6
PASS user ready=2
PASS gateway 30081 version=1.1
PASS rolling update HTTP samples=26
PASS simulated regression HTTP 500
PASS user ready=2
PASS gateway 30081 version=1.0
PASS rollback HTTP 200 ghcr.io/oumaymabelgharib-a11y/lab17-user-service:user-service-1.0 ghcr.io/oumaymabelgharib-a11y/lab17-user-service:user-service-1.0
PASS DNS and aggregated orders
```
