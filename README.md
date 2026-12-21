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

Le [workflow](.github/workflows/kubernetes.yml) s’exécute sur un runner Ubuntu jetable. Le script [images.sh](images.sh) utilise Docker, curl et jq pour tester les trois conteneurs sur un réseau Docker, puis publier les images GHCR avec le jeton temporaire de GitHub Actions. Les tags prévus sont `1.0` pour chaque service et `1.1` pour user-service. Le script est destiné à un runner dédié.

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
