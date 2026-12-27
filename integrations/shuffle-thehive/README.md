# Shuffle vers TheHive

- `creer-alerte.json` : POST http://192.168.56.30:9000/api/v1/alert (`severity` : 1 branche basse, 3 branche haute).
- `ajouter-observable-ip.json` : POST http://192.168.56.30:9000/api/v1/alert/<ID_ALERTE>/observable

En-tetes : `Authorization: Bearer <THEHIVE_API_KEY>` et `Content-Type: application/json`.
